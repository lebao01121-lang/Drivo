import 'package:drivo_core/drivo_core.dart';
import 'package:meta/meta.dart';

/// Điều kiện mở khóa Hộp khóa thông minh Tier-1 (WS 5 — V1.5):
/// chỉ cấp mã PIN 1 lần khi ĐỦ cả 4 điều kiện (thanh toán đủ + hợp đồng đã ký + Check-in 16+ điểm + sinh trắc học).
@immutable
final class Tier1KeyboxGateInput {
  const Tier1KeyboxGateInput({
    required this.bookingId,
    required this.isFullPaymentConfirmed,
    required this.isElectronicContractSigned,
    required this.isCheckIn16PointsCompleted,
    required this.isBiometricVerified,
  });

  final String bookingId;
  final bool isFullPaymentConfirmed;
  final bool isElectronicContractSigned;
  final bool isCheckIn16PointsCompleted;
  final bool isBiometricVerified;

  List<String> get missingConditionsVi {
    final missing = <String>[];
    if (!isFullPaymentConfirmed) {
      missing.add('Chưa xác nhận thanh toán đủ qua TGTT/Pre-auth.');
    }
    if (!isElectronicContractSigned) {
      missing.add('Chưa hoàn tất ký Hợp đồng điện tử hai bên.');
    }
    if (!isCheckIn16PointsCompleted) {
      missing.add('Chưa hoàn tất biên bản Check-in 16+ điểm.');
    }
    if (!isBiometricVerified) {
      missing.add('Cần xác thực sinh trắc học (FaceID / Vân tay) để nhận PIN.');
    }
    return List<String>.unmodifiable(missing);
  }

  bool get isEligible => missingConditionsVi.isEmpty;
}

@immutable
final class Tier1KeyboxPinSession {
  const Tier1KeyboxPinSession({
    required this.bookingId,
    required this.keyboxSerial,
    required this.oneTimePin,
    required this.maskedPinPreview,
    required this.validFromUtc,
    required this.validUntilUtc,
    required this.inMemoryOnly,
    required this.requiresFlagSecure,
  });

  final String bookingId;
  final String keyboxSerial;
  final String oneTimePin;
  final String maskedPinPreview;
  final DateTime validFromUtc;
  final DateTime validUntilUtc;
  final bool inMemoryOnly;
  final bool requiresFlagSecure;

  int remainingSecondsAt(DateTime nowUtc) {
    final diff = validUntilUtc.difference(nowUtc).inSeconds;
    return diff < 0 ? 0 : diff;
  }
}

@immutable
final class DevBleSpikeReport {
  const DevBleSpikeReport({
    required this.keyAlias,
    required this.algorithm,
    required this.publicKeySpkiBase64,
    required this.backedByStrongBoxOrSecureEnclave,
    required this.storageBackend,
    required this.offlineTokenSummary,
    required this.completedSteps,
    required this.handshakeLatencyMs,
    required this.bridgeEngineName,
    required this.sandboxSimulated,
    required this.challengeSignaturePreview,
  });

  final String keyAlias;
  final String algorithm;
  final String publicKeySpkiBase64;
  final bool backedByStrongBoxOrSecureEnclave;
  final String storageBackend;
  final String offlineTokenSummary;
  final List<String> completedSteps;
  final int handshakeLatencyMs;
  final String bridgeEngineName;
  final bool sandboxSimulated;
  final String challengeSignaturePreview;
}

/// Nghiệp vụ thuần Dart xác thực 4 cổng bảo mật trước khi cấp PIN Tier-1 Key-box.
final class ValidateKeyboxGateUseCase {
  const ValidateKeyboxGateUseCase();

  Result<void> validate(Tier1KeyboxGateInput input) {
    if (!input.isEligible) {
      return FailureResult<void>(
        ValidationFailure(
          message: input.missingConditionsVi.join(' '),
          code: 'KEYBOX_GATE_INCOMPLETE',
        ),
      );
    }
    return const Success<void>(null);
  }
}

abstract interface class KeyAccessRepository {
  Future<bool> authenticateBiometricForPin();

  Future<Result<Tier1KeyboxPinSession>> issueTier1KeyboxPin({
    required String bookingId,
    required String vehicleId,
    required int pinTtlMinutes,
    required bool biometricVerified,
    required bool checkInCompleted,
  });

  Future<void> clearActiveKeyboxPin();

  Future<Result<DevBleSpikeReport>> runDevBleHardwareSpike({
    required String bookingId,
    required String vehicleId,
    required String deviceId,
    required bool isDevEnvironment,
  });
}
