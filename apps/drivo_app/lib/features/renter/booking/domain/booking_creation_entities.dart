import 'package:drivo_core/drivo_core.dart';
import 'package:meta/meta.dart';

/// Chế độ đặt xe: Instant Book (BR-12), Request-to-Book 1 xe, hoặc Multi-car RtB (V1.5, <= 3 xe).
enum BookingMode { instantBook, requestToBookSingle, requestToBookMultiV15 }

/// Gói thuê V1.5 + V2.0:
/// - Theo ngày tiêu chuẩn (khối 24h)
/// - Gói 12 giờ (CHỈ bãi xe nhân sự & CM1 > 0)
/// - Thuê tháng đơn giản (30 ngày TGTT)
/// - V2.0 WS 1: Gói theo giờ 4h / 6h / 8h (CHỈ xe có IoT Tier-2 Keyless ổn định & CM1 > 0).
enum RentalPackageType {
  dailyStandard('DAILY_STANDARD', 'Thuê theo ngày (khối 24h)'),
  package12hStaffedFleet(
    'PACKAGE_12H',
    'Gói 12 giờ (Bãi xe nhân sự · CM1 > 0)',
  ),
  monthlySimple('MONTHLY_SIMPLE', 'Thuê tháng đơn giản (30 ngày TGTT)'),
  hourly4hTier2('HOURLY_4H', 'Gói 4 giờ (IoT Tier-2 · CM1 > 0)'),
  hourly6hTier2('HOURLY_6H', 'Gói 6 giờ (IoT Tier-2 · CM1 > 0)'),
  hourly8hTier2('HOURLY_8H', 'Gói 8 giờ (IoT Tier-2 · CM1 > 0)');

  const RentalPackageType(this.apiValue, this.labelVi);
  final String apiValue;
  final String labelVi;

  bool get isHourlyTier2 =>
      this == RentalPackageType.hourly4hTier2 ||
      this == RentalPackageType.hourly6hTier2 ||
      this == RentalPackageType.hourly8hTier2;

  int? get hourlyDurationHours => switch (this) {
    RentalPackageType.hourly4hTier2 => 4,
    RentalPackageType.hourly6hTier2 => 6,
    RentalPackageType.hourly8hTier2 => 8,
    _ => null,
  };
}

/// Nghiệp vụ thuần Dart V2.0 WS 1: Gói thuê tự lái theo giờ 4h / 6h / 8h
/// CHỈ mở khi `hasStableTier2Keyless == true && estimatedHourlyCm1Vnd > 0`.
final class HourlyBookingV20PolicyUseCase {
  const HourlyBookingV20PolicyUseCase();

  Result<int> computeHourlyPackageTotalVnd({
    required RentalPackageType packageType,
    required int dailyAllInVnd,
    required bool featureFlagEnabled,
    required bool hasStableTier2Keyless,
    required int estimatedHourlyCm1Vnd,
    required double rateFactor4h,
    required double rateFactor6h,
    required double rateFactor8h,
    int voucherDiscountVnd = 0,
  }) {
    if (!packageType.isHourlyTier2) {
      return const FailureResult<int>(
        ValidationFailure(
          message: 'Gói thuê không thuộc chế độ tự lái theo giờ 4h–8h.',
          code: 'NOT_AN_HOURLY_PACKAGE',
        ),
      );
    }
    if (!featureFlagEnabled) {
      return const FailureResult<int>(
        ValidationFailure(
          message: 'Tính năng thuê tự lái theo giờ 4h/6h/8h đang tắt bởi Feature Flag.',
          code: 'HOURLY_FLAG_DISABLED',
        ),
      );
    }
    if (!hasStableTier2Keyless || estimatedHourlyCm1Vnd <= 0) {
      return const FailureResult<int>(
        ValidationFailure(
          message: 'Gói 4h/6h/8h CHỈ mở cho xe lắp IoT Tier-2 Keyless ổn định và có biên CM1 dương.',
          code: 'HOURLY_REQUIRES_TIER2_KEYLESS_AND_POSITIVE_CM1',
        ),
      );
    }
    final factor = switch (packageType) {
      RentalPackageType.hourly4hTier2 => rateFactor4h,
      RentalPackageType.hourly6hTier2 => rateFactor6h,
      RentalPackageType.hourly8hTier2 => rateFactor8h,
      _ => rateFactor4h,
    };
    final raw = (dailyAllInVnd * factor).round();
    final afterVoucher = (raw - voucherDiscountVnd).clamp(0, raw);
    return Success<int>(afterVoucher);
  }
}

