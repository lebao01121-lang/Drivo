import 'package:drivo_core/drivo_core.dart';

import '../entities/offer_entities.dart';

/// Hợp đồng truy xuất & điều phối đề xuất giá dài ngày có rào chắn (WS 4 — Make an Offer).
abstract interface class OfferRepository {
  Future<Result<OfferPolicyConfig>> loadPolicyConfig();

  Future<Result<MakeOfferEntity?>> loadOfferForBooking({
    required String bookingId,
  });

  Future<Result<MakeOfferEntity>> submitOffer({
    required String bookingId,
    required String vehicleId,
    required String vehicleName,
    required DateTime startAtUtc,
    required DateTime endAtUtc,
    required bool isHolidayOrPeak,
    required Money listedDailyRate,
    required Money proposedDailyRate,
    String? noteVi,
  });

  Future<Result<MakeOfferEntity>> acceptOffer({
    required MakeOfferEntity offer,
    required String actorRole,
    required String biometricProofToken,
  });

  Future<Result<MakeOfferEntity>> counterOffer({
    required MakeOfferEntity offer,
    required Money counterDailyRate,
    required String actorRole,
    String? noteVi,
  });

  Future<Result<MakeOfferEntity>> rejectOffer({
    required MakeOfferEntity offer,
    required String actorRole,
    String? reasonVi,
  });
}
