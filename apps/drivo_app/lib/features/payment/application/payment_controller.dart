import 'dart:convert';

import 'package:drivo_core/drivo_core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/config/system_config_provider.dart';
import '../../../core/network/api_client_provider.dart';
import '../../../core/security/security_guard.dart';
import '../../../shared/domain/session_state.dart';
import '../data/repositories/payment_repository_impl.dart';
import '../domain/entities/payment_entities.dart';
import '../domain/repositories/payment_repository.dart';
import '../domain/usecases/payment_and_cancellation_usecases.dart';

/// Khóa cô lập Thanh toán / Hủy chuyến / Hợp đồng / Bảo hiểm theo `(bookingId, activeRole)`.
typedef PaymentSessionKey = ({String bookingId, UserRole activeRole});

final paymentRepositoryProvider = Provider<PaymentRepository>((ref) {
  return PaymentRepositoryImpl(
    apiClient: ref.watch(drivoApiClientProvider),
    readSystemConfig: () => ref.read(systemConfigProvider),
  );
});

@immutable
final class PaymentUiState {
  const PaymentUiState({
    required this.bookingId,
    required this.activeRole,
    required this.selectedChannel,
    required this.ipnStage,
    this.policy,
    this.schedule,
    this.activeIntent,
    this.cancellationPreview,
    this.contract,
    this.insuranceCertificate,
    this.lastDeepLinkUri,
    this.isBusy = false,
    this.errorMessage,
    this.statusBanner,
  });

  final String bookingId;
  final UserRole activeRole;
  final PaymentChannelType selectedChannel;
  final PaymentIpnStage ipnStage;
  final PaymentPolicyConfig? policy;
  final PaymentScheduleEntity? schedule;
  final PaymentIntentEntity? activeIntent;
  final CancellationPreviewEntity? cancellationPreview;
  final ElectronicContractEntity? contract;
  final TripInsuranceCertificateEntity? insuranceCertificate;
  final String? lastDeepLinkUri;
  final bool isBusy;
  final String? errorMessage;
  final String? statusBanner;

  bool get canUnlockCheckIn => schedule?.canUnlockCheckIn ?? false;

  PaymentUiState copyWith({
    PaymentChannelType? selectedChannel,
    PaymentIpnStage? ipnStage,
    PaymentPolicyConfig? policy,
    PaymentScheduleEntity? schedule,
    PaymentIntentEntity? activeIntent,
    CancellationPreviewEntity? cancellationPreview,
    ElectronicContractEntity? contract,
    TripInsuranceCertificateEntity? insuranceCertificate,
    String? lastDeepLinkUri,
    bool? isBusy,
    String? errorMessage,
    bool clearError = false,
    String? statusBanner,
  }) {
    return PaymentUiState(
      bookingId: bookingId,
      activeRole: activeRole,
      selectedChannel: selectedChannel ?? this.selectedChannel,
      ipnStage: ipnStage ?? this.ipnStage,
      policy: policy ?? this.policy,
      schedule: schedule ?? this.schedule,
      activeIntent: activeIntent ?? this.activeIntent,
      cancellationPreview: cancellationPreview ?? this.cancellationPreview,
      contract: contract ?? this.contract,
      insuranceCertificate: insuranceCertificate ?? this.insuranceCertificate,
      lastDeepLinkUri: lastDeepLinkUri ?? this.lastDeepLinkUri,
      isBusy: isBusy ?? this.isBusy,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
      statusBanner: statusBanner ?? this.statusBanner,
    );
  }
}

/// Điều phối Thanh toán TGTT 2 nhịp (`BR-05`), Hủy chuyến v1 (`BR-02`),
/// Hợp đồng điện tử CA Law 2023 và Bảo hiểm chuyến (`BR-04`) bằng Riverpod `autoDispose`.
final class PaymentController extends Notifier<PaymentUiState> {
  PaymentController(this.arg);

  final PaymentSessionKey arg;
  final PaymentScheduleEvaluator _scheduleEvaluator =
      const PaymentScheduleEvaluator();

  @override
  PaymentUiState build() {
    return PaymentUiState(
      bookingId: arg.bookingId,
      activeRole: arg.activeRole,
      selectedChannel: PaymentChannelType.vietQr,
      ipnStage: PaymentIpnStage.idle,
    );
  }

  Future<void> loadAll() async {
    state = state.copyWith(isBusy: true, clearError: true);
    final repo = ref.read(paymentRepositoryProvider);
    final policyRes = await repo.loadPolicyConfig();
    final scheduleRes = await repo.loadPaymentSchedule(
      bookingId: state.bookingId,
    );
    final contractRes = await repo.loadElectronicContract(
      bookingId: state.bookingId,
    );
    final insuranceRes = await repo.loadInsuranceCertificate(
      bookingId: state.bookingId,
    );

    final policy = policyRes.when(success: (v) => v, failure: (_) => null);
    final schedule = scheduleRes.when(success: (v) => v, failure: (_) => null);
    final contract = contractRes.when(success: (v) => v, failure: (_) => null);
    final insurance = insuranceRes.when(
      success: (v) => v,
      failure: (_) => null,
    );

    state = state.copyWith(
      policy: policy,
      schedule: schedule,
      contract: contract,
      insuranceCertificate: insurance,
      isBusy: false,
      clearError: true,
    );
  }

