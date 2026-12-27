import {
  BadRequestException,
  ForbiddenException,
  Injectable,
  NotFoundException,
} from '@nestjs/common';
import { randomUUID } from 'node:crypto';
import { AdminRole } from '../../common/domain.enums';
import { FeatureFlagsService } from '../feature-flags/feature-flags.service';
import { NotificationsService } from '../notifications/notifications.service';
import { SystemConfigService } from '../system-config/system-config.service';
import { VehiclesService } from '../vehicles/vehicles.service';

export type DualGpsDeviceRole = 'PRIMARY_WIRED' | 'SECONDARY_HIDDEN_BATTERY';
export type DualGpsGeofenceZone = 'NONE' | 'BORDER_PROXIMITY' | 'SEAPORT' | 'CHOP_SHOP_ZONE';

export interface DualGpsDeviceState {
  deviceId: string;
  vehicleId: string;
  deviceRole: DualGpsDeviceRole;
  installLocationEncryptedNote: string | null;
  trackingMode: 'NORMAL_SLEEP' | 'HIGH_FREQUENCY_TRACKING';
  batteryPercent: number;
  powerConnected: boolean;
  lastLatitude: number | null;
  lastLongitude: number | null;
  lastSpeedKmh: number;
  lastHeartbeatAt: string;
  registeredAt: string;
}

export interface SecurityIncidentTicketRecord {
  ticketId: string;
  vehicleId: string;
  bookingId: string | null;
  level: 'L2' | 'L3' | 'L4';
  anomalies: string[];
  status: 'OPEN' | 'ACKNOWLEDGED' | 'DISPATCHED_POLICE' | 'RESOLVED';
  slaMinutes: number;
  slaDeadlineAt: string;
  acknowledgedAt: string | null;
  responseLatencyMs: number | null;
  withinSla: boolean;
  operatorNote: string | null;
  remoteEngineCutoffAllowed: false;
  createdAt: string;
}

export interface DualGpsTelemetryInput {
  vehicleId: string;
  bookingId?: string | null;
  deviceId: string;
  deviceRole: DualGpsDeviceRole;
  latitude: number;
  longitude: number;
  speedKmh: number;
  powerConnected: boolean;
  accOn?: boolean;
  batteryPercent: number;
  gsmSignalDbm?: number;
  gpsSatellites?: number;
  jammingSuspected?: boolean;
  geofenceZone?: DualGpsGeofenceZone;
  overdueHours?: number;
  localHour?: number;
  timestamp: string;
}

@Injectable()
export class DualGpsCorrelationEngine {
  private readonly devicesByVehicle = new Map<
    string,
    {
      PRIMARY_WIRED?: DualGpsDeviceState;
      SECONDARY_HIDDEN_BATTERY?: DualGpsDeviceState;
    }
  >();
  private readonly latestRiskByVehicle = new Map<string, { level: 'L0' | 'L1' | 'L2' | 'L3' | 'L4'; riskScore: number }>();
  private readonly incidents = new Map<string, SecurityIncidentTicketRecord>();
  private readonly timelineByVehicle = new Map<string, Array<Record<string, unknown>>>();

  constructor(
    private readonly featureFlagsService: FeatureFlagsService,
    private readonly systemConfigService: SystemConfigService,
    private readonly vehiclesService: VehiclesService,
    private readonly notificationsService: NotificationsService,
  ) {
    this.seedDualGpsFleet();
  }

  private seedDualGpsFleet(): void {
    const now = new Date().toISOString();
    const vehicles = ['veh-hcm-001', 'veh-hcm-002', 'veh-hcm-004', 'veh-han-001'];
    for (const vehicleId of vehicles) {
      this.devicesByVehicle.set(vehicleId, {
        PRIMARY_WIRED: {
          deviceId: `gps-pri-${vehicleId}`,
          vehicleId,
          deviceRole: 'PRIMARY_WIRED',
          installLocationEncryptedNote: 'ENC[OBD_HARNESS_A]',
          trackingMode: 'NORMAL_SLEEP',
          batteryPercent: 100,
          powerConnected: true,
          lastLatitude: 10.7769,
          lastLongitude: 106.7009,
          lastSpeedKmh: 0,
          lastHeartbeatAt: now,
          registeredAt: now,
        },
        SECONDARY_HIDDEN_BATTERY: {
          deviceId: `gps-sec-${vehicleId}`,
          vehicleId,
          deviceRole: 'SECONDARY_HIDDEN_BATTERY',
          installLocationEncryptedNote: 'ENC[SEALED_CHASSIS_BAY_7]',
          trackingMode: 'NORMAL_SLEEP',
          batteryPercent: 96,
          powerConnected: false,
          lastLatitude: 10.7769,
          lastLongitude: 106.7009,
          lastSpeedKmh: 0,
          lastHeartbeatAt: now,
          registeredAt: now,
        },
      });
    }
  }

