/// Vai trò người gửi đánh giá trong chuyến đi.
enum ReviewActorRole {
  renter,
  owner;

  String get labelVi => switch (this) {
    ReviewActorRole.renter => 'Khách thuê',
    ReviewActorRole.owner => 'Chủ xe',
  };
}

/// Trạng thái hiển thị đánh giá 2 chiều ẩn đồng thời (`BR-10`).
enum ReviewVisibilityState {
  /// Chưa bên nào gửi đánh giá và vẫn còn hạn 7 ngày.
  pendingBoth,

  /// Bạn đã gửi đánh giá, đang ẩn đánh giá của đối phương cho đến khi đối phương gửi hoặc hết hạn.
  awaitingPeerSubmission,

  /// Cả hai bên đã gửi đánh giá -> công bố đồng thời.
  publishedBothSubmitted,

  /// Hết cửa sổ đánh giá (7 ngày) -> công bố đánh giá đã nộp (nếu có); KHÔNG tự chấm 5 sao.
  publishedWindowExpired,

  /// Hết cửa sổ đánh giá mà không có đánh giá nào được gửi -> giữ trống (cấm auto 5 sao).
  expiredNoReview,
}

/// Một bản ghi đánh giá chuyến đi sau `COMPLETED`.
final class TripReviewEntity {
  const TripReviewEntity({
    required this.reviewId,
    required this.bookingId,
    required this.reviewerRole,
    required this.rating,
    required this.comment,
    required this.tags,
    required this.submittedAtUtc,
  });

  final String reviewId;
  final String bookingId;
  final ReviewActorRole reviewerRole;

  /// Điểm sao từ 1 đến 5.
  final int rating;
  final String comment;
  final List<String> tags;
  final DateTime submittedAtUtc;
}

/// Phiên đánh giá 2 chiều ẩn đồng thời (`BR-10`, Sprint 6).
///
/// Bất biến nghiệp vụ: `autoFiveStarEnabled` luôn là `false` (cấm hoàn toàn tự động chấm 5 sao).
final class DoubleBlindReviewSession {
  const DoubleBlindReviewSession({
    required this.bookingId,
    required this.completedAtUtc,
    required this.windowDays,
    required this.viewerRole,
    this.myReview,
    this.peerReview,
  });

  /// Bất biến `BR-10`: Cấm tự động chấm 5 sao khi quá hạn.
  static const bool autoFiveStarEnabled = false;

  final String bookingId;
  final DateTime completedAtUtc;

  /// Số ngày cửa sổ đánh giá đọc từ `SystemConfig` (mặc định 7 ngày).
  final int windowDays;
  final ReviewActorRole viewerRole;
  final TripReviewEntity? myReview;
  final TripReviewEntity? peerReview;

  DateTime get deadlineUtc => completedAtUtc.add(Duration(days: windowDays));
}

/// Kết quả đánh giá trạng thái hiển thị của phiên đánh giá ẩn đồng thời.
final class EvaluatedReviewView {
  const EvaluatedReviewView({
    required this.visibilityState,
    required this.canSubmitMyReview,
    required this.isPeerReviewVisible,
    required this.visiblePeerReview,
    required this.remainingDuration,
    required this.isWindowExpired,
    required this.autoFiveStarApplied,
  });

  final ReviewVisibilityState visibilityState;
  final bool canSubmitMyReview;
  final bool isPeerReviewVisible;
  final TripReviewEntity? visiblePeerReview;
  final Duration remainingDuration;
  final bool isWindowExpired;

  /// Luôn là `false` để kiểm chứng bất biến không bao giờ có auto 5 sao.
  final bool autoFiveStarApplied;
}
