import 'dart:typed_data';

import 'package:drivo_core/drivo_core.dart';
import 'package:meta/meta.dart';

/// Hãng máy hỗ trợ hướng dẫn đặt chip NFC CCCD.
@immutable
final class EkycAntennaProfile {
  const EkycAntennaProfile({
    required this.brandId,
    required this.brandName,
    required this.zoneDescriptionVi,
    required this.instructionVi,
  });

  final String brandId;
  final String brandName;
  final String zoneDescriptionVi;
  final String instructionVi;

  static const String metalCaseWarningVi =
      'Tháo ốp lưng kim loại, ốp dày hoặc thẻ từ sau điện thoại trước khi chạm chip CCCD.';

  static const List<EkycAntennaProfile> presets = <EkycAntennaProfile>[
    EkycAntennaProfile(
      brandId: 'samsung',
      brandName: 'Samsung',
      zoneDescriptionVi: 'Giữa mặt lưng (dưới cụm camera)',
      instructionVi:
          'Áp sát chip vàng CCCD vào giữa mặt lưng và giữ yên 3–5 giây.',
    ),
    EkycAntennaProfile(
      brandId: 'xiaomi',
      brandName: 'Xiaomi / Redmi',
      zoneDescriptionVi: 'Nửa trên mặt lưng (cạnh cụm camera)',
      instructionVi: 'Đặt chip CCCD cạnh cụm camera sau, giữ cố định tới khi hoàn tất đọc chip.',
    ),
    EkycAntennaProfile(
      brandId: 'oppo',
      brandName: 'Oppo / Realme',
      zoneDescriptionVi: '1/3 phía trên mặt lưng',
      instructionVi: 'Chạm thẻ CCCD vào phần trên mặt lưng và không di chuyển.',
    ),
    EkycAntennaProfile(
      brandId: 'iphone',
      brandName: 'iPhone',
      zoneDescriptionVi: 'Đỉnh trên cùng (gần loa thoại)',
      instructionVi:
          'Đưa cạnh đỉnh iPhone áp vào chip vàng CCCD đặt trên mặt phẳng.',
    ),
  ];
}

@immutable
final class EkycVerificationSummary {
  const EkycVerificationSummary({
    required this.verificationId,
    required this.verified,
    required this.kycLevelCode,
    required this.maskedCccd,
    required this.livenessScore,
    required this.firstAttemptSuccess,
    required this.fallbackRequired,
    required this.enhancedReviewRequired,
    this.vehicleValueCapVnd,
    this.fallbackInstruction,
  });

  final String verificationId;
  final bool verified;
  final String kycLevelCode;
  final String maskedCccd;
  final double livenessScore;
  final bool firstAttemptSuccess;
  final bool fallbackRequired;
  final bool enhancedReviewRequired;
  final int? vehicleValueCapVnd;
  final String? fallbackInstruction;
}

@immutable
final class DriverLicenseSubmission {
  const DriverLicenseSubmission({
    required this.licenseNumber,
    required this.licenseClass,
    required this.isAutomaticOnly,
    required this.issuedAtIso,
    required this.expiresAtIso,
    required this.holderBirthDateIso,
  });

  final String licenseNumber;
  final String licenseClass;
  final bool isAutomaticOnly;
  final String issuedAtIso;
  final String expiresAtIso;
  final String holderBirthDateIso;
}

@immutable
final class DriverLicenseSubmissionReceipt {
  const DriverLicenseSubmissionReceipt({
    required this.id,
    required this.maskedLicenseNumber,
    required this.licenseClass,
    required this.isAutomaticOnly,
    required this.status,
    required this.reviewSlaDeadlineUtc,
  });

  final String id;
  final String maskedLicenseNumber;
  final String licenseClass;
  final bool isAutomaticOnly;
  final String status;
  final DateTime reviewSlaDeadlineUtc;
}

@immutable
final class SecondaryDriverProfile {
  const SecondaryDriverProfile({
    required this.driverUserId,
    required this.displayName,
    required this.maskedCccd,
    required this.licenseClass,
    required this.ekycVerified,
    required this.licenseVerified,
  });

  final String driverUserId;
  final String displayName;
  final String maskedCccd;
  final String licenseClass;
  final bool ekycVerified;
  final bool licenseVerified;

  bool get isEligibleAsDriver => ekycVerified && licenseVerified;
}

/// Tiện ích xóa trắng bộ đệm ảnh nhạy cảm ngay sau khi tải lên máy chủ
/// (tuân thủ Luật 91/2025 — TUYỆT ĐỐI không lưu ảnh CCCD/GPLX/selfie lâu dài trên máy).
abstract final class EphemeralImageBufferGuard {
  static void wipeBytes(Uint8List buffer) {
    if (buffer.isNotEmpty) {
      buffer.fillRange(0, buffer.length, 0);
    }
  }
}

/// Nghiệp vụ quản lý Người lái phụ (tối đa 2 người/chuyến, bắt buộc eKYC + GPLX hợp lệ).
final class ValidateSecondaryDriversUseCase {
  const ValidateSecondaryDriversUseCase();

  static const int maxSecondaryDriversPerBooking = 2;

  Result<List<SecondaryDriverProfile>> addDriver({
    required List<SecondaryDriverProfile> current,
    required SecondaryDriverProfile candidate,
  }) {
    if (current.length >= maxSecondaryDriversPerBooking) {
      return const FailureResult<List<SecondaryDriverProfile>>(
        ValidationFailure(
          message: 'Mỗi chuyến chỉ cho phép tối đa 2 người lái phụ.',
          code: 'MAX_SECONDARY_DRIVERS_EXCEEDED',
        ),
      );
    }
    if (current.any((d) => d.driverUserId == candidate.driverUserId)) {
      return const FailureResult<List<SecondaryDriverProfile>>(
        ValidationFailure(
          message: 'Người lái phụ này đã có trong danh sách chuyến.',
          code: 'DUPLICATE_SECONDARY_DRIVER',
        ),
      );
    }
    if (!candidate.isEligibleAsDriver) {
      return const FailureResult<List<SecondaryDriverProfile>>(
        ValidationFailure(
          message: 'Người lái phụ bắt buộc hoàn tất eKYC NFC CCCD và có GPLX đã xác minh trước khi ghi vào hợp đồng & bảo hiểm.',
          code: 'SECONDARY_DRIVER_NOT_VERIFIED',
        ),
      );
    }
    return Success<List<SecondaryDriverProfile>>(
      List<SecondaryDriverProfile>.unmodifiable(<SecondaryDriverProfile>[
        ...current,
        candidate,
      ]),
    );
  }
}

abstract interface class EkycRepository {
  Future<bool> hasNfcHardware();

  Stream<int> watchNfcProgressPercent();

  Future<Result<EkycVerificationSummary>> runCccdNfcAndLiveness({
    required String deviceModelHint,
    required bool hardwareHasNfc,
  });

  Future<Result<DriverLicenseSubmissionReceipt>> submitDriverLicenseOcr({
    required DriverLicenseSubmission submission,
    required Uint8List frontImageBuffer,
    required Uint8List backImageBuffer,
  });
}