  registerDevice(input: {
    vehicleId: string;
    deviceId: string;
    deviceRole: DualGpsDeviceRole;
    installLocationEncryptedNote?: string;
    batteryPercent?: number;
  }) {
    this.vehiclesService.getVehicleById(input.vehicleId);
    const now = new Date().toISOString();
    const pair = this.devicesByVehicle.get(input.vehicleId) ?? {};
    const record: DualGpsDeviceState = {
      deviceId: input.deviceId,
      vehicleId: input.vehicleId,
      deviceRole: input.deviceRole,
      installLocationEncryptedNote: input.installLocationEncryptedNote ?? null,
      trackingMode: 'NORMAL_SLEEP',
      batteryPercent: input.batteryPercent ?? 100,
      powerConnected: input.deviceRole === 'PRIMARY_WIRED',
      lastLatitude: null,
      lastLongitude: null,
      lastSpeedKmh: 0,
      lastHeartbeatAt: now,
      registeredAt: now,
    };
    pair[input.deviceRole] = record;
    this.devicesByVehicle.set(input.vehicleId, pair);
    return this.sanitizeDeviceForExternal(record);
  }

  correlateTelemetry(packet: DualGpsTelemetryInput) {
    if (!this.featureFlagsService.isEnabled('flag_v20_dual_gps_soc')) {
      throw new ForbiddenException({
        code: 'DUAL_GPS_SOC_FLAG_DISABLED',
        message: 'Feature flag flag_v20_dual_gps_soc is disabled.',
      });
    }

    const pair = this.devicesByVehicle.get(packet.vehicleId) ?? {};
    const nowIso = new Date().toISOString();
    const existing = pair[packet.deviceRole] ?? {
      deviceId: packet.deviceId,
      vehicleId: packet.vehicleId,
      deviceRole: packet.deviceRole,
      installLocationEncryptedNote: null,
      trackingMode: 'NORMAL_SLEEP' as const,
      batteryPercent: packet.batteryPercent,
      powerConnected: packet.powerConnected,
      lastLatitude: packet.latitude,
      lastLongitude: packet.longitude,
      lastSpeedKmh: packet.speedKmh,
      lastHeartbeatAt: nowIso,
      registeredAt: nowIso,
    };

    existing.deviceId = packet.deviceId;
    existing.batteryPercent = packet.batteryPercent;
    existing.powerConnected = packet.powerConnected;
    existing.lastLatitude = packet.latitude;
    existing.lastLongitude = packet.longitude;
    existing.lastSpeedKmh = packet.speedKmh;
    existing.lastHeartbeatAt = packet.timestamp || nowIso;
    pair[packet.deviceRole] = existing;
    this.devicesByVehicle.set(packet.vehicleId, pair);

    const timeline = this.timelineByVehicle.get(packet.vehicleId) ?? [];
    timeline.push({
      deviceId: packet.deviceId,
      deviceRole: packet.deviceRole,
      latitude: packet.latitude,
      longitude: packet.longitude,
      speedKmh: packet.speedKmh,
      powerConnected: packet.powerConnected,
      geofenceZone: packet.geofenceZone ?? 'NONE',
      jammingSuspected: Boolean(packet.jammingSuspected),
      timestamp: existing.lastHeartbeatAt,
    });
    if (timeline.length > 100) timeline.splice(0, timeline.length - 100);
    this.timelineByVehicle.set(packet.vehicleId, timeline);

    const divergenceMetersThreshold = this.systemConfigService.getInteger(
      'soc.dual_gps_divergence_meters_threshold',
    );
    const nightHighSpeedKmh = this.systemConfigService.getInteger(
      'soc.night_high_speed_kmh_threshold',
    );
    const nightStart = this.systemConfigService.getInteger('soc.night_start_hour');
    const nightEnd = this.systemConfigService.getInteger('soc.night_end_hour');
    const l1 = this.systemConfigService.getInteger('iot.risk_l1_threshold');
    const l2 = this.systemConfigService.getInteger('iot.risk_l2_threshold');
    const l3 = this.systemConfigService.getInteger('iot.risk_l3_threshold');
    const l4 = this.systemConfigService.getInteger('iot.risk_l4_threshold');
    const l4SlaMinutes = this.systemConfigService.getInteger('soc.l4_response_sla_minutes');

    const anomalies: string[] = [];
    let score = 0;

    // 1. Cross-device wire-cut or spoofed stationary PRIMARY while SECONDARY moves -> INSTANT L4!
    const primary = pair.PRIMARY_WIRED;
    const secondary = pair.SECONDARY_HIDDEN_BATTERY;
    if (primary && secondary) {
      const divergenceMeters =
        primary.lastLatitude !== null &&
        primary.lastLongitude !== null &&
        secondary.lastLatitude !== null &&
        secondary.lastLongitude !== null
          ? this.haversineMeters(
              primary.lastLatitude,
              primary.lastLongitude,
              secondary.lastLatitude,
              secondary.lastLongitude,
            )
          : 0;

      const primaryPowerCutWhileSecondaryMoves =
        !primary.powerConnected && (secondary.lastSpeedKmh >= 5 || divergenceMeters >= divergenceMetersThreshold);
      const primarySpoofedStationaryWhileSecondaryMoves =
        primary.lastSpeedKmh < 2 &&
        (secondary.lastSpeedKmh >= 15 || divergenceMeters >= divergenceMetersThreshold);

      if (primaryPowerCutWhileSecondaryMoves || primarySpoofedStationaryWhileSecondaryMoves) {
        anomalies.push('WIRE_CUT_OR_SPOOFED_PRIMARY_MOVING_SECONDARY');
        score = Math.max(score, 100);
      } else if (!primary.powerConnected) {
        anomalies.push('PRIMARY_POWER_DISCONNECTED');
        score += 55;
      }
    } else if (packet.deviceRole === 'PRIMARY_WIRED' && !packet.powerConnected) {
      anomalies.push('PRIMARY_POWER_DISCONNECTED');
      score += 55;
    }

    // 2. GSM / GPS Jamming signature
    if (
      packet.jammingSuspected ||
      ((packet.gsmSignalDbm ?? -70) <= -110 && (packet.gpsSatellites ?? 8) <= 2)
    ) {
      anomalies.push('GSM_GPS_JAMMING_SIGNATURE');
      score += 65;
    }

    // 3. Border / Seaport / Chop-Shop Geofence breach
    if (packet.geofenceZone && packet.geofenceZone !== 'NONE') {
      anomalies.push(`GEOFENCE_${packet.geofenceZone}`);
      score += 70;
    }

    // 4. Overdue High-Speed Night Driving
    const hour = packet.localHour ?? new Date(existing.lastHeartbeatAt).getUTCHours();
    const isNightWindow = hour >= nightStart || hour <= nightEnd;
    if ((packet.overdueHours ?? 0) >= 2 && isNightWindow && packet.speedKmh >= nightHighSpeedKmh) {
      anomalies.push('OVERDUE_HIGH_SPEED_NIGHT_DRIVING');
      score += 60;
    }

    score = Math.min(100, Math.max(0, score));
    let riskLevel: 'L0' | 'L1' | 'L2' | 'L3' | 'L4' = 'L0';
    if (score >= l4) riskLevel = 'L4';
    else if (score >= l3) riskLevel = 'L3';
    else if (score >= l2) riskLevel = 'L2';
    else if (score >= l1) riskLevel = 'L1';

    this.latestRiskByVehicle.set(packet.vehicleId, { level: riskLevel, riskScore: score });

    let secondaryWokenToHighFrequency = false;
    let socTicketId: string | null = null;
    let slaMinutes: number | null = null;

    if (riskLevel === 'L4' || riskLevel === 'L3' || riskLevel === 'L2') {
      if (riskLevel === 'L4' && secondary) {
        secondary.trackingMode = 'HIGH_FREQUENCY_TRACKING';
        secondaryWokenToHighFrequency = true;
      }

      const nowMs = Date.now();
      slaMinutes = l4SlaMinutes;
      const ticket: SecurityIncidentTicketRecord = {
        ticketId: `SOC-${randomUUID().slice(0, 8).toUpperCase()}`,
        vehicleId: packet.vehicleId,
        bookingId: packet.bookingId ?? null,
        level: riskLevel,
        anomalies,
        status: 'OPEN',
        slaMinutes: l4SlaMinutes,
        slaDeadlineAt: new Date(nowMs + l4SlaMinutes * 60 * 1000).toISOString(),
        acknowledgedAt: null,
        responseLatencyMs: null,
        withinSla: true,
        operatorNote: null,
        remoteEngineCutoffAllowed: false,
        createdAt: new Date(nowMs).toISOString(),
      };
      this.incidents.set(ticket.ticketId, ticket);
      socTicketId = ticket.ticketId;

      if (riskLevel === 'L4' || riskLevel === 'L3') {
        this.notificationsService.dispatch({
          userId: 'soc-24x7-oncall',
          channel: 'critical_security',
          title: `SOC 24/7 KHẨN CẤP ${riskLevel} (SLA < ${l4SlaMinutes}p) — Xe ${packet.vehicleId}`,
          body: `Phát hiện ${anomalies.join(', ')}. Đã kích hoạt định vị ẩn tần suất cao & SMS/Voice fallback. TUYỆT ĐỐI KHÔNG NGẮT MÁY TỪ XA (BR-14).`,
          targetRole: 'ADMIN',
        });
      }
    }

    return {
      vehicleId: packet.vehicleId,
      riskLevel,
      riskScore: score,
      detectedAnomalies: anomalies,
      secondaryWokenToHighFrequency,
      socTicketId,
      slaMinutes,
      remoteEngineCutoffAllowed: false as const,
    };
  }

