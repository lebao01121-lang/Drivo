import 'package:drivo_core/drivo_core.dart';
import 'package:meta/meta.dart';

/// Hình thức bảo đảm chuyến đi V1.5 (`BR-11` — PCI DSS SAQ-A).
enum GuaranteeMethod {
  tgttBankDeposit('TGTT_BANK_DEPOSIT', 'Cọc chuyển khoản qua TGTT'),
  cardPreauth('CARD_PREAUTH', 'Phong tỏa hạn mức thẻ (Pre-auth 3DS2)'),
  zeroDepositWaiver(
    'ZERO_DEPOSIT_WAIVER',
    'Miễn cọc theo Hạng S (4 điều kiện)',
  );

  const GuaranteeMethod(this.apiValue, this.labelVi);
  final String apiValue;
  final String labelVi;
}

/// Hạng Điểm Tín nhiệm Drivo v1 (chỉ từ dữ liệu hợp pháp nội sàn).
enum TrustTierLevel {
  tierS('S', 'Hạng S'),
  tierA('A', 'Hạng A'),
  tierB('B', 'Hạng B'),
  tierC('C', 'Hạng C');

  const TrustTierLevel(this.code, this.labelVi);
  final String code;
  final String labelVi;

  static TrustTierLevel fromCode(String raw) {
    return switch (raw.trim().toUpperCase()) {
      'S' => TrustTierLevel.tierS,
      'A' => TrustTierLevel.tierA,
      'B' => TrustTierLevel.tierB,
      _ => TrustTierLevel.tierC,
    };
  }
}

/// Trạng thái vòng đời lệnh phong tỏa thẻ Pre-auth (`<= 7 ngày`).
enum PreauthLifecycleStatus {
  idle('IDLE', 'Chưa khởi tạo'),
  hostedPending('HOSTED_PENDING', 'Chờ xác thực 3DS2 tại cổng PSP'),
  authorizedHold('AUTHORIZED_HOLD', 'Đang phong tỏa hạn mức thẻ'),
  expiryWarning('EXPIRY_WARNING', 'Cảnh báo sắp hết hạn phong tỏa (<= 7 ngày)'),
  captured('CAPTURED', 'Đã khấu trừ phụ phí hợp lệ'),
  voidedReleased('VOIDED_RELEASED', 'Đã giải tỏa toàn bộ hạn mức');

  const PreauthLifecycleStatus(this.apiValue, this.labelVi);
  final String apiValue;
  final String labelVi;
}

@immutable
final class GuaranteePolicyInput {
  const GuaranteePolicyInput({
    required this.baseDepositVnd,
    required this.preauthMinVnd,
    required this.preauthMaxVnd,
    required this.maxPreauthHoldDays,
    required this.tripDays,
    required this.trustTier,
    required this.tierDepositFactor,
    required this.isTrustScoreLiveMode,
    required this.vehicleHasActiveGps,
    required this.ownerZeroDepositOptIn,
    this.ownerMinDepositFloorVnd = 0,
  });

  final int baseDepositVnd;
  final int preauthMinVnd;
  final int preauthMaxVnd;
  final int maxPreauthHoldDays;
  final int tripDays;
  final TrustTierLevel trustTier;
  final double tierDepositFactor;
  final bool isTrustScoreLiveMode;
  final bool vehicleHasActiveGps;
  final bool ownerZeroDepositOptIn;
  final int ownerMinDepositFloorVnd;
}

@immutable
final class GuaranteeOptionsSummary {
  const GuaranteeOptionsSummary({
    required this.tgttDepositVnd,
    required this.cardPreauthHoldVnd,
    required this.maxPreauthHoldDays,
    required this.preauthAllowedForTripDuration,
    required this.zeroDepositEligible,
    required this.zeroDepositMissingReasons,
    required this.trustTier,
    required this.isTrustScoreLiveMode,
  });

  /// Bất biến PCI DSS SAQ-A: ứng dụng tuyệt đối không có ô nhập số thẻ / CVV.
  static const bool rawCardPanInputAllowed = false;

  /// Bất biến BR-11: Pre-auth thẻ không bao giờ được dùng giữ cọc phạt nguội 30 ngày.
  static const bool preauthAllowedFor30dFineHold = false;

  final int tgttDepositVnd;
  final int cardPreauthHoldVnd;
  final int maxPreauthHoldDays;
  final bool preauthAllowedForTripDuration;
  final bool zeroDepositEligible;
  final List<String> zeroDepositMissingReasons;
  final TrustTierLevel trustTier;
  final bool isTrustScoreLiveMode;
}