  void selectChannel(PaymentChannelType channel) {
    state = state.copyWith(selectedChannel: channel, clearError: true);
  }

  Future<bool> initiatePaymentStep(PaymentStepType stepType) async {
    final guardDecision = ref
        .read(securityGuardProvider)
        .evaluateSensitiveOperation(
          SensitiveOperationCategory.financialPaymentOrPreauth,
        );
    if (guardDecision.isHardBlocked) {
      state = state.copyWith(
        isBusy: false,
        errorMessage: guardDecision.messageVi,
      );
      return false;
    }

    state = state.copyWith(isBusy: true, clearError: true);
    final repo = ref.read(paymentRepositoryProvider);
    final res = await repo.createPaymentIntent(
      bookingId: state.bookingId,
      stepType: stepType,
      channel: state.selectedChannel,
    );
    return res.when(
      success: (intent) {
        state = state.copyWith(
          activeIntent: intent,
          ipnStage: PaymentIpnStage.awaitingPspTransfer,
          isBusy: false,
          clearError: true,
          statusBanner:
              'Đã tạo yêu cầu thanh toán TGTT ${intent.amount.format()}. Trạng thái chỉ xác nhận sau IPN server-to-server.',
        );
        return true;
      },
      failure: (err) {
        state = state.copyWith(isBusy: false, errorMessage: err.message);
        return false;
      },
    );
  }

  /// Xử lý Deep Link quay lại từ ứng dụng thanh toán (`app_links`).
  ///
  /// BẤT BIẾN: KHÔNG BAO GIỜ tự chuyển `bookingPhase` sang `CONFIRMED` hay `READY_FOR_HANDOVER`!
  /// Chỉ đưa UI sang trạng thái chờ đối soát IPN/WebSocket máy chủ.
  void handleAppLinksReturn(Uri uri) {
    final matches = _scheduleEvaluator.matchesPaymentReturnLink(
      uri: uri,
      expectedBookingId: state.bookingId,
    );
    if (!matches) {
      return;
    }
    if (state.ipnStage == PaymentIpnStage.verifiedByServerIpn) {
      return;
    }
    state = state.copyWith(
      ipnStage: PaymentIpnStage.returnedViaDeepLinkWaitingIpn,
      lastDeepLinkUri: uri.toString(),
      statusBanner: 'Đã quay về từ cổng thanh toán — Đang chờ xác nhận đối soát IPN / WebSocket từ máy chủ TGTT.',
    );
  }

  /// Xử lý sự kiện WebSocket `/ws` từ Backend sau khi IPN HMAC được xác thực.
  Future<void> handleServerWebSocketEvent(Object? rawMessage) async {
    if (rawMessage is! String) {
      return;
    }
    try {
      final decoded = jsonDecode(rawMessage);
      if (decoded is! Map<String, Object?>) {
        return;
      }
      final eventBookingId = decoded['bookingId']?.toString();
      if (eventBookingId != state.bookingId) {
        return;
      }
      final statusRaw = (decoded['status'] ?? decoded['bookingStatus'])
          ?.toString();
      if (statusRaw == null || statusRaw.isEmpty) {
        return;
      }
      final nextPhase = TripBookingPhase.fromApiValue(statusRaw);
      await _applyVerifiedServerPhase(nextPhase);
    } catch (_) {
      // Bỏ qua frame WebSocket không hợp lệ.
    }
  }

  Future<void> pollServerIpnStatus() async {
    state = state.copyWith(isBusy: true, clearError: true);
    final repo = ref.read(paymentRepositoryProvider);
    final res = await repo.pollServerBookingStatus(bookingId: state.bookingId);
    await res.when(
      success: (phase) async {
        await _applyVerifiedServerPhase(phase);
      },
      failure: (err) async {
        state = state.copyWith(isBusy: false, errorMessage: err.message);
      },
    );
  }

  Future<bool> triggerDevSandboxIpn() async {
    final intent = state.activeIntent;
    if (intent == null) {
      state = state.copyWith(
        errorMessage: 'Chưa có Payment Intent để kích hoạt IPN sandbox.',
      );
      return false;
    }
    state = state.copyWith(isBusy: true, clearError: true);
    final repo = ref.read(paymentRepositoryProvider);
    final res = await repo.triggerSandboxIpnForDev(intent: intent);
    return res.when(
      success: (phase) async {
        await _applyVerifiedServerPhase(phase);
        return true;
      },
      failure: (err) async {
        state = state.copyWith(isBusy: false, errorMessage: err.message);
        return false;
      },
    );
  }

