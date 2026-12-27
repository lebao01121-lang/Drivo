import { Injectable, NotFoundException } from '@nestjs/common';
import { randomUUID } from 'node:crypto';
import { BookingsService } from '../bookings/bookings.service';
import { NotificationsService } from '../notifications/notifications.service';
import { SystemConfigService } from '../system-config/system-config.service';

export type TheftRiskLevel = 'L0' | 'L1' | 'L2' | 'L3' | 'L4';

export interface GpsTelemetryInput {
  deviceId: string;
  vehicleId: string;
  bookingId?: string | null;
  latitude: number;
  longitude: number;
  speedKmh: number;
  accOn?: boolean;
  batteryPercent: number;
  signalLostMinutes: number;
  tamperDetected: boolean;
  outsideBorderGeofence?: boolean;
  overdueHours?: number;
  timestamp: string;
}

export interface TheftRiskEvaluationRecord {
  alertId: string;
  deviceId: string;
  vehicleId: string;
  bookingId: string | null;
  latitude: number;
  longitude: number;
  riskScore: number;
  level: TheftRiskLevel;
  remoteEngineCutoffAllowed: false;
  smsFallbackTriggered: boolean;
  suppressedByRenter: boolean;
  suppressionReason: string | null;
  processedAt: string;
}

@Injectable()
export class IotGatewayService {
  private readonly latestByVehicle = new Map<string, TheftRiskEvaluationRecord>();
  private readonly latestByBooking = new Map<string, TheftRiskEvaluationRecord>();
  private readonly alerts: TheftRiskEvaluationRecord[] = [];
  private readonly renterSuppressions = new Map<
    string,
    { reasonCode: 'UNDERGROUND_BASEMENT' | 'CAR_WASH_MAINTENANCE'; suppressedAt: string }
  >();
  private totalL3PlusAlerts = 0;
  private suppressedL3PlusAlerts = 0;

  constructor(
    private readonly systemConfigService: SystemConfigService,
    private readonly bookingsService: BookingsService,
    private readonly notificationsService: NotificationsService,
  ) {}

  ingestTelemetry(packet: GpsTelemetryInput): TheftRiskEvaluationRecord {
    const l1 = this.systemConfigService.getInteger('iot.risk_l1_threshold');
    const l2 = this.systemConfigService.getInteger('iot.risk_l2_threshold');
    const l3 = this.systemConfigService.getInteger('iot.risk_l3_threshold');
    const l4 = this.systemConfigService.getInteger('iot.risk_l4_threshold');

    let score = 0;
    if (packet.tamperDetected) score += 60;
    if (packet.outsideBorderGeofence) score += 50;
    if (packet.signalLostMinutes >= 45) score += 35;
    else if (packet.signalLostMinutes >= 15) score += 20;
    if (packet.batteryPercent < 15) score += 20;
    if ((packet.overdueHours ?? 0) >= 6) score += 45;
    else if ((packet.overdueHours ?? 0) >= 2) score += 25;

    const suppression = packet.bookingId ? this.renterSuppressions.get(packet.bookingId) : undefined;
    let suppressedByRenter = false;
    if (suppression && !packet.outsideBorderGeofence && (packet.overdueHours ?? 0) < 2) {
      // Basement or car-wash signal drop suppressed to avoid L3 false-alarm fatigue
      score = Math.min(score, Math.max(0, l2 - 5));
      suppressedByRenter = true;
    }

    score = Math.min(100, Math.max(0, score));
    let level: TheftRiskLevel = 'L0';
    if (score >= l4) level = 'L4';
    else if (score >= l3) level = 'L3';
    else if (score >= l2) level = 'L2';
    else if (score >= l1) level = 'L1';

    const smsFallbackTriggered = level === 'L3' || level === 'L4';
    if (level === 'L3' || level === 'L4') {
      this.totalL3PlusAlerts += 1;
      if (packet.bookingId) {
        try {
          const booking = this.bookingsService.getBookingById(packet.bookingId);
          this.notificationsService.dispatch({
            userId: booking.ownerId,
            channel: 'critical_security',
            title: `Cảnh báo an ninh GPS mức ${level} (Chống trộm)`,
            body: `Phát hiện tín hiệu rủi ro ${score}/100 trên xe ${packet.vehicleId}. Mở theo dõi vị trí realtime (KHÔNG ngắt máy từ xa khi xe chạy).`,
            targetRole: 'OWNER',
          });
        } catch {
          // Device packet may refer to a synthetic stress-test vehicle/booking
        }
      }
    }

    const record: TheftRiskEvaluationRecord = {
      alertId: randomUUID(),
      deviceId: packet.deviceId,
      vehicleId: packet.vehicleId,
      bookingId: packet.bookingId ?? null,
      latitude: packet.latitude,
      longitude: packet.longitude,
      riskScore: score,
      level,
      remoteEngineCutoffAllowed: false,
      smsFallbackTriggered,
      suppressedByRenter,
      suppressionReason: suppression?.reasonCode ?? null,
      processedAt: new Date().toISOString(),
    };

    this.latestByVehicle.set(packet.vehicleId, record);
    if (packet.bookingId) {
      this.latestByBooking.set(packet.bookingId, record);
    }
    if (level !== 'L0') {
      this.alerts.push(record);
      if (this.alerts.length > 5000) {
        this.alerts.splice(0, this.alerts.length - 5000);
      }
    }
    return record;
  }