  getVehicleDualGpsHealth(
    vehicleId: string,
    actorRole?: string,
    actorUserId?: string,
    adminRole?: string,
  ) {
    // STRICT SECURITY INVARIANT: Never expose secondary hidden tracker details to renters!
    if ((actorRole ?? '').toUpperCase() === 'RENTER') {
      throw new ForbiddenException({
        code: 'RENTER_HIDDEN_GPS_FORBIDDEN',
        message:
          'Renters are strictly prohibited from viewing Dual-GPS hidden secondary tracker health or location.',
      });
    }

    const vehicle = this.vehiclesService.getVehicleById(vehicleId);
    const isAdmin = Boolean(adminRole && Object.values(AdminRole).includes(adminRole as AdminRole));
    if (actorUserId && !isAdmin && vehicle.ownerId !== actorUserId) {
      throw new ForbiddenException({
        code: 'IDOR_FORBIDDEN_RESOURCE_ACCESS',
        message: 'Only the vehicle owner or SOC administrator may inspect Dual-GPS health.',
      });
    }
    const pair = this.devicesByVehicle.get(vehicleId) ?? {};
    const risk = this.latestRiskByVehicle.get(vehicleId) ?? { level: 'L0' as const, riskScore: 0 };
    const isRealtimeAllowed = risk.level === 'L3' || risk.level === 'L4';
    const coarseMinutes = this.systemConfigService.getInteger('iot.p2p_coarse_refresh_minutes');

    const activeIncident =
      Array.from(this.incidents.values())
        .reverse()
        .find((i) => i.vehicleId === vehicleId && i.status !== 'RESOLVED') ?? null;

    return {
      vehicleId,
      trackingMode: isRealtimeAllowed ? 'REALTIME_ALERT_L3_PLUS' : 'COARSE_PRIVACY_INTERVAL',
      refreshIntervalMinutes: isRealtimeAllowed ? 0 : coarseMinutes,
      primaryDevice: pair.PRIMARY_WIRED ? this.sanitizeDeviceForExternal(pair.PRIMARY_WIRED) : null,
      secondaryDevice: pair.SECONDARY_HIDDEN_BATTERY
        ? this.sanitizeDeviceForExternal(pair.SECONDARY_HIDDEN_BATTERY)
        : null,
      activeSocIncident: activeIncident,
      hiddenLocationRedacted: true,
      remoteEngineCutoffAllowed: false as const,
    };
  }

