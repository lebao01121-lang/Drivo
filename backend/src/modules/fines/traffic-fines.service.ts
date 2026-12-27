import { BadRequestException, Injectable, NotFoundException } from '@nestjs/common';
import { randomUUID } from 'node:crypto';
import { BookingsService } from '../bookings/bookings.service';
import { ContractInsuranceService } from '../bookings/contract-insurance.service';
import { MediaService } from '../media/media.service';
import { SystemConfigService } from '../system-config/system-config.service';

export interface TrafficFineRecord {
  id: string;
  ownerId: string;
  vehicleId: string;
  matchedBookingId: string | null;
  licensePlate: string;
  violationAt: string;
  authorityNoticeCode: string;
  fineAmountVnd: number;
  noticeImageMediaId: string;
  status: 'MATCHED' | 'UNMATCHED' | 'EXPLANATION_GENERATED' | 'SETTLED';
  explanationPackageReady: boolean;
  retentionUntil: string;
  createdAt: string;
}

@Injectable()
export class TrafficFinesService {
  private readonly fines = new Map<string, TrafficFineRecord>();

  constructor(
    private readonly bookingsService: BookingsService,
    private readonly systemConfigService: SystemConfigService,
    private readonly contractInsuranceService: ContractInsuranceService,
    private readonly mediaService: MediaService,
  ) {}

  submitFineNotice(
    ownerId: string,
    input: {
      vehicleId: string;
      licensePlate: string;
      violationAt: string;
      authorityNoticeCode: string;
      fineAmountVnd: number;
      noticeImageMediaId: string;
    },
  ): TrafficFineRecord {
    const violationMs = new Date(input.violationAt).getTime();
    const matchedBooking = this.bookingsService.listBookings().find((booking) => {
      if (booking.vehicleId !== input.vehicleId) {
        return false;
      }
      const startMs = new Date(booking.startAt).getTime();
      const endMs = new Date(booking.endAt).getTime();
      return violationMs >= startMs && violationMs <= endMs;
    });

    const retentionMonths = this.systemConfigService.getInteger('fines.evidence_retention_months');
    const now = new Date();
    const retentionDate = new Date(now);
    retentionDate.setUTCMonth(retentionDate.getUTCMonth() + retentionMonths);

    const record: TrafficFineRecord = {
      id: randomUUID(),
      ownerId,
      vehicleId: input.vehicleId,
      matchedBookingId: matchedBooking?.id ?? null,
      licensePlate: input.licensePlate.trim().toUpperCase(),
      violationAt: new Date(input.violationAt).toISOString(),
      authorityNoticeCode: input.authorityNoticeCode.trim(),
      fineAmountVnd: Math.max(0, Math.round(input.fineAmountVnd)),
      noticeImageMediaId: input.noticeImageMediaId,
      status: matchedBooking ? 'EXPLANATION_GENERATED' : 'UNMATCHED',
      explanationPackageReady: Boolean(matchedBooking),
      retentionUntil: retentionDate.toISOString(),
      createdAt: now.toISOString(),
    };

    this.fines.set(record.id, record);
    return record;
  }

  getFineById(fineId: string): TrafficFineRecord {
    const fine = this.fines.get(fineId);
    if (!fine) {
      throw new NotFoundException({
        code: 'TRAFFIC_FINE_NOT_FOUND',
        message: `Traffic fine ${fineId} not found.`,
      });
    }
    return fine;
  }

  getExplanationPack(fineId: string) {
    const fine = this.getFineById(fineId);
    if (!fine.matchedBookingId) {
      throw new BadRequestException({
        code: 'TRAFFIC_FINE_UNMATCHED',
        message: 'No matching rental booking window found for this traffic fine notice.',
      });
    }

    const contract = this.contractInsuranceService.getOptionalContract(fine.matchedBookingId);
    const evidenceHashes = this.mediaService
      .listByBooking(fine.matchedBookingId)
      .map((m) => m.sha256Hash);

    return {
      fineId: fine.id,
      bookingId: fine.matchedBookingId,
      watermarkText: `DRIVO CSGT DOSSIER | NOTICE ${fine.authorityNoticeCode} | PLATE ${fine.licensePlate}`,
      contractNumber: contract?.contractNumber ?? `DRIVO-EC-${fine.matchedBookingId.slice(0, 8).toUpperCase()}`,
      retentionUntil: fine.retentionUntil,
      evidenceHashes,
      legalDisclaimer:
        'Hợp đồng thuê xe điện tử và biên bản bàn giao WORM là chứng cứ giải trình với cơ quan chức năng theo NĐ 168/2024/NĐ-CP (không chuyển giao trách nhiệm hành chính bằng hợp đồng).',
    };
  }

  listByOwner(ownerId: string): TrafficFineRecord[] {
    return Array.from(this.fines.values()).filter((item) => item.ownerId === ownerId);
  }
}
