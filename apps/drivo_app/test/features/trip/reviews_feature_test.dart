import 'package:drivo_app/features/reviews/application/review_controller.dart';
import 'package:drivo_app/features/reviews/domain/entities/review_entities.dart';
import 'package:drivo_app/features/reviews/domain/repositories/review_repository.dart';
import 'package:drivo_app/features/reviews/domain/usecases/double_blind_review_evaluator.dart';
import 'package:drivo_app/features/reviews/presentation/trip_review_screen.dart';
import 'package:drivo_app/shared/domain/session_state.dart';
import 'package:drivo_core/drivo_core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

final class _FakeReviewRepository implements ReviewRepository {
  _FakeReviewRepository({this.seededPeer});

  final TripReviewEntity? seededPeer;
  TripReviewEntity? _mine;
  final DateTime _completed = DateTime.now().toUtc().subtract(
    const Duration(hours: 6),
  );

  @override
  Future<Result<DoubleBlindReviewSession>> loadReviewSession({
    required String bookingId,
    required ReviewActorRole viewerRole,
  }) async {
    return Success<DoubleBlindReviewSession>(
      DoubleBlindReviewSession(
        bookingId: bookingId,
        completedAtUtc: _completed,
        windowDays: 7,
        viewerRole: viewerRole,
        myReview: _mine,
        peerReview: seededPeer,
      ),
    );
  }

  @override
  Future<Result<DoubleBlindReviewSession>> submitReview({
    required String bookingId,
    required ReviewActorRole reviewerRole,
    required int rating,
    required String comment,
    required List<String> tags,
  }) async {
    _mine = TripReviewEntity(
      reviewId: 'rev_mine',
      bookingId: bookingId,
      reviewerRole: reviewerRole,
      rating: rating,
      comment: comment,
      tags: tags,
      submittedAtUtc: _completed.add(const Duration(hours: 2)),
    );
    return loadReviewSession(bookingId: bookingId, viewerRole: reviewerRole);
  }
}

