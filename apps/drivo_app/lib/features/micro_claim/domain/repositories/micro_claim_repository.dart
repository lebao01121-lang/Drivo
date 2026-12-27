import 'package:drivo_core/drivo_core.dart';

import '../entities/micro_claim_entities.dart';

/// Hợp đồng truy xuất bảng giá tham chiếu và thực thi Quick Micro-Claim 2 bước (`BR-07`).
abstract interface class MicroClaimRepository {
  Future<Result<MicroClaimPolicyConfig>> loadPolicyConfig();

  Future<Result<List<MicroClaimReferenceItem>>> loadReferenceTable();

  Future<Result<MicroClaimCaseEntity?>> loadCaseForBooking({
    required String bookingId,
  });

  Future<Result<MicroClaimCaseEntity>> createProposal({
    required String bookingId,
    required String bookingStatusApi,
    required MicroClaimReferenceItem selectedItem,
    required Set<MicroClaimExclusionFactor> exclusionFactorsChecked,
    required Money depositOrPreAuthAvailable,
    required String evidencePhotoSha256,
  });

  /// Bước 1: Khách thuê xác nhận chốt nhanh theo bảng giá tham chiếu (kèm `local_auth`).
  Future<Result<MicroClaimCaseEntity>> confirmStep1InstantSettlement({
    required MicroClaimCaseEntity claimCase,
    required String biometricProofToken,
  });

  /// Bước 2: Khách thuê từ chối bảng giá cố định -> giữ tối đa trần cấu hình trong 72h chờ hóa đơn garage.
  Future<Result<MicroClaimCaseEntity>> declineToStep2Hold72h({
    required MicroClaimCaseEntity claimCase,
    required String biometricProofToken,
  });

  /// Hoàn tất Bước 2 khi chủ xe nộp hóa đơn garage chính thức -> tự động khấu trừ trong trần & hoàn phần dư.
  Future<Result<MicroClaimCaseEntity>> settleStep2WithGarageInvoice({
    required MicroClaimCaseEntity claimCase,
    required GarageInvoiceEvidence invoice,
  });
}
