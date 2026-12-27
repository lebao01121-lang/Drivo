import 'package:drivo_core/drivo_core.dart';

import '../entities/payment_entities.dart';

/// Hợp đồng truy xuất & xử lý Thanh toán TGTT, Hủy chuyến, Hợp đồng điện tử & Bảo hiểm chuyến.
abstract interface class PaymentRepository {
  Future<Result<PaymentPolicyConfig>> loadPolicyConfig();

  Future<Result<PaymentScheduleEntity>> loadPaymentSchedule({
    required String bookingId,
  });

  Future<Result<PaymentIntentEntity>> createPaymentIntent({
    required String bookingId,
    required PaymentStepType stepType,
    required PaymentChannelType channel,
  });

  Future<Result<TripBookingPhase>> pollServerBookingStatus({
    required String bookingId,
  });

  Future<Result<TripBookingPhase>> triggerSandboxIpnForDev({
    required PaymentIntentEntity intent,
  });

  Future<Result<CancellationPreviewEntity>> previewCancellation({
    required String bookingId,
    required CancellationInitiator initiator,
    required bool isHolidayTrip,
    required DateTime bookedAtUtc,
    required DateTime pickupAtUtc,
    required int renterGraceCancelsUsedThisMonth,
    required Money bookingDepositPaid,
    required Money remainingAndSecurityPaid,
  });

  Future<Result<TripBookingPhase>> confirmCancellation({
    required String bookingId,
    required CancellationInitiator initiator,
    required String reason,
  });

  Future<Result<ElectronicContractEntity>> loadElectronicContract({
    required String bookingId,
  });

  Future<Result<ElectronicContractEntity>> signContractWithOtp({
    required String bookingId,
    required String otpCode,
    required String signerRole,
  });

  Future<Result<TripInsuranceCertificateEntity>> loadInsuranceCertificate({
    required String bookingId,
  });

  Future<Result<TripInsuranceCertificateEntity>>
  acknowledgeInsuranceExclusions({required String bookingId});
}
