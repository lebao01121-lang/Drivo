import 'package:drivo_core/drivo_core.dart';

import '../entities/dispute_entities.dart';

/// Hợp đồng truy xuất, nộp tranh chấp 24h và kháng nghị 1 lần (`BR-06`, `BR-07`).
abstract interface class DisputeRepository {
  Future<Result<DisputePolicyConfig>> loadPolicyConfig();

  Future<Result<DisputeCaseEntity?>> loadDisputeForBooking({
    required String bookingId,
  });

  Future<Result<DisputeCaseEntity>> fileDispute({
    required String bookingId,
    required String bookingStatusApi,
    required String filedByRole,
    required DisputeCategory category,
    required String description,
    required Money frozenDeposit,
    required DateTime checkoutCompletedAtUtc,
    required List<DisputeEvidenceItem> evidenceItems,
    int estimatedRepairDays = 0,
    Money dailyBaseRate = Money.zero,
  });

  Future<Result<DisputeCaseEntity>> submitOneTimeAppeal({
    required DisputeCaseEntity dispute,
    required String appealReason,
    required List<DisputeEvidenceItem> additionalEvidence,
  });
}
