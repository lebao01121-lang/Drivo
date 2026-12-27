import 'package:drivo_core/drivo_core.dart';

import '../entities/review_entities.dart';

/// Nghiệp vụ đánh giá 2 chiều ẩn đồng thời trong cửa sổ cấu hình (`BR-10`).
///
/// Quy tắc:
/// - Ẩn đánh giá của đối phương cho đến khi cả 2 cùng nộp HOẶC hết cửa sổ 7 ngày.
/// - Không bao giờ tự động sinh đánh giá 5 sao khi một hoặc hai bên không đánh giá.
final class DoubleBlindReviewEvaluator {
  const DoubleBlindReviewEvaluator();

  EvaluatedReviewView evaluate({
    required DoubleBlindReviewSession session,
    required DateTime nowUtc,
  }) {
    final remaining = session.deadlineUtc.difference(nowUtc);
    final isExpired = remaining.isNegative || remaining == Duration.zero;
    final hasMine = session.myReview != null;
    final hasPeer = session.peerReview != null;

    if (hasMine && hasPeer) {
      return EvaluatedReviewView(
        visibilityState: ReviewVisibilityState.publishedBothSubmitted,
        canSubmitMyReview: false,
        isPeerReviewVisible: true,
        visiblePeerReview: session.peerReview,
        remainingDuration: isExpired ? Duration.zero : remaining,
        isWindowExpired: isExpired,
        autoFiveStarApplied: DoubleBlindReviewSession.autoFiveStarEnabled,
      );
    }

    if (isExpired) {
      if (hasMine || hasPeer) {
        return EvaluatedReviewView(
          visibilityState: ReviewVisibilityState.publishedWindowExpired,
          canSubmitMyReview: false,
          isPeerReviewVisible: hasPeer,
          visiblePeerReview: session.peerReview,
          remainingDuration: Duration.zero,
          isWindowExpired: true,
          autoFiveStarApplied: DoubleBlindReviewSession.autoFiveStarEnabled,
        );
      }
      return const EvaluatedReviewView(
        visibilityState: ReviewVisibilityState.expiredNoReview,
        canSubmitMyReview: false,
        isPeerReviewVisible: false,
        visiblePeerReview: null,
        remainingDuration: Duration.zero,
        isWindowExpired: true,
        autoFiveStarApplied: DoubleBlindReviewSession.autoFiveStarEnabled,
      );
    }

    if (hasMine) {
      return EvaluatedReviewView(
        visibilityState: ReviewVisibilityState.awaitingPeerSubmission,
        canSubmitMyReview: false,
        isPeerReviewVisible: false,
        visiblePeerReview: null,
        remainingDuration: remaining,
        isWindowExpired: false,
        autoFiveStarApplied: DoubleBlindReviewSession.autoFiveStarEnabled,
      );
    }

    return EvaluatedReviewView(
      visibilityState: ReviewVisibilityState.pendingBoth,
      canSubmitMyReview: true,
      isPeerReviewVisible: false,
      visiblePeerReview: null,
      remainingDuration: remaining,
      isWindowExpired: false,
      autoFiveStarApplied: DoubleBlindReviewSession.autoFiveStarEnabled,
    );
  }

  /// Kiểm tra hợp lệ đầu vào gửi đánh giá (1..5 sao, còn trong cửa sổ 7 ngày, chưa nộp trước đó).
  Result<void> validateSubmission({
    required DoubleBlindReviewSession session,
    required DateTime nowUtc,
    required int rating,
    required String comment,
  }) {
    if (session.myReview != null) {
      return const FailureResult<void>(
        ValidationFailure(
          message: 'Bạn đã gửi đánh giá cho chuyến đi này rồi.',
          code: 'REVIEW_ALREADY_SUBMITTED',
        ),
      );
    }
    if (!nowUtc.isBefore(session.deadlineUtc)) {
      return const FailureResult<void>(
        ValidationFailure(
          message: 'Đã hết thời hạn đánh giá sau khi hoàn tất chuyến đi.',
          code: 'REVIEW_WINDOW_EXPIRED',
        ),
      );
    }
    if (rating < 1 || rating > 5) {
      return const FailureResult<void>(
        ValidationFailure(
          message: 'Số sao đánh giá phải từ 1 đến 5.',
          code: 'REVIEW_INVALID_RATING',
        ),
      );
    }
    if (comment.trim().length > 1000) {
      return const FailureResult<void>(
        ValidationFailure(
          message: 'Nhận xét không được vượt quá 1.000 ký tự.',
          code: 'REVIEW_COMMENT_TOO_LONG',
        ),
      );
    }
    return const Success<void>(null);
  }
}
