import 'package:drivo_core/drivo_core.dart';
import 'package:meta/meta.dart';

/// 4 mục đích xử lý dữ liệu cá nhân độc lập theo Luật BVDLCN 91/2025 + NĐ 356/2025.
/// Tuyệt đối KHÔNG gộp vào 1 nút "Đồng ý tất cả".
enum ConsentPurpose {
  basicContract('BASIC', true),
  biometricAndId('BIOMETRIC', true),
  vehicleTelematics('LOCATION', false),
  marketingPromotions('MARKETING', false);

  const ConsentPurpose(this.apiCode, this.requiredForCoreRental);

  final String apiCode;
  final bool requiredForCoreRental;
}

@immutable
final class ConsentAuditEntry {
  const ConsentAuditEntry({
    required this.auditId,
    required this.purpose,
    required this.granted,
    required this.policyVersion,
    required this.changedAtUtc,
    this.previousGranted,
  });

  final String auditId;
  final ConsentPurpose purpose;
  final bool? previousGranted;
  final bool granted;
  final String policyVersion;
  final DateTime changedAtUtc;
}

/// Tập 4 lựa chọn đồng ý độc lập (Marketing bắt buộc mặc định `false`).
@immutable
final class ConsentSelection {
  const ConsentSelection({
    required this.basicContract,
    required this.biometricAndId,
    required this.vehicleTelematics,
    required this.marketingPromotions,
    this.policyVersion = '2026-01',
  });

  factory ConsentSelection.defaultUnaccepted() => const ConsentSelection(
    basicContract: false,
    biometricAndId: false,
    vehicleTelematics: false,
    marketingPromotions: false,
  );

  final bool basicContract;
  final bool biometricAndId;
  final bool vehicleTelematics;
  final bool marketingPromotions;
  final String policyVersion;

  bool get canProceedCoreRental => basicContract && biometricAndId;

  ConsentSelection togglePurpose(ConsentPurpose purpose, bool value) {
    return switch (purpose) {
      ConsentPurpose.basicContract => copyWith(basicContract: value),
      ConsentPurpose.biometricAndId => copyWith(biometricAndId: value),
      ConsentPurpose.vehicleTelematics => copyWith(vehicleTelematics: value),
      ConsentPurpose.marketingPromotions => copyWith(
        marketingPromotions: value,
      ),
    };
  }

  ConsentSelection copyWith({
    bool? basicContract,
    bool? biometricAndId,
    bool? vehicleTelematics,
    bool? marketingPromotions,
    String? policyVersion,
  }) {
    return ConsentSelection(
      basicContract: basicContract ?? this.basicContract,
      biometricAndId: biometricAndId ?? this.biometricAndId,
      vehicleTelematics: vehicleTelematics ?? this.vehicleTelematics,
      marketingPromotions: marketingPromotions ?? this.marketingPromotions,
      policyVersion: policyVersion ?? this.policyVersion,
    );
  }
}

abstract interface class ConsentRepository {
  Future<Result<List<ConsentAuditEntry>>> saveConsentSelection(
    ConsentSelection selection,
  );

  Future<Result<List<ConsentAuditEntry>>> fetchConsentAudit();
}

final class SaveConsentUseCase {
  const SaveConsentUseCase(this._repository);

  final ConsentRepository _repository;

  Future<Result<List<ConsentAuditEntry>>> execute(ConsentSelection selection) {
    if (!selection.canProceedCoreRental) {
      return Future<Result<List<ConsentAuditEntry>>>.value(
        const FailureResult<List<ConsentAuditEntry>>(
          ValidationFailure(
            message: 'Cần đồng ý riêng mục (1) Dữ liệu hợp đồng cơ bản và (2) Định danh/sinh trắc học để thuê hoặc cho thuê xe.',
            code: 'REQUIRED_CONSENTS_MISSING',
          ),
        ),
      );
    }
    return _repository.saveConsentSelection(selection);
  }
}
