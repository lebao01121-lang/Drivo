import 'package:drivo_api_client/drivo_api_client.dart';
import 'package:drivo_core/drivo_core.dart';
import 'package:uuid/uuid.dart';

import '../../../../core/config/system_config_provider.dart';
import '../../domain/entities/offer_entities.dart';
import '../../domain/repositories/offer_repository.dart';
import '../../domain/usecases/offer_guardrails_evaluator.dart';

/// Triển khai kho Đề xuất giá dài ngày có rào chắn (WS 4 — Make an Offer).
///
/// Đọc toàn bộ rào chắn (`offer.min_rental_days`, TTL, tỷ lệ phí & bảo hiểm)
/// động từ `SystemConfigState` và đồng bộ với endpoint OpenAPI v1.5 (`/offers`, `/offers/{offerId}/respond`).
final class OfferRepositoryImpl implements OfferRepository {
  OfferRepositoryImpl({
    required this._apiClient,
    required this._readSystemConfig,
    OfferGuardrailsEvaluator? evaluator,
  }) : _evaluator = evaluator ?? const OfferGuardrailsEvaluator();

  static const Uuid _uuid = Uuid();

  final DrivoApiClient _apiClient;
  final SystemConfigState Function() _readSystemConfig;
  final OfferGuardrailsEvaluator _evaluator;

  final Map<String, MakeOfferEntity> _localCache = <String, MakeOfferEntity>{};

  @override
  Future<Result<OfferPolicyConfig>> loadPolicyConfig() async {
    final config = _readSystemConfig();
    final dto = config.dto;
    final minDays = config.makeAnOfferMinDays > 0
        ? config.makeAnOfferMinDays
        : (dto.readInt(const <String>['offer.min_rental_days']) ?? 4);
    final ttlMinutes = dto.readInt(const <String>['offer.ttl_minutes']) ?? 60;
    final maxCounterRounds =
        dto.readInt(const <String>['offer.max_counter_rounds']) ?? 2;

    return Success<OfferPolicyConfig>(
      OfferPolicyConfig(
        minRentalDays: minDays,
        weekdaysOnly: true,
        blockHolidaysAndPeakDates: true,
        offerTtlMinutes: ttlMinutes,
        maxCounterRounds: maxCounterRounds,
        renterServiceFeeRate: config.renterServiceFeeRate,
        dailyInsuranceRateVnd: Money.vnd(config.dailyInsuranceRateVnd),
      ),
    );
  }

  @override
  Future<Result<MakeOfferEntity?>> loadOfferForBooking({
    required String bookingId,
  }) async {
    return Success<MakeOfferEntity?>(_localCache[bookingId]);
  }

