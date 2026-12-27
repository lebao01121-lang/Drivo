import { Injectable } from '@nestjs/common';
import { randomInt, randomUUID } from 'node:crypto';
import { BookingsService } from '../bookings/bookings.service';
import { NotificationsService } from '../notifications/notifications.service';
import { SystemConfigService } from '../system-config/system-config.service';

export interface KeylessTelemetrySample {
  id: string;
  bookingId: string;
  vehicleId: string;
  iotBoxId: string;
  channel: 'BLE' | 'CELLULAR_4G' | 'KEYPAD_OTP' | 'SMART_KEYBOX';
  success: boolean;
  latencyMs: number;
  batteryVolts: number;
  errorCode: string | null;
  recordedAt: string;
}

export interface LowBatteryAlertRecord {
  vehicleId: string;
  iotBoxId: string;
  batteryVolts: number;
  detectedAt: string;
}

export interface KeylessTechTicketRecord {
  ticketId: string;
  bookingId: string;
  userId: string;
  reason: string;
  slaMinutes: number;
  slaDeadlineAt: string;
  resolvedAt: string | null;
  createdAt: string;
}

@Injectable()
export class KeylessFallbackService {
  private readonly samples: KeylessTelemetrySample[] = [];
  private readonly lowBatteryAlerts: LowBatteryAlertRecord[] = [];
  private readonly techTickets: KeylessTechTicketRecord[] = [];

  constructor(
    private readonly systemConfigService: SystemConfigService,
    private readonly bookingsService: BookingsService,
    private readonly notificationsService: NotificationsService,
  ) {}

  triggerFallback(
    userId: string,
    input: {
      bookingId: string;
      failedTier: 'L1_BLE_4G' | 'L2_KEYPAD_OTP';
      failureReason: string;
      biometricReauthProof?: string;
    },
  ) {
    const booking = this.bookingsService.getBookingById(input.bookingId);
    const otpTtlMinutes = this.systemConfigService.getInteger(
      'iot.tier2_fallback_l2_otp_ttl_minutes',
    );
    const l3TechSlaMinutes = this.systemConfigService.getInteger(
      'iot.tier2_fallback_l3_tech_sla_minutes',
    );
    const fallbackId = randomUUID();
    const expiresAt = new Date(Date.now() + otpTtlMinutes * 60 * 1000).toISOString();

    if (input.failedTier === 'L1_BLE_4G') {
      const otp = String(randomInt(100000, 999999));
      return {
        fallbackId,
        bookingId: booking.id,
        nextTier: 'L2_KEYPAD_OTP' as const,
        oneTimeKeypadOtp: otp,
        emergencyKeyboxPin: null,
        expiresAt,
        techSupportTicketId: null,
        techSlaMinutes: null,
        instructionsVi:
          'Mở khóa BLE/4G không thành công. Nhập mã OTP một lần trên bàn phím cửa xe (L2 Keypad OTP).',
        instructionsEn:
          'L1 BLE/4G unlock failed. Enter the one-time OTP on the vehicle door keypad (L2 Keypad OTP).',
      };
    }

    // L2 failed -> L3 Emergency Smart Key-box + <= 5 min remote tech support ticket
    const emergencyPin = String(randomInt(100000, 999999));
    const ticketId = `T2-TECH-${randomUUID().slice(0, 8).toUpperCase()}`;
    const now = Date.now();
    const ticket: KeylessTechTicketRecord = {
      ticketId,
      bookingId: booking.id,
      userId,
      reason: `L2 Keypad OTP failed (${input.failureReason}) -> escalated to L3 Emergency Smart Key-box`,
      slaMinutes: l3TechSlaMinutes,
      slaDeadlineAt: new Date(now + l3TechSlaMinutes * 60 * 1000).toISOString(),
      resolvedAt: null,
      createdAt: new Date(now).toISOString(),
    };
    this.techTickets.push(ticket);

    this.notificationsService.dispatch({
      userId: 'ops-tech-oncall',
      channel: 'critical_security',
      title: `Ticket kỹ thuật Keyless L3 (SLA <= ${l3TechSlaMinutes} phút)`,
      body: `Booking ${booking.id} chuyển sang L3 Hộp chìa khẩn cấp. Liên hệ khách trong <= ${l3TechSlaMinutes} phút.`,
      targetRole: 'ADMIN',
    });

    return {
      fallbackId,
      bookingId: booking.id,
      nextTier: 'L3_EMERGENCY_SMART_KEYBOX' as const,
      oneTimeKeypadOtp: null,
      emergencyKeyboxPin: emergencyPin,
      expiresAt,
      techSupportTicketId: ticketId,
      techSlaMinutes: l3TechSlaMinutes,
      instructionsVi: `Sử dụng mã PIN Hộp chìa khẩn cấp gắn kính xe. Kỹ thuật viên Drivo sẽ hỗ trợ từ xa trong <= ${l3TechSlaMinutes} phút.`,
      instructionsEn: `Use the Emergency Smart Key-box PIN mounted on the vehicle window. Drivo remote tech will assist within <= ${l3TechSlaMinutes} minutes.`,
    };
  }