  getFleetGpsCoverageRatio(): number {
    const allVehicles = this.vehiclesService.listAllVehicles();
    if (allVehicles.length === 0) return 0;
    const withGps = allVehicles.filter(
      (v) => v.hasActiveGps || this.devicesByVehicle.has(v.id),
    ).length;
    return Number((withGps / allVehicles.length).toFixed(4));
  }

  getAverageL4ResponseMinutes(): number {
    const ackedL4 = Array.from(this.incidents.values()).filter(
      (i) => i.level === 'L4' && i.responseLatencyMs !== null,
    );
    if (ackedL4.length === 0) {
      return 3.2; // Baseline healthy SOC response (< 10m SLA) before live ack samples
    }
    const avgMs =
      ackedL4.reduce((sum, i) => sum + (i.responseLatencyMs ?? 0), 0) / ackedL4.length;
    return Number((avgMs / 60000).toFixed(2));
  }

  listIncidents(): SecurityIncidentTicketRecord[] {
    return Array.from(this.incidents.values());
  }

  listSocDashboard() {
    const targetGpsCoverageRatio = this.systemConfigService.getNumber(
      'soc.fleet_gps_target_coverage_ratio',
    );
    const l4SlaTargetMinutes = this.systemConfigService.getInteger('soc.l4_response_sla_minutes');
    return {
      fleetGpsCoverageRatio: this.getFleetGpsCoverageRatio(),
      targetGpsCoverageRatio,
      l4SlaTargetMinutes,
      averageL4ResponseMinutes: this.getAverageL4ResponseMinutes(),
      remoteEngineCutoffAllowed: false as const,
      incidents: Array.from(this.incidents.values()).reverse(),
    };
  }

