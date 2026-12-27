import 'package:drivo_api_client/drivo_api_client.dart';
import 'package:drivo_core/drivo_core.dart';
import 'package:uuid/uuid.dart';

import '../../../../core/config/system_config_provider.dart';
import '../../domain/entities/review_entities.dart';
import '../../domain/repositories/review_repository.dart';
import '../../domain/usecases/double_blind_review_evaluator.dart';

/// Triển khai kho đánh giá 2 chiều ẩn đồng thời (`BR-10`), kết nối `DrivoApiClient`
/// kèm bộ nhớ sandbox dự phòng và tuân thủ bất biến KHÔNG bao giờ tự chấm 5 sao.
final class ReviewRepositoryImpl implements ReviewRepository {
  ReviewRepositoryImpl({
    required this._apiClient,
    required this._readSystemConfig,
    DoubleBlindReviewEvaluator? evaluator,
  }) : _evaluator = evaluator ?? const DoubleBlindReviewEvaluator();

  static const Uuid _uuid = Uuid();

  final DrivoApiClient _apiClient;
  final SystemConfigState Function() _readSystemConfig;
  final DoubleBlindReviewEvaluator _evaluator;

  final Map<String, DoubleBlindReviewSession> _sandboxSessions =
      <String, DoubleBlindReviewSession>{};

  @override
  Future<Result<DoubleBlindReviewSession>> loadReviewSession({
    required String bookingId,
    required ReviewActorRole viewerRole,
  }) async {
    final config = _readSystemConfig();
    final windowDays = config.reviewWindowDays;
    final apiRes = await _apiClient.getBookingReviews(bookingId);

    if (apiRes is Success<BookingReviewsResponseDto>) {
      return Success<DoubleBlindReviewSession>(
        _mapFromDto(
          dto: apiRes.value,
          viewerRole: viewerRole,
          windowDays: windowDays,
        ),
      );
    }

    final key = _sessionKey(bookingId, viewerRole);
    final existing = _sandboxSessions[key];
    if (existing != null) {
      return Success<DoubleBlindReviewSession>(existing);
    }

    final completedAt = config.serverAdjustedNowUtc.subtract(
      const Duration(hours: 6),
    );
    final seeded = DoubleBlindReviewSession(
      bookingId: bookingId,
      completedAtUtc: completedAt,
      windowDays: windowDays,
      viewerRole: viewerRole,
    );
    _sandboxSessions[key] = seeded;
    return Success<DoubleBlindReviewSession>(seeded);
  }

  @override
  Future<Result<DoubleBlindReviewSession>> submitReview({
    required String bookingId,
    required ReviewActorRole reviewerRole,
    required int rating,
    required String comment,
    required List<String> tags,
  }) async {
    final config = _readSystemConfig();
    final nowUtc = config.serverAdjustedNowUtc;
    final currentRes = await loadReviewSession(
      bookingId: bookingId,
      viewerRole: reviewerRole,
    );
    if (currentRes is FailureResult<DoubleBlindReviewSession>) {
      return currentRes;
    }
    final current = (currentRes as Success<DoubleBlindReviewSession>).value;

    final validation = _evaluator.validateSubmission(
      session: current,
      nowUtc: nowUtc,
      rating: rating,
      comment: comment,
    );
    if (validation is FailureResult<void>) {
      return FailureResult<DoubleBlindReviewSession>(validation.error);
    }

    final apiRole = reviewerRole == ReviewActorRole.renter ? 'RENTER' : 'OWNER';
    final apiRes = await _apiClient.submitBookingReview(
      bookingId: bookingId,
      reviewerRole: apiRole,
      rating: rating,
      comment: comment.trim(),
    );

    if (apiRes is Success<BookingReviewsResponseDto>) {
      return Success<DoubleBlindReviewSession>(
        _mapFromDto(
          dto: apiRes.value,
          viewerRole: reviewerRole,
          windowDays: config.reviewWindowDays,
        ),
      );
    }

    final submittedReview = TripReviewEntity(
      reviewId: 'rev_${_uuid.v4().substring(0, 8)}',
      bookingId: bookingId,
      reviewerRole: reviewerRole,
      rating: rating,
      comment: comment.trim(),
      tags: List<String>.unmodifiable(tags),
      submittedAtUtc: nowUtc,
    );

    final updated = DoubleBlindReviewSession(
      bookingId: bookingId,
      completedAtUtc: current.completedAtUtc,
      windowDays: current.windowDays,
      viewerRole: reviewerRole,
      myReview: submittedReview,
      peerReview: current.peerReview,
    );
    _sandboxSessions[_sessionKey(bookingId, reviewerRole)] = updated;
    return Success<DoubleBlindReviewSession>(updated);
  }

  DoubleBlindReviewSession _mapFromDto({
    required BookingReviewsResponseDto dto,
    required ReviewActorRole viewerRole,
    required int windowDays,
  }) {
    final viewerApiRole = viewerRole == ReviewActorRole.renter
        ? 'RENTER'
        : 'OWNER';
    final peerRole = viewerRole == ReviewActorRole.renter
        ? ReviewActorRole.owner
        : ReviewActorRole.renter;

    TripReviewEntity? myReview;
    TripReviewEntity? peerReview;
    for (final entry in dto.reviews) {
      if (!entry.submitted) {
        continue;
      }
      final isMine = entry.reviewerRole.toUpperCase() == viewerApiRole;
      final mapped = TripReviewEntity(
        reviewId: '${dto.bookingId}_${entry.reviewerRole.toLowerCase()}',
        bookingId: dto.bookingId,
        reviewerRole: isMine ? viewerRole : peerRole,
        rating: entry.rating ?? 0,
        comment: entry.comment ?? '',
        tags: const <String>[],
        submittedAtUtc: dto.revealDeadlineAt.subtract(
          Duration(days: windowDays),
        ),
      );
      if (isMine) {
        myReview = mapped;
      } else if (dto.revealed || entry.rating != null) {
        peerReview = mapped;
      }
    }

    return DoubleBlindReviewSession(
      bookingId: dto.bookingId,
      completedAtUtc: dto.revealDeadlineAt.subtract(Duration(days: windowDays)),
      windowDays: windowDays,
      viewerRole: viewerRole,
      myReview: myReview,
      peerReview: peerReview,
    );
  }

  String _sessionKey(String bookingId, ReviewActorRole role) =>
      '$bookingId::${role.name}';
}