void main() {
  const evaluator = DoubleBlindReviewEvaluator();
  final completedAt = DateTime.utc(2026, 12, 1, 10);

  group('DoubleBlindReviewEvaluator (BR-10)', () {
    test('hides peer review until both submit or 7-day window expires', () {
      final peerReview = TripReviewEntity(
        reviewId: 'r_peer',
        bookingId: 'bk_1',
        reviewerRole: ReviewActorRole.owner,
        rating: 4,
        comment: 'Khách trả xe đúng giờ',
        tags: const <String>['Trả xe đúng giờ'],
        submittedAtUtc: completedAt.add(const Duration(days: 1)),
      );

      // Before I submit: peer is hidden!
      final beforeMine = evaluator.evaluate(
        session: DoubleBlindReviewSession(
          bookingId: 'bk_1',
          completedAtUtc: completedAt,
          windowDays: 7,
          viewerRole: ReviewActorRole.renter,
          peerReview: peerReview,
        ),
        nowUtc: completedAt.add(const Duration(days: 2)),
      );
      expect(beforeMine.visibilityState, ReviewVisibilityState.pendingBoth);
      expect(beforeMine.isPeerReviewVisible, isFalse);
      expect(beforeMine.visiblePeerReview, isNull);
      expect(beforeMine.canSubmitMyReview, isTrue);
      expect(beforeMine.autoFiveStarApplied, isFalse);

      // After I submit while peer hasn't: awaiting peer!
      final myReview = TripReviewEntity(
        reviewId: 'r_mine',
        bookingId: 'bk_1',
        reviewerRole: ReviewActorRole.renter,
        rating: 5,
        comment: 'Xe mới, sạch sẽ',
        tags: const <String>[],
        submittedAtUtc: completedAt.add(const Duration(days: 2)),
      );
      final awaitingPeer = evaluator.evaluate(
        session: DoubleBlindReviewSession(
          bookingId: 'bk_1',
          completedAtUtc: completedAt,
          windowDays: 7,
          viewerRole: ReviewActorRole.renter,
          myReview: myReview,
        ),
        nowUtc: completedAt.add(const Duration(days: 3)),
      );
      expect(
        awaitingPeer.visibilityState,
        ReviewVisibilityState.awaitingPeerSubmission,
      );
      expect(awaitingPeer.isPeerReviewVisible, isFalse);

      // Both submitted -> published simultaneously!
      final both = evaluator.evaluate(
        session: DoubleBlindReviewSession(
          bookingId: 'bk_1',
          completedAtUtc: completedAt,
          windowDays: 7,
          viewerRole: ReviewActorRole.renter,
          myReview: myReview,
          peerReview: peerReview,
        ),
        nowUtc: completedAt.add(const Duration(days: 3)),
      );
      expect(
        both.visibilityState,
        ReviewVisibilityState.publishedBothSubmitted,
      );
      expect(both.isPeerReviewVisible, isTrue);
      expect(both.visiblePeerReview?.rating, equals(4));

      // Window expired with only peer -> published, NO auto 5-star!
      final expiredWithPeer = evaluator.evaluate(
        session: DoubleBlindReviewSession(
          bookingId: 'bk_1',
          completedAtUtc: completedAt,
          windowDays: 7,
          viewerRole: ReviewActorRole.renter,
          peerReview: peerReview,
        ),
        nowUtc: completedAt.add(const Duration(days: 8)),
      );
      expect(
        expiredWithPeer.visibilityState,
        ReviewVisibilityState.publishedWindowExpired,
      );
      expect(expiredWithPeer.isPeerReviewVisible, isTrue);
      expect(expiredWithPeer.autoFiveStarApplied, isFalse);

      // Window expired with no reviews -> expiredNoReview, ZERO auto 5-star!
      final expiredEmpty = evaluator.evaluate(
        session: DoubleBlindReviewSession(
          bookingId: 'bk_1',
          completedAtUtc: completedAt,
          windowDays: 7,
          viewerRole: ReviewActorRole.renter,
        ),
        nowUtc: completedAt.add(const Duration(days: 8)),
      );
      expect(
        expiredEmpty.visibilityState,
        ReviewVisibilityState.expiredNoReview,
      );
      expect(expiredEmpty.visiblePeerReview, isNull);
      expect(expiredEmpty.autoFiveStarApplied, isFalse);
      expect(DoubleBlindReviewSession.autoFiveStarEnabled, isFalse);
    });

    test(
      'validates rating range, duplicate submission, expiry & comment length',
      () {
        final session = DoubleBlindReviewSession(
          bookingId: 'bk_2',
          completedAtUtc: completedAt,
          windowDays: 7,
          viewerRole: ReviewActorRole.renter,
        );

        expect(
          evaluator
              .validateSubmission(
                session: session,
                nowUtc: completedAt.add(const Duration(days: 1)),
                rating: 0,
                comment: 'bad',
              )
              .isFailure,
          isTrue,
        );
        expect(
          evaluator
              .validateSubmission(
                session: session,
                nowUtc: completedAt.add(const Duration(days: 8)),
                rating: 5,
                comment: 'late',
              )
              .isFailure,
          isTrue,
        );
        expect(
          evaluator
              .validateSubmission(
                session: session,
                nowUtc: completedAt.add(const Duration(days: 1)),
                rating: 5,
                comment: 'a' * 1001,
              )
              .isFailure,
          isTrue,
        );
        expect(
          evaluator
              .validateSubmission(
                session: session,
                nowUtc: completedAt.add(const Duration(days: 1)),
                rating: 5,
                comment: 'Rất hài lòng',
              )
              .isSuccess,
          isTrue,
        );
      },
    );
  });

  group('ReviewController & TripReviewScreen', () {
    test(
      'submits review and reveals peer review when both submitted',
      () async {
        final fakeRepo = _FakeReviewRepository(
          seededPeer: TripReviewEntity(
            reviewId: 'r_owner',
            bookingId: 'bk_rev_1',
            reviewerRole: ReviewActorRole.owner,
            rating: 5,
            comment: 'Khách rất giữ xe',
            tags: const <String>[],
            submittedAtUtc: DateTime.now().toUtc().subtract(
              const Duration(hours: 4),
            ),
          ),
        );
        final container = ProviderContainer(
          overrides: [reviewRepositoryProvider.overrideWithValue(fakeRepo)],
        );
        addTearDown(container.dispose);

        const key = (bookingId: 'bk_rev_1', activeRole: UserRole.renter);
        final sub = container.listen(reviewControllerProvider(key), (_, _) {});
        addTearDown(sub.close);
        final ctrl = container.read(reviewControllerProvider(key).notifier);
        await ctrl.loadSession();
        ctrl.setRating(4);
        ctrl.toggleTag('Xe sạch sẽ');
        ctrl.updateComment('Giao nhận xe minh bạch');

        final ok = await ctrl.submitReview();
        expect(ok, isTrue);
        final state = container.read(reviewControllerProvider(key));
        expect(state.evaluated?.isPeerReviewVisible, isTrue);
        expect(state.evaluated?.visiblePeerReview?.comment, 'Khách rất giữ xe');
      },
    );

    testWidgets('TripReviewScreen renders double-blind notice and submits', (
      tester,
    ) async {
      final fakeRepo = _FakeReviewRepository();
      await tester.pumpWidget(
        ProviderScope(
          overrides: [reviewRepositoryProvider.overrideWithValue(fakeRepo)],
          child: const MaterialApp(
            home: TripReviewScreen(bookingId: 'bk_rev_ui'),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(
        find.byKey(const Key('review_double_blind_policy_note')),
        findsOneWidget,
      );
      await tester.tap(find.byKey(const Key('review_star_4')));
      await tester.enterText(
        find.byKey(const Key('review_comment_field')),
        'Xe sạch, chủ xe hỗ trợ tốt',
      );
      await tester.scrollUntilVisible(
        find.byKey(const Key('review_submit_button')),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.ensureVisible(find.byKey(const Key('review_submit_button')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('review_submit_button')));
      await tester.pumpAndSettle();

      expect(find.textContaining('Đánh giá bạn đã nộp: 4 ★'), findsOneWidget);
      expect(
        find.byKey(const Key('review_peer_visibility_card')),
        findsOneWidget,
      );
    });
  });
}