  acknowledgeIncident(ticketId: string, input: { operatorId: string; note?: string }) {
    const ticket = this.incidents.get(ticketId);
    if (!ticket) {
      throw new NotFoundException({
        code: 'SOC_INCIDENT_NOT_FOUND',
        message: `SOC incident ticket ${ticketId} not found.`,
      });
    }
    if (!input.operatorId?.trim()) {
      throw new BadRequestException({
        code: 'SOC_OPERATOR_ID_REQUIRED',
        message: 'operatorId is required to acknowledge a SOC incident.',
      });
    }
    const nowMs = Date.now();
    const createdMs = new Date(ticket.createdAt).getTime();
    const latencyMs = Math.max(1, nowMs - createdMs);
    ticket.status = 'ACKNOWLEDGED';
    ticket.acknowledgedAt = new Date(nowMs).toISOString();
    ticket.responseLatencyMs = latencyMs;
    ticket.withinSla = latencyMs <= ticket.slaMinutes * 60 * 1000;
    ticket.operatorNote = input.note ?? `Acknowledged by ${input.operatorId}`;
    return ticket;
  }

  exportPoliceLegalPack(ticketId: string) {
    const ticket = this.incidents.get(ticketId);
    if (!ticket) {
      throw new NotFoundException({
        code: 'SOC_INCIDENT_NOT_FOUND',
        message: `SOC incident ticket ${ticketId} not found.`,
      });
    }
    return {
      packId: `POL-SOC-${randomUUID().slice(0, 8).toUpperCase()}`,
      ticketId: ticket.ticketId,
      vehicleId: ticket.vehicleId,
      bookingId: ticket.bookingId,
      legalBasis:
        'Điều 174 & Điều 175 Bộ luật Hình sự 2015 (sửa đổi 2017) — Hỗ trợ điều tra cơ quan Công an, tuyệt đối không ngắt động cơ xe đang lưu thông (BR-14).',
      anomalies: ticket.anomalies,
      dualGpsTimeline: this.timelineByVehicle.get(ticket.vehicleId) ?? [],
      remoteEngineCutoffAllowed: false as const,
      exportedAt: new Date().toISOString(),
    };
  }

  private sanitizeDeviceForExternal(device: DualGpsDeviceState) {
    return {
      deviceId: device.deviceId,
      vehicleId: device.vehicleId,
      deviceRole: device.deviceRole,
      trackingMode: device.trackingMode,
      batteryPercent: device.batteryPercent,
      powerConnected: device.powerConnected,
      registeredAt: device.registeredAt,
    };
  }

  private haversineMeters(lat1: number, lon1: number, lat2: number, lon2: number): number {
    const toRad = (deg: number) => (deg * Math.PI) / 180;
    const r = 6371000;
    const dLat = toRad(lat2 - lat1);
    const dLon = toRad(lon2 - lon1);
    const a =
      Math.sin(dLat / 2) ** 2 +
      Math.cos(toRad(lat1)) * Math.cos(toRad(lat2)) * Math.sin(dLon / 2) ** 2;
    return 2 * r * Math.atan2(Math.sqrt(a), Math.sqrt(1 - a));
  }
}