@immutable
final class PreauthTimelineEvent {
  const PreauthTimelineEvent({
    required this.status,
    required this.timestampUtc,
    required this.descriptionVi,
  });

  final PreauthLifecycleStatus status;
  final DateTime timestampUtc;
  final String descriptionVi;
}

@immutable
final class PreauthSessionEntity {
  const PreauthSessionEntity({
    required this.preauthId,
    required this.bookingId,
    required this.hosted3ds2Url,
    required this.holdAmountVnd,
    required this.maxHoldDays,
    required this.status,
    required this.createdAtUtc,
    required this.expiresAtUtc,
    this.mitConsentId,
    this.mitConsentedAtUtc,
    this.cardTokenMasked,
    this.capturedAmountVnd = 0,
    this.timeline = const <PreauthTimelineEvent>[],
  });

  final String preauthId;
  final String bookingId;
  final String hosted3ds2Url;
  final int holdAmountVnd;
  final int maxHoldDays;
  final PreauthLifecycleStatus status;
  final DateTime createdAtUtc;
  final DateTime expiresAtUtc;
  final String? mitConsentId;
  final DateTime? mitConsentedAtUtc;
  final String? cardTokenMasked;
  final int capturedAmountVnd;
  final List<PreauthTimelineEvent> timeline;

  bool get hasExplicitMitConsent =>
      mitConsentId != null && mitConsentId!.trim().isNotEmpty;

  PreauthSessionEntity copyWith({
    PreauthLifecycleStatus? status,
    String? mitConsentId,
    DateTime? mitConsentedAtUtc,
    String? cardTokenMasked,
    int? capturedAmountVnd,
    List<PreauthTimelineEvent>? timeline,
  }) {
    return PreauthSessionEntity(
      preauthId: preauthId,
      bookingId: bookingId,
      hosted3ds2Url: hosted3ds2Url,
      holdAmountVnd: holdAmountVnd,
      maxHoldDays: maxHoldDays,
      status: status ?? this.status,
      createdAtUtc: createdAtUtc,
      expiresAtUtc: expiresAtUtc,
      mitConsentId: mitConsentId ?? this.mitConsentId,
      mitConsentedAtUtc: mitConsentedAtUtc ?? this.mitConsentedAtUtc,
      cardTokenMasked: cardTokenMasked ?? this.cardTokenMasked,
      capturedAmountVnd: capturedAmountVnd ?? this.capturedAmountVnd,
      timeline: timeline ?? this.timeline,
    );
  }
}

/// Nghiệp vụ thuần Dart đánh giá phương thức bảo đảm chuyến (`BR-11`),
/// kiểm soát 4 điều kiện miễn cọc, giới hạn hold <= 7 ngày, PCI SAQ-A và MIT Consent.
final class GuaranteePolicyUseCase {
  const GuaranteePolicyUseCase();

  static final RegExp _rawPanRegex = RegExp(r'\b(?:\d[ -]*?){13,19}\b');

  GuaranteeOptionsSummary evaluateOptions(GuaranteePolicyInput input) {
    final safeBase = input.baseDepositVnd > 0 ? input.baseDepositVnd : 0;
    final scaledDeposit = input.isTrustScoreLiveMode
        ? (safeBase * input.tierDepositFactor).round()
        : safeBase;
    // Quy định chủ xe chỉ được siết thêm mức cọc sàn, không hạ thấp hơn sàn nền tảng.
    final effectiveTgttDeposit = scaledDeposit < input.ownerMinDepositFloorVnd
        ? input.ownerMinDepositFloorVnd
        : scaledDeposit;

    final clampedPreauth = scaledDeposit.clamp(
      input.preauthMinVnd,
      input.preauthMaxVnd > input.preauthMinVnd
          ? input.preauthMaxVnd
          : input.preauthMinVnd,
    );

    final missingZeroDepositReasons = <String>[];
    if (!input.isTrustScoreLiveMode) {
      missingZeroDepositReasons.add(
        'Điểm Tín nhiệm đang ở chế độ SHADOW_MODE (chờ đủ dữ liệu để mở LIVE_MODE).',
      );
    }
    if (input.trustTier != TrustTierLevel.tierS) {
      missingZeroDepositReasons.add(
        'Yêu cầu đạt Hạng S (hiện tại: ${input.trustTier.labelVi}).',
      );
    }
    if (!input.vehicleHasActiveGps) {
      missingZeroDepositReasons.add(
        'Xe cần có thiết bị định vị GPS hoạt động.',
      );
    }
    if (!input.ownerZeroDepositOptIn) {
      missingZeroDepositReasons.add(
        'Chủ xe chưa bật tùy chọn cho phép miễn cọc với khách Hạng S.',
      );
    }

    final zeroDepositEligible = missingZeroDepositReasons.isEmpty;
    final maxDays = input.maxPreauthHoldDays > 0 ? input.maxPreauthHoldDays : 7;

    return GuaranteeOptionsSummary(
      tgttDepositVnd: zeroDepositEligible ? 0 : effectiveTgttDeposit,
      cardPreauthHoldVnd: clampedPreauth,
      maxPreauthHoldDays: maxDays,
      preauthAllowedForTripDuration: input.tripDays <= maxDays,
      zeroDepositEligible: zeroDepositEligible,
      zeroDepositMissingReasons: List<String>.unmodifiable(
        missingZeroDepositReasons,
      ),
      trustTier: input.trustTier,
      isTrustScoreLiveMode: input.isTrustScoreLiveMode,
    );
  }