  submitRenterFalseAlarmResponse(
    bookingId: string,
    reasonCode: 'UNDERGROUND_BASEMENT' | 'CAR_WASH_MAINTENANCE',
  ) {
    this.renterSuppressions.set(bookingId, {
      reasonCode,
      suppressedAt: new Date().toISOString(),
    });
    const latest = this.latestByBooking.get(bookingId);
    if (latest && (latest.level === 'L3' || latest.level === 'L4')) {
      this.suppressedL3PlusAlerts += 1;
      latest.level = 'L1';
      latest.suppressedByRenter = true;
      latest.suppressionReason = reasonCode;
    }
    return {
      bookingId,
      reasonCode,
      acknowledged: true,
      downgradedToLevel: latest?.level ?? 'L0',
      remoteEngineCutoffAllowed: false as const,
    };
  }

  getOwnerGpsTracking(bookingId: string) {
    const booking = this.bookingsService.getBookingById(bookingId);
    const coarseMinutes = this.systemConfigService.getInteger('iot.p2p_coarse_refresh_minutes');
    const latest =
      this.latestByBooking.get(bookingId) ?? this.latestByVehicle.get(booking.vehicleId);
    if (!latest) {
      throw new NotFoundException({
        code: 'GPS_TELEMETRY_NOT_AVAILABLE',
        message: `No GPS telemetry received yet for booking ${bookingId}.`,
      });
    }

    // BR-14 Privacy Rule: P2P owner gets 15-30 min coarse interval when < L3; realtime ONLY when >= L3!
    const isRealtimeAllowed = latest.level === 'L3' || latest.level === 'L4';
    return {
      bookingId,
      vehicleId: booking.vehicleId,
      trackingMode: isRealtimeAllowed ? 'REALTIME_ALERT_L3_PLUS' : 'COARSE_PRIVACY_INTERVAL',
      refreshIntervalMinutes: isRealtimeAllowed ? 0 : coarseMinutes,
      latitude: isRealtimeAllowed ? latest.latitude : Number(latest.latitude.toFixed(2)),
      longitude: isRealtimeAllowed ? latest.longitude : Number(latest.longitude.toFixed(2)),
      riskScore: latest.riskScore,
      level: latest.level,
      suppressedByRenter: latest.suppressedByRenter,
      remoteEngineCutoffAllowed: false as const,
      recordedAt: latest.processedAt,
    };
  }

  getSecurityAlertsOverview() {
    const l3FalseAlarmRate =
      this.totalL3PlusAlerts > 0
        ? Number((this.suppressedL3PlusAlerts / this.totalL3PlusAlerts).toFixed(4))
        : 0;
    return {
      totalDevicesTracked: this.latestByVehicle.size,
      totalL3PlusAlerts: this.totalL3PlusAlerts,
      suppressedL3PlusAlerts: this.suppressedL3PlusAlerts,
      gpsL3FalseAlarmRate: l3FalseAlarmRate,
      remoteEngineCutoffAllowed: false as const,
      recentAlerts: this.alerts.slice(-50).reverse(),
    };
  }
}
