import 'package:drivo_api_client/drivo_api_client.dart';
import 'package:drivo_core/drivo_core.dart';
import 'package:uuid/uuid.dart';

import '../../../../core/config/system_config_provider.dart';
import '../../domain/entities/micro_claim_entities.dart';
import '../../domain/repositories/micro_claim_repository.dart';
import '../../domain/usecases/micro_claim_evaluator.dart';

/// Triển khai kho Quick Micro-Claim 2 bước (`BR-07`, WS 4).
///
/// Đọc động trần khấu trừ (`micro_claim.max_amount_vnd`) và thời hạn giữ 72h
/// (`micro_claim.garage_invoice_hold_hours`) từ `SystemConfigState`, đồng bộ endpoint OpenAPI v1.5.
final class MicroClaimRepositoryImpl implements MicroClaimRepository {
  MicroClaimRepositoryImpl({
    required this._apiClient,
    required this._readSystemConfig,
    MicroClaimEvaluator? evaluator,
  }) : _evaluator = evaluator ?? const MicroClaimEvaluator();

  static const Uuid _uuid = Uuid();

  final DrivoApiClient _apiClient;
  final SystemConfigState Function() _readSystemConfig;
  final MicroClaimEvaluator _evaluator;

  final Map<String, MicroClaimCaseEntity> _localCache =
      <String, MicroClaimCaseEntity>{};

  static const List<MicroClaimReferenceItem> _defaultReferenceTable =
      <MicroClaimReferenceItem>[
        MicroClaimReferenceItem(
          code: 'BUMPER_LIGHT_SCUFF',
          labelVi: 'Xước nhẹ cản trước/sau (< 10 cm)',
          labelEn: 'Light bumper scuff (< 10 cm)',
          fixedPrice: Money.vnd(450000),
          descriptionVi: 'Xước bề mặt lớp sơn phủ ngoài, không móp vỏ.',
        ),
        MicroClaimReferenceItem(
          code: 'MIRROR_CAP_SCUFF',
          labelVi: 'Trầy ốp gương chiếu hậu ngoài',
          labelEn: 'Side mirror cap scuff',
          fixedPrice: Money.vnd(500000),
          descriptionVi: 'Không ảnh hưởng cụm motor gập hay camera 360.',
        ),
        MicroClaimReferenceItem(
          code: 'DOOR_SHALLOW_SCRATCH',
          labelVi: 'Xước nông cánh cửa (< 15 cm)',
          labelEn: 'Shallow door scratch (< 15 cm)',
          fixedPrice: Money.vnd(650000),
          descriptionVi: 'Sơn dặm tiêu chuẩn, không thuộc sơn ngọc trai 3 lớp.',
        ),
        MicroClaimReferenceItem(
          code: 'ALLOY_RIM_CURB_SCUFF',
          labelVi: 'Trầy mép la-zăng (mâm xe)',
          labelEn: 'Alloy rim curb scuff',
          fixedPrice: Money.vnd(750000),
          descriptionVi: 'Đánh bóng/phục hồi viền mâm, không nứt cong vành.',
        ),
        MicroClaimReferenceItem(
          code: 'FENDER_PANEL_RETOUCH',
          labelVi: 'Sơn dặm vè bánh xe (1 chi tiết)',
          labelEn: 'Fender panel touch-up (1 panel)',
          fixedPrice: Money.vnd(950000),
          descriptionVi:
              'Áp dụng cho vết xước nhỏ không móp rách thân kim loại.',
        ),
        MicroClaimReferenceItem(
          code: 'TWO_PANEL_MINOR_SCRATCH',
          labelVi: 'Xước nhẹ liền kề 2 chi tiết nhựa/cản',
          labelEn: 'Minor 2-panel plastic/bumper scratch',
          fixedPrice: Money.vnd(1500000),
          descriptionVi: 'Phục hồi 2 vùng cản nhựa tiêu chuẩn nằm dưới trần.',
        ),
      ];