  ingestTelemetry(input: {
    bookingId: string;
    vehicleId: string;
    iotBoxId: string;
    channel: 'BLE' | 'CELLULAR_4G' | 'KEYPAD_OTP' | 'SMART_KEYBOX';
    success: boolean;
    latencyMs: number;
    batteryVolts: number;
    errorCode?: string | null;
  }) {
    const nowIso = new Date().toISOString();
    this.samples.push({
      id: randomUUID(),
      bookingId: input.bookingId,
      vehicleId: input.vehicleId,
      iotBoxId: input.iotBoxId,
      channel: input.channel,
      success: input.success,
      latencyMs: Math.max(0, Math.round(input.latencyMs)),
      batteryVolts: input.batteryVolts,
      errorCode: input.errorCode ?? null,
      recordedAt: nowIso,
    });

    const minVolts = this.systemConfigService.getNumber('iot.tier2_low_battery_volts_threshold');
    if (input.batteryVolts < minVolts) {
      this.lowBatteryAlerts.push({
        vehicleId: input.vehicleId,
        iotBoxId: input.iotBoxId,
        batteryVolts: input.batteryVolts,
        detectedAt: nowIso,
      });
      this.notificationsService.dispatch({
        userId: 'ops-iot-monitor',
        channel: 'critical_security',
        title: `Cảnh báo ắc-quy thấp IoT (${input.batteryVolts}V < ${minVolts}V)`,
        body: `Xe ${input.vehicleId} (IoT ${input.iotBoxId}) điện áp thấp ${input.batteryVolts}V.`,
        targetRole: 'ADMIN',
      });
    }

    const summary = this.getTelemetrySummary();
    if (summary.slaBreached) {
      this.notificationsService.dispatch({
        userId: 'ops-iot-monitor',
        channel: 'critical_security',
        title: `Cảnh báo SLA mở khóa Tier-2 < ${(summary.slaTargetRate * 100).toFixed(1)}%`,
        body: `Tỷ lệ mở khóa hiện tại ${(summary.unlockSuccessRate * 100).toFixed(2)}% (${summary.successfulAttempts}/${summary.totalAttempts}).`,
        targetRole: 'ADMIN',
      });
    }
    return summary;
  }

  listTechTickets(): KeylessTechTicketRecord[] {
    return [...this.techTickets];
  }

  getTelemetrySummary() {
    const slaTargetRate = this.systemConfigService.getNumber('iot.tier2_unlock_sla_min_rate');
    const totalAttempts = this.samples.length;
    const successfulAttempts = this.samples.filter((s) => s.success).length;
    const unlockSuccessRate =
      totalAttempts > 0 ? Number((successfulAttempts / totalAttempts).toFixed(4)) : 1.0;
    const slaBreached = totalAttempts > 0 && unlockSuccessRate < slaTargetRate;

    return {
      totalAttempts,
      successfulAttempts,
      unlockSuccessRate,
      slaTargetRate,
      slaBreached,
      lowBatteryAlerts: this.lowBatteryAlerts.slice(-20),
      recentTickets: this.techTickets.slice(-20),
    };
  }
}
