import 'package:drivo_core/drivo_core.dart';

import 'b2b_driver_entities.dart';

/// Hợp đồng kho dữ liệu cho luồng Tài xế Doanh nghiệp được ủy quyền (`/b2b/driver`).
abstract interface class B2bDriverRepository {
  Future<Result<B2bDriverHubSnapshot>> fetchDriverHub();

  Future<Result<CorporateDriverInvitation>> respondToInvitation({
    required String invitationId,
    required bool accept,
    required String idempotencyKey,
  });

  Future<Result<PersonalDriverKycState>> completePersonalBr01Kyc({
    required String nfcSessionToken,
    required String gplxNumberMasked,
    required String gplxClass,
    required DateTime gplxExpiryUtc,
    required String idempotencyKey,
  });

  Future<Result<B2bAssignedTrip>> completeHandoverCheckpoint({
    required String bookingId,
    required bool isCheckOut,
    required int capturedPoints,
    required String idempotencyKey,
  });

  Future<Result<B2bAssignedTrip>> activateTier2DigitalKeyHandoff({
    required String bookingId,
    required String idempotencyKey,
  });
}