  @override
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
  }) async {
    final policyRes = await loadPolicyConfig();
    final policy = (policyRes as Success<OfferPolicyConfig>).value;
    final nowUtc = _readSystemConfig().serverAdjustedNowUtc;

    final eligibility = _evaluator.evaluateEligibility(
      startAtUtc: startAtUtc,
      endAtUtc: endAtUtc,
      isHolidayOrPeak: isHolidayOrPeak,
      policy: policy,
    );
    final validation = _evaluator.validateProposal(
      eligibility: eligibility,
      listedDailyRate: listedDailyRate,
      proposedDailyRate: proposedDailyRate,
    );
    if (validation is FailureResult<void>) {
      return FailureResult<MakeOfferEntity>(validation.error);
    }

    var offerId = 'ofr_${_uuid.v4().substring(0, 8)}';
    var status = OfferStatus.offerSent;
    var autoAccepted = false;
    String? quoteId;

    try {
      final response = await _apiClient.dio.post<Object?>(
        '/offers',
        data: <String, Object?>{
          'bookingId': bookingId,
          'vehicleId': vehicleId,
          'startAt': startAtUtc.toUtc().toIso8601String(),
          'endAt': endAtUtc.toUtc().toIso8601String(),
          'isHolidayOrPeak': isHolidayOrPeak,
          'listedDailyRateVnd': listedDailyRate.amount,
          'proposedDailyRateVnd': proposedDailyRate.amount,
          if (noteVi != null && noteVi.trim().isNotEmpty) 'note': noteVi.trim(),
        },
      );
      final data = response.data;
      if (data is Map) {
        if (data['offerId'] is String) {
          offerId = data['offerId'] as String;
        } else if (data['id'] is String) {
          offerId = data['id'] as String;
        }
        if (data['status'] is String) {
          status = OfferStatus.fromApi(data['status'] as String);
        }
        if (data['autoAccepted'] is bool) {
          autoAccepted = data['autoAccepted'] as bool;
        }
        if (data['priceQuoteId'] is String) {
          quoteId = data['priceQuoteId'] as String;
        }
      }
    } catch (_) {
      // Fallback sang state machine sandbox khi Backend offline.
    }

    final regeneratedQuote = status == OfferStatus.accepted
        ? _evaluator.buildRegeneratedAllInQuote(
            priceQuoteId: quoteId ?? 'pq_ofr_${_uuid.v4().substring(0, 8)}',
            rentalDays: eligibility.rentalDays,
            agreedDailyRate: proposedDailyRate,
            policy: policy,
          )
        : null;

    final created = MakeOfferEntity(
      offerId: offerId,
      bookingId: bookingId,
      vehicleId: vehicleId,
      vehicleName: vehicleName,
      startAtUtc: startAtUtc,
      endAtUtc: endAtUtc,
      rentalDays: eligibility.rentalDays,
      isWeekdayOnly: eligibility.isWeekdayOnly,
      isHolidayOrPeak: eligibility.isHolidayOrPeak,
      listedDailyRate: listedDailyRate,
      proposedDailyRate: proposedDailyRate,
      status: status,
      counterRound: 0,
      createdAtUtc: nowUtc,
      expiresAtUtc: nowUtc.add(Duration(minutes: policy.offerTtlMinutes)),
      regeneratedQuote: regeneratedQuote,
      noteVi: noteVi?.trim().isEmpty == true ? null : noteVi?.trim(),
      autoAcceptedByHiddenFloor: autoAccepted,
    );
    _localCache[bookingId] = created;
    return Success<MakeOfferEntity>(created);
  }

  @override
  Future<Result<MakeOfferEntity>> acceptOffer({
    required MakeOfferEntity offer,
    required String actorRole,
    required String biometricProofToken,
  }) async {
    if (biometricProofToken.trim().isEmpty) {
      return const FailureResult<MakeOfferEntity>(
        UnauthorizedFailure(
          message: 'Bắt buộc xác thực sinh trắc học (local_auth) để chốt đề xuất giá.',
          code: 'OFFER_BIOMETRIC_REQUIRED',
        ),
      );
    }

    final policyRes = await loadPolicyConfig();
    final policy = (policyRes as Success<OfferPolicyConfig>).value;
    final nowUtc = _readSystemConfig().serverAdjustedNowUtc;

    final transition = _evaluator.validateTransition(
      offer: offer,
      nextStatus: OfferStatus.accepted,
      nowUtc: nowUtc,
      policy: policy,
    );
    if (transition is FailureResult<void>) {
      return FailureResult<MakeOfferEntity>(transition.error);
    }

    var regeneratedQuoteId = 'pq_ofr_${_uuid.v4().substring(0, 8)}';
    try {
      final response = await _apiClient.dio.post<Object?>(
        '/offers/${offer.offerId}/respond',
        data: <String, Object?>{
          'action': 'ACCEPT',
          'actorRole': actorRole.toUpperCase(),
          'biometricReauthProof': biometricProofToken,
        },
      );
      final data = response.data;
      if (data is Map && data['priceQuoteId'] is String) {
        regeneratedQuoteId = data['priceQuoteId'] as String;
      }
    } catch (_) {
      // Fallback sinh báo giá All-in cục bộ đồng bộ công thức SystemConfig khi offline.
    }

    final regenerated = _evaluator.buildRegeneratedAllInQuote(
      priceQuoteId: regeneratedQuoteId,
      rentalDays: offer.rentalDays,
      agreedDailyRate: offer.activeNegotiatedDailyRate,
      policy: policy,
    );

    final updated = offer.copyWith(
      status: OfferStatus.accepted,
      regeneratedQuote: regenerated,
      biometricProofToken: biometricProofToken,
    );
    _localCache[offer.bookingId] = updated;
    return Success<MakeOfferEntity>(updated);
  }

  @override
  Future<Result<MakeOfferEntity>> counterOffer({
    required MakeOfferEntity offer,
    required Money counterDailyRate,
    required String actorRole,
    String? noteVi,
  }) async {
    final policyRes = await loadPolicyConfig();
    final policy = (policyRes as Success<OfferPolicyConfig>).value;
    final nowUtc = _readSystemConfig().serverAdjustedNowUtc;

    final transition = _evaluator.validateTransition(
      offer: offer,
      nextStatus: OfferStatus.countered,
      nowUtc: nowUtc,
      policy: policy,
    );
    if (transition is FailureResult<void>) {
      return FailureResult<MakeOfferEntity>(transition.error);
    }
    if (counterDailyRate.amount <= offer.proposedDailyRate.amount ||
        counterDailyRate.amount > offer.listedDailyRate.amount) {
      return const FailureResult<MakeOfferEntity>(
        ValidationFailure(
          message:
              'Mức đề xuất lại cần nằm giữa giá khách đề xuất và giá niêm yết.',
          code: 'OFFER_INVALID_COUNTER_RATE',
        ),
      );
    }

    try {
      await _apiClient.dio.post<Object?>(
        '/offers/${offer.offerId}/respond',
        data: <String, Object?>{
          'action': 'COUNTER',
          'actorRole': actorRole.toUpperCase(),
          'counterDailyRateVnd': counterDailyRate.amount,
          if (noteVi != null && noteVi.trim().isNotEmpty) 'note': noteVi.trim(),
        },
      );
    } catch (_) {
      // Fallback sang trạng thái COUNTERED cục bộ khi offline.
    }

    final updated = offer.copyWith(
      status: OfferStatus.countered,
      counterDailyRate: counterDailyRate,
      counterRound: offer.counterRound + 1,
      noteVi: noteVi?.trim().isEmpty == true ? offer.noteVi : noteVi?.trim(),
    );
    _localCache[offer.bookingId] = updated;
    return Success<MakeOfferEntity>(updated);
  }

  @override
  Future<Result<MakeOfferEntity>> rejectOffer({
    required MakeOfferEntity offer,
    required String actorRole,
    String? reasonVi,
  }) async {
    final policyRes = await loadPolicyConfig();
    final policy = (policyRes as Success<OfferPolicyConfig>).value;
    final nowUtc = _readSystemConfig().serverAdjustedNowUtc;

    final transition = _evaluator.validateTransition(
      offer: offer,
      nextStatus: OfferStatus.rejected,
      nowUtc: nowUtc,
      policy: policy,
    );
    if (transition is FailureResult<void>) {
      return FailureResult<MakeOfferEntity>(transition.error);
    }

    try {
      await _apiClient.dio.post<Object?>(
        '/offers/${offer.offerId}/respond',
        data: <String, Object?>{
          'action': 'REJECT',
          'actorRole': actorRole.toUpperCase(),
          if (reasonVi != null && reasonVi.trim().isNotEmpty)
            'reason': reasonVi.trim(),
        },
      );
    } catch (_) {
      // Fallback sang trạng thái REJECTED cục bộ khi offline.
    }

    final updated = offer.copyWith(
      status: OfferStatus.rejected,
      noteVi: reasonVi?.trim().isEmpty == true
          ? offer.noteVi
          : reasonVi?.trim(),
    );
    _localCache[offer.bookingId] = updated;
    return Success<MakeOfferEntity>(updated);
  }
}