/// Nghiệp vụ thuần Dart kiểm soát gói thuê V1.5 (12h, tháng đơn giản) và Multi-car RtB (<= 3 xe).
final class BookingV15PolicyUseCase {
  const BookingV15PolicyUseCase();

  Result<int> computePackageTotalVnd({
    required RentalPackageType packageType,
    required int standardTripTotalVnd,
    required int dailyAllInVnd,
    required bool isStaffedFleet,
    required int estimated12hCm1Vnd,
    required double package12hRateFactor,
    required double monthlyDiscountRate,
    int voucherDiscountVnd = 0,
  }) {
    if (packageType == RentalPackageType.package12hStaffedFleet) {
      if (!isStaffedFleet || estimated12hCm1Vnd <= 0) {
        return const FailureResult<int>(
          ValidationFailure(
            message: 'Gói 12 giờ chỉ mở cho xe thuộc bãi có nhân sự trực và biên CM1 > 0.',
            code: 'PACKAGE_12H_NOT_ELIGIBLE',
          ),
        );
      }
      final raw = (dailyAllInVnd * package12hRateFactor).round();
      final afterVoucher = (raw - voucherDiscountVnd).clamp(0, raw);
      return Success<int>(afterVoucher);
    }

    if (packageType == RentalPackageType.monthlySimple) {
      final rawMonthly = (dailyAllInVnd * 30 * (1.0 - monthlyDiscountRate))
          .round();
      final afterVoucher = (rawMonthly - voucherDiscountVnd).clamp(
        0,
        rawMonthly,
      );
      return Success<int>(afterVoucher);
    }

    final afterVoucher = (standardTripTotalVnd - voucherDiscountVnd).clamp(
      0,
      standardTripTotalVnd,
    );
    return Success<int>(afterVoucher);
  }

  Result<List<String>> validateMultiCarRtbSelection({
    required List<String> vehicleIds,
    required bool featureFlagEnabled,
    required int maxAllowedCars,
  }) {
    final unique = vehicleIds.toSet().toList(growable: false);
    if (unique.length <= 1) {
      return Success<List<String>>(unique);
    }
    if (!featureFlagEnabled) {
      return const FailureResult<List<String>>(
        ValidationFailure(
          message: 'Request-to-Book đa xe đang tắt bởi Feature Flag (chỉ gửi 1 xe/lần).',
          code: 'MULTI_CAR_RTB_FLAG_DISABLED',
        ),
      );
    }
    final limit = maxAllowedCars > 0 ? maxAllowedCars : 3;
    if (unique.length > limit) {
      return FailureResult<List<String>>(
        ValidationFailure(
          message:
              'Request-to-Book đa xe chỉ cho phép tối đa $limit xe cùng lúc; khi chủ xe đầu tiên duyệt sẽ tự hủy ngay các yêu cầu còn lại.',
          code: 'MULTI_CAR_RTB_LIMIT_EXCEEDED',
        ),
      );
    }
    return Success<List<String>>(unique);
  }
}

@immutable
final class BookingCreationInput {
  const BookingCreationInput({
    required this.vehicleId,
    required this.vehicleTitle,
    required this.startAtUtc,
    required this.endAtUtc,
    required this.requestedMode,
    required this.vehicleCalendarHealthScore,
    required this.minInstantBookCalendarHealth,
    required this.acceptedInsuranceExclusions,
    required this.deliveryRequested,
    required this.deliveryFeeVnd,
    required this.totalCustomerVnd,
    required this.securityDepositVnd,
    required this.secondaryDriverIds,
  });