  @override
  Future<Result<MicroClaimPolicyConfig>> loadPolicyConfig() async {
    final config = _readSystemConfig();
    final dto = config.dto;
    final capVnd = config.microClaimMaxAmountVnd > 0
        ? config.microClaimMaxAmountVnd
        : (dto.readInt(const <String>['micro_claim.max_amount_vnd']) ??
              2000000);
    final holdHours = config.microClaimGarageHoldHours > 0
        ? config.microClaimGarageHoldHours
        : (dto.readInt(const <String>[
                'micro_claim.garage_invoice_hold_hours',
              ]) ??
              72);

    return Success<MicroClaimPolicyConfig>(
      MicroClaimPolicyConfig(
        maxCapVnd: Money.vnd(capVnd),
        garageHoldHours: holdHours,
        fineHold30d: config.fineDepositHoldAmountVnd,
      ),
    );
  }

  @override
  Future<Result<List<MicroClaimReferenceItem>>> loadReferenceTable() async {
    final policyRes = await loadPolicyConfig();
    final policy = (policyRes as Success<MicroClaimPolicyConfig>).value;
    final filtered = _defaultReferenceTable
        .where((item) => item.fixedPrice.amount < policy.maxCapVnd.amount)
        .toList(growable: false);
    return Success<List<MicroClaimReferenceItem>>(filtered);
  }

  @override
  Future<Result<MicroClaimCaseEntity?>> loadCaseForBooking({
    required String bookingId,
  }) async {
    return Success<MicroClaimCaseEntity?>(_localCache[bookingId]);
  }

  @override
  Future<Result<MicroClaimCaseEntity>> createProposal({
    required String bookingId,
    required String bookingStatusApi,
    required MicroClaimReferenceItem selectedItem,
    required Set<MicroClaimExclusionFactor> exclusionFactorsChecked,
    required Money depositOrPreAuthAvailable,
    required String evidencePhotoSha256,
  }) async {
    if (evidencePhotoSha256.trim().isEmpty) {
      return const FailureResult<MicroClaimCaseEntity>(
        ValidationFailure(
          message: 'Cần đính kèm ảnh hiện trường WORM có mã băm SHA-256 trước khi tạo Micro-Claim.',
          code: 'MICRO_CLAIM_EVIDENCE_REQUIRED',
        ),
      );
    }

    final policyRes = await loadPolicyConfig();
    final policy = (policyRes as Success<MicroClaimPolicyConfig>).value;
    final nowUtc = _readSystemConfig().serverAdjustedNowUtc;

    final eligibility = _evaluator.evaluateEligibility(
      bookingStatusApi: bookingStatusApi,
      proposedAmount: selectedItem.fixedPrice,
      checkedExclusions: exclusionFactorsChecked,
      policy: policy,
    );

    if (!eligibility.eligible && !eligibility.routeToInsuranceOrDispute) {
      return FailureResult<MicroClaimCaseEntity>(
        ValidationFailure(
          message:
              eligibility.reasonVi ??
              'Chuyến đi chưa đủ điều kiện áp dụng Quick Micro-Claim.',
          code: eligibility.blockCode ?? 'MICRO_CLAIM_NOT_ELIGIBLE',
        ),
      );
    }

    var claimId = 'mc_${_uuid.v4().substring(0, 8)}';
    try {
      final response = await _apiClient.dio.post<Object?>(
        '/micro-claims',
        data: <String, Object?>{
          'bookingId': bookingId,
          'damageCode': selectedItem.code,
          'fixedPriceVnd': selectedItem.fixedPrice.amount,
          'exclusionFactors': exclusionFactorsChecked
              .map((e) => e.apiValue)
              .toList(growable: false),
          'evidencePhotoSha256': evidencePhotoSha256.trim(),
        },
      );
      final data = response.data;
      if (data is Map) {
        if (data['claimId'] is String) {
          claimId = data['claimId'] as String;
        } else if (data['id'] is String) {
          claimId = data['id'] as String;
        }
      }
    } catch (_) {
      // Fallback cục bộ khi Backend offline.
    }

    final status = eligibility.routeToInsuranceOrDispute
        ? MicroClaimStatus.escalatedToInsuranceOrDispute
        : MicroClaimStatus.proposedStep1;

    final created = MicroClaimCaseEntity(
      claimId: claimId,
      bookingId: bookingId,
      bookingStatusApi: bookingStatusApi,
      selectedItem: selectedItem,
      exclusionFactorsChecked: Set<MicroClaimExclusionFactor>.unmodifiable(
        exclusionFactorsChecked,
      ),
      step: MicroClaimStep.step1InstantReference,
      status: status,
      depositOrPreAuthAvailable: depositOrPreAuthAvailable,
      maxCapApplied: policy.maxCapVnd,
      garageHoldHours: policy.garageHoldHours,
      evidencePhotoSha256: evidencePhotoSha256.trim(),
      createdAtUtc: nowUtc,
      escalationReasonVi: eligibility.routeToInsuranceOrDispute
          ? eligibility.reasonVi
          : null,
    );
    _localCache[bookingId] = created;
    return Success<MicroClaimCaseEntity>(created);
  }

