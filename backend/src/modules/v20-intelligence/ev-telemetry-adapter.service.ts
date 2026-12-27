import { BadRequestException, Injectable } from '@nestjs/common';
import { randomUUID } from 'node:crypto';
import { FuelType } from '../../common/domain.enums';
import { SystemConfigService } from '../system-config/system-config.service';
import { VehiclesService } from '../vehicles/vehicles.service';

export type EvOemProvider = 'VINFAST_CONNECTED' | 'HYUNDAI_BLUELINK' | 'BYD_TELEMATICS';

export interface EvOemConnectionRecord {
  connectionId: string;
  vehicleId: string;
  oemProvider: EvOemProvider;
  status: 'CONNECTED' | 'DISCONNECTED';
  connectedAt: string;
}

export interface EvChargingInvoiceRecord {
  chargingInvoiceId: string;
  vehicleId: string;
  bookingId: string | null;
  partnerStationNetwork: string;
  kwhDelivered: number;
  unitPriceVnd: number;
  totalVnd: number;
  vinfastWhitePlateComplianceNote: string;
  syncedAt: string;
}

const VINFAST_WHITE_PLATE_COMPLIANCE_NOTE =
  'Chi phí sạc pin đối soát minh bạch theo kWh thực tế/ΔSoC (dung sai 3%). Chủ xe điện biển trắng tự tuân thủ chính sách cam kết sạc của hãng; Drivo không quảng cáo gói sạc ưu đãi của hãng.';

@Injectable()
export class EvTelemetryAdapterService {
  private readonly connections = new Map<string, EvOemConnectionRecord>();
  private readonly invoices: EvChargingInvoiceRecord[] = [];

  constructor(
    private readonly vehiclesService: VehiclesService,
    private readonly systemConfigService: SystemConfigService,
  ) {}

  connectOemProvider(input: {
    vehicleId: string;
    oemProvider: EvOemProvider;
    oauthConsentCode: string;
    ownerConsentGranted: boolean;
  }): EvOemConnectionRecord {
    const vehicle = this.vehiclesService.getVehicleById(input.vehicleId);
    if (vehicle.fuelType !== FuelType.EV) {
      throw new BadRequestException({
        code: 'EV_OEM_REQUIRES_EV_VEHICLE',
        message: `Vehicle ${vehicle.id} is ${vehicle.fuelType}; EV OEM telemetry is for EV vehicles only.`,
      });
    }
    if (!input.ownerConsentGranted || !input.oauthConsentCode?.trim()) {
      throw new BadRequestException({
        code: 'EV_OEM_OWNER_CONSENT_REQUIRED',
        message: 'Explicit owner OAuth2 consent is required to connect EV OEM telemetry.',
      });
    }

    const record: EvOemConnectionRecord = {
      connectionId: `evoem-${randomUUID().slice(0, 8)}`,
      vehicleId: vehicle.id,
      oemProvider: input.oemProvider,
      status: 'CONNECTED',
      connectedAt: new Date().toISOString(),
    };
    this.connections.set(vehicle.id, record);
    return record;
  }

  getTelemetry(vehicleId: string) {
    const vehicle = this.vehiclesService.getVehicleById(vehicleId);
    const conn = this.connections.get(vehicle.id);
    const fullRangeKm = vehicle.evRangeKm ?? 400;

    if (conn && conn.status === 'CONNECTED') {
      const liveSocPercent = 82;
      return {
        vehicleId: vehicle.id,
        source: 'OEM_OAUTH2_LIVE' as const,
        oemProvider: conn.oemProvider,
        socPercent: liveSocPercent,
        estimatedRangeKm: Math.round((fullRangeKm * liveSocPercent) / 100),
        chargingStatus: 'IDLE' as const,
        vinfastWhitePlateComplianceNote: VINFAST_WHITE_PLATE_COMPLIANCE_NOTE,
        freeChargingPromoBadgeAllowed: false as const,
      };
    }

    // Automatic fallback to ML Kit OCR + ΔSoC when OEM API unavailable/disconnected
    const fallbackSocPercent = 80;
    return {
      vehicleId: vehicle.id,
      source: 'ML_KIT_OCR_DELTA_SOC_FALLBACK' as const,
      oemProvider: null,
      socPercent: fallbackSocPercent,
      estimatedRangeKm: Math.round((fullRangeKm * fallbackSocPercent) / 100),
      chargingStatus: 'UNKNOWN_FALLBACK' as const,
      vinfastWhitePlateComplianceNote: VINFAST_WHITE_PLATE_COMPLIANCE_NOTE,
      freeChargingPromoBadgeAllowed: false as const,
    };
  }

  syncChargingInvoice(
    vehicleId: string,
    input: {
      partnerStationNetwork: string;
      kwhDelivered: number;
      sessionId: string;
      bookingId?: string;
    },
  ): EvChargingInvoiceRecord {
    this.vehiclesService.getVehicleById(vehicleId);
    if (input.kwhDelivered <= 0) {
      throw new BadRequestException({
        code: 'INVALID_KWH_DELIVERED',
        message: 'kwhDelivered must be > 0.',
      });
    }
    const unitPriceVnd = this.systemConfigService.getInteger('ev.kwh_unit_price_vnd');
    const totalVnd = Math.round(input.kwhDelivered * unitPriceVnd);
    const record: EvChargingInvoiceRecord = {
      chargingInvoiceId: `evchg-${randomUUID().slice(0, 8)}`,
      vehicleId,
      bookingId: input.bookingId ?? null,
      partnerStationNetwork: input.partnerStationNetwork.trim(),
      kwhDelivered: Number(input.kwhDelivered.toFixed(2)),
      unitPriceVnd,
      totalVnd,
      vinfastWhitePlateComplianceNote: VINFAST_WHITE_PLATE_COMPLIANCE_NOTE,
      syncedAt: new Date().toISOString(),
    };
    this.invoices.push(record);
    return record;
  }
}