  final String vehicleId;
  final String vehicleTitle;
  final DateTime startAtUtc;
  final DateTime endAtUtc;
  final BookingMode requestedMode;
  final double vehicleCalendarHealthScore;
  final double minInstantBookCalendarHealth;
  final bool acceptedInsuranceExclusions;
  final bool deliveryRequested;
  final int deliveryFeeVnd;
  final int totalCustomerVnd;
  final int securityDepositVnd;
  final List<String> secondaryDriverIds;
}

@immutable
final class CreatedBookingReceipt {
  const CreatedBookingReceipt({
    required this.bookingId,
    required this.vehicleId,
    required this.vehicleTitle,
    required this.statusApiValue,
    required this.instantBook,
    required this.startAtUtc,
    required this.endAtUtc,
    required this.totalCustomerVnd,
    required this.securityDepositVnd,
    required this.holdExpiresAtUtc,
  });

  final String bookingId;
  final String vehicleId;
  final String vehicleTitle;
  final String statusApiValue;
  final bool instantBook;
  final DateTime startAtUtc;
  final DateTime endAtUtc;
  final int totalCustomerVnd;
  final int securityDepositVnd;
  final DateTime holdExpiresAtUtc;
}

abstract interface class BookingCreationRepository {
  Future<Result<CreatedBookingReceipt>> createBooking(
    BookingCreationInput input, {
    required int bookingHoldTtlMinutes,
  });
}

/// Nghiệp vụ tạo đơn MVP (`BR-12` Calendar Health gating Instant Book, tối đa 2 người lái phụ).
final class CreateBookingUseCase {
  const CreateBookingUseCase(this._repository);

  final BookingCreationRepository _repository;

  Future<Result<CreatedBookingReceipt>> execute(
    BookingCreationInput input, {
    required int bookingHoldTtlMinutes,
  }) {
    if (!input.acceptedInsuranceExclusions) {
      return Future<Result<CreatedBookingReceipt>>.value(
        const FailureResult<CreatedBookingReceipt>(
          ValidationFailure(
            message: 'Cần xác nhận đã đọc danh mục loại trừ bảo hiểm trước khi tạo đơn.',
            code: 'INSURANCE_EXCLUSIONS_NOT_ACCEPTED',
          ),
        ),
      );
    }
    if (!input.endAtUtc.isAfter(input.startAtUtc)) {
      return Future<Result<CreatedBookingReceipt>>.value(
        const FailureResult<CreatedBookingReceipt>(
          ValidationFailure(
            message: 'Thời gian trả xe phải sau thời gian nhận xe.',
            code: 'INVALID_DATE_RANGE',
          ),
        ),
      );
    }
    if (input.secondaryDriverIds.length > 2) {
      return Future<Result<CreatedBookingReceipt>>.value(
        const FailureResult<CreatedBookingReceipt>(
          ValidationFailure(
            message: 'Mỗi đơn đặt xe chỉ cho phép tối đa 2 người lái phụ.',
            code: 'TOO_MANY_SECONDARY_DRIVERS',
          ),
        ),
      );
    }

    // BR-12: Tự động hạ về Request-to-Book 1 xe nếu Calendar Health chưa đạt chuẩn Instant Book.
    final effectiveMode =
        input.requestedMode == BookingMode.instantBook &&
            input.vehicleCalendarHealthScore >=
                input.minInstantBookCalendarHealth
        ? BookingMode.instantBook
        : BookingMode.requestToBookSingle;

    final normalizedInput = BookingCreationInput(
      vehicleId: input.vehicleId,
      vehicleTitle: input.vehicleTitle,
      startAtUtc: input.startAtUtc,
      endAtUtc: input.endAtUtc,
      requestedMode: effectiveMode,
      vehicleCalendarHealthScore: input.vehicleCalendarHealthScore,
      minInstantBookCalendarHealth: input.minInstantBookCalendarHealth,
      acceptedInsuranceExclusions: input.acceptedInsuranceExclusions,
      deliveryRequested: input.deliveryRequested,
      deliveryFeeVnd: input.deliveryFeeVnd,
      totalCustomerVnd: input.totalCustomerVnd,
      securityDepositVnd: input.securityDepositVnd,
      secondaryDriverIds: input.secondaryDriverIds,
    );

    return _repository.createBooking(
      normalizedInput,
      bookingHoldTtlMinutes: bookingHoldTtlMinutes,
    );
  }
}