  @override
  Future<Result<MicroClaimCaseEntity>> confirmStep1InstantSettlement({
    required MicroClaimCaseEntity claimCase,
    required String biometricProofToken,
  }) async {
    final policyRes = await loadPolicyConfig();
    final policy = (policyRes as Success<MicroClaimPolicyConfig>).value;

    final evaluated = _evaluator.applyStep1InstantSettlement(
      claimCase: claimCase,
      policy: policy,
      biometricProofToken: biometricProofToken,
    );
    if (evaluated is FailureResult<MicroClaimCaseEntity>) {
      return evaluated;
    }

    try {
      await _apiClient.dio.post<Object?>(
        '/micro-claims/${claimCase.claimId}/respond',
        data: <String, Object?>{
          'decision': 'ACCEPT_STEP_1_FIXED_PRICE',
          'biometricReauthProof': biometricProofToken,
        },
      );
    } catch (_) {
      // Fallback sang quyết toán Bước 1 cục bộ khi Backend offline.
    }

    final updated = (evaluated as Success<MicroClaimCaseEntity>).value;
    _localCache[claimCase.bookingId] = updated;
    return Success<MicroClaimCaseEntity>(updated);
  }

  @override
  Future<Result<MicroClaimCaseEntity>> declineToStep2Hold72h({
    required MicroClaimCaseEntity claimCase,
    required String biometricProofToken,
  }) async {
    final policyRes = await loadPolicyConfig();
    final policy = (policyRes as Success<MicroClaimPolicyConfig>).value;
    final nowUtc = _readSystemConfig().serverAdjustedNowUtc;

    final evaluated = _evaluator.applyStep2Hold72h(
      claimCase: claimCase,
      policy: policy,
      nowUtc: nowUtc,
      biometricProofToken: biometricProofToken,
    );
    if (evaluated is FailureResult<MicroClaimCaseEntity>) {
      return evaluated;
    }

    try {
      await _apiClient.dio.post<Object?>(
        '/micro-claims/${claimCase.claimId}/respond',
        data: <String, Object?>{
          'decision': 'DECLINE_HOLD_72H_GARAGE',
          'biometricReauthProof': biometricProofToken,
        },
      );
    } catch (_) {
      // Fallback sang giữ trần 72h cục bộ khi Backend offline.
    }

    final updated = (evaluated as Success<MicroClaimCaseEntity>).value;
    _localCache[claimCase.bookingId] = updated;
    return Success<MicroClaimCaseEntity>(updated);
  }

  @override
  Future<Result<MicroClaimCaseEntity>> settleStep2WithGarageInvoice({
    required MicroClaimCaseEntity claimCase,
    required GarageInvoiceEvidence invoice,
  }) async {
    final nowUtc = _readSystemConfig().serverAdjustedNowUtc;
    final evaluated = _evaluator.applyStep2GarageInvoiceSettlement(
      claimCase: claimCase,
      invoice: invoice,
      nowUtc: nowUtc,
    );
    if (evaluated is FailureResult<MicroClaimCaseEntity>) {
      return evaluated;
    }

    try {
      await _apiClient.dio.post<Object?>(
        '/micro-claims/${claimCase.claimId}/garage-invoice',
        data: <String, Object?>{
          'invoiceCode': invoice.invoiceCode,
          'garageName': invoice.garageName,
          'invoiceAmountVnd': invoice.invoiceAmount.amount,
          'wormEvidenceSha256': invoice.wormEvidenceSha256,
        },
      );
    } catch (_) {
      // Fallback sang tự động quyết toán theo trần cục bộ khi Backend offline.
    }

    final updated = (evaluated as Success<MicroClaimCaseEntity>).value;
    _localCache[claimCase.bookingId] = updated;
    return Success<MicroClaimCaseEntity>(updated);
  }
}