  /// Kiểm tra tuân thủ PCI DSS SAQ-A: từ chối mọi payload chứa số thẻ PAN / CVV thô.
  Result<void> validatePciSaqA(Map<String, Object?> payload) {
    for (final entry in payload.entries) {
      final lowerKey = entry.key.toLowerCase();
      if (lowerKey.contains('cardnumber') ||
          lowerKey.contains('card_number') ||
          lowerKey == 'pan' ||
          lowerKey == 'cvv' ||
          lowerKey == 'cvc') {
        return const FailureResult<void>(
          ValidationFailure(
            message: 'Vi phạm PCI DSS SAQ-A: không được gửi hoặc lưu số thẻ/CVV thô qua ứng dụng Drivo.',
            code: 'PCI_SAQ_A_FORBIDDEN_RAW_CARD',
          ),
        );
      }
      final valueStr = entry.value?.toString() ?? '';
      if (_rawPanRegex.hasMatch(valueStr) && !lowerKey.contains('url')) {
        return const FailureResult<void>(
          ValidationFailure(
            message: 'Phát hiện chuỗi dạng số thẻ trong dữ liệu gửi đi — bị chặn theo chuẩn PCI DSS SAQ-A.',
            code: 'PCI_SAQ_A_PAN_DETECTED',
          ),
        );
      }
    }
    return const Success<void>(null);
  }

  /// Kiểm tra điều kiện khởi tạo Pre-auth và đồng ý MIT tách riêng.
  Result<void> validatePreauthInitiation({
    required int tripDays,
    required int maxHoldDays,
    required bool acceptedSeparateMitConsent,
    required bool usedForTrafficFineHold,
  }) {
    if (usedForTrafficFineHold) {
      return const FailureResult<void>(
        ValidationFailure(
          message: 'Không được dùng phong tỏa thẻ (Pre-auth) để giữ cọc phạt nguội 30 ngày.',
          code: 'PREAUTH_FORBIDDEN_FOR_FINE_HOLD',
        ),
      );
    }
    if (tripDays > maxHoldDays) {
      return FailureResult<void>(
        ValidationFailure(
          message:
              'Chuyến đi dài hơn $maxHoldDays ngày — vui lòng dùng Cọc chuyển khoản TGTT thay vì Pre-auth thẻ.',
          code: 'PREAUTH_HOLD_DURATION_EXCEEDED',
        ),
      );
    }
    if (!acceptedSeparateMitConsent) {
      return const FailureResult<void>(
        ValidationFailure(
          message: 'Cần đánh dấu đồng ý riêng biệt điều khoản trích thu MIT cho phụ phí hợp lệ sau chuyến.',
          code: 'MIT_CONSENT_REQUIRED',
        ),
      );
    }
    return const Success<void>(null);
  }
}

abstract interface class GuaranteeRepository {
  Future<Result<PreauthSessionEntity>> createHostedPreauthSession({
    required String bookingId,
    required int holdAmountVnd,
    required int maxHoldDays,
    required String mitConsentId,
  });

  Future<Result<PreauthSessionEntity>> refreshPreauthStatus({
    required PreauthSessionEntity current,
    required PreauthLifecycleStatus simulatedTargetStatus,
    int captureAmountVnd = 0,
  });

  Future<bool> launchHosted3ds2Url(String url);
}