  Future<void> _applyVerifiedServerPhase(TripBookingPhase phase) async {
    final repo = ref.read(paymentRepositoryProvider);
    final scheduleRes = await repo.loadPaymentSchedule(
      bookingId: state.bookingId,
    );
    final updatedSchedule = scheduleRes.when(
      success: (s) => s,
      failure: (_) => state.schedule,
    );
    final confirmedByServer =
        phase == TripBookingPhase.confirmed ||
        phase == TripBookingPhase.pendingApproval ||
        phase == TripBookingPhase.readyForHandover;

    state = state.copyWith(
      schedule: updatedSchedule,
      ipnStage: confirmedByServer
          ? PaymentIpnStage.verifiedByServerIpn
          : state.ipnStage,
      isBusy: false,
      clearError: true,
      statusBanner: phase == TripBookingPhase.readyForHandover
          ? 'Máy chủ đã xác thực IPN đủ toàn bộ tiền thuê & cọc — Nút Check-in đã mở khóa (READY_FOR_HANDOVER).'
          : 'Máy chủ cập nhật trạng thái đơn: ${phase.labelVi} (${phase.apiValue}).',
    );
  }

  Future<void> loadCancellationPreview({
    required CancellationInitiator initiator,
    required bool isHolidayTrip,
    required DateTime bookedAtUtc,
    required DateTime pickupAtUtc,
    required int graceUsedThisMonth,
    required Money bookingDepositPaid,
    required Money remainingAndSecurityPaid,
  }) async {
    state = state.copyWith(isBusy: true, clearError: true);
    final repo = ref.read(paymentRepositoryProvider);
    final res = await repo.previewCancellation(
      bookingId: state.bookingId,
      initiator: initiator,
      isHolidayTrip: isHolidayTrip,
      bookedAtUtc: bookedAtUtc,
      pickupAtUtc: pickupAtUtc,
      renterGraceCancelsUsedThisMonth: graceUsedThisMonth,
      bookingDepositPaid: bookingDepositPaid,
      remainingAndSecurityPaid: remainingAndSecurityPaid,
    );
    res.when(
      success: (preview) {
        state = state.copyWith(
          cancellationPreview: preview,
          isBusy: false,
          clearError: true,
        );
      },
      failure: (err) {
        state = state.copyWith(isBusy: false, errorMessage: err.message);
      },
    );
  }

  Future<bool> confirmCancellation({
    required CancellationInitiator initiator,
    required String reason,
  }) async {
    state = state.copyWith(isBusy: true, clearError: true);
    final repo = ref.read(paymentRepositoryProvider);
    final res = await repo.confirmCancellation(
      bookingId: state.bookingId,
      initiator: initiator,
      reason: reason,
    );
    return res.when(
      success: (phase) async {
        await _applyVerifiedServerPhase(phase);
        return true;
      },
      failure: (err) async {
        state = state.copyWith(isBusy: false, errorMessage: err.message);
        return false;
      },
    );
  }

  Future<bool> signContractWithOtp(String otpCode) async {
    state = state.copyWith(isBusy: true, clearError: true);
    final repo = ref.read(paymentRepositoryProvider);
    final res = await repo.signContractWithOtp(
      bookingId: state.bookingId,
      otpCode: otpCode,
      signerRole: state.activeRole.name,
    );
    return res.when(
      success: (signed) {
        state = state.copyWith(
          contract: signed,
          isBusy: false,
          clearError: true,
          statusBanner:
              'Đã ký xác thực Hợp đồng điện tử ${signed.contractNumber} theo Luật GDĐT 2023.',
        );
        return true;
      },
      failure: (err) {
        state = state.copyWith(isBusy: false, errorMessage: err.message);
        return false;
      },
    );
  }

  Future<bool> acknowledgeInsuranceExclusions() async {
    state = state.copyWith(isBusy: true, clearError: true);
    final repo = ref.read(paymentRepositoryProvider);
    final res = await repo.acknowledgeInsuranceExclusions(
      bookingId: state.bookingId,
    );
    return res.when(
      success: (cert) {
        state = state.copyWith(
          insuranceCertificate: cert,
          isBusy: false,
          clearError: true,
          statusBanner:
              'Đã xác nhận danh sách điểm loại trừ bảo hiểm chuyến (${cert.policyNumber}).',
        );
        return true;
      },
      failure: (err) {
        state = state.copyWith(isBusy: false, errorMessage: err.message);
        return false;
      },
    );
  }
}

final paymentControllerProvider = NotifierProvider.autoDispose
    .family<PaymentController, PaymentUiState, PaymentSessionKey>(
      PaymentController.new,
    );
