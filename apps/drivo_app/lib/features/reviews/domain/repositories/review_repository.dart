import 'package:drivo_core/drivo_core.dart';

import '../entities/review_entities.dart';

/// Giao diện truy xuất & gửi đánh giá 2 chiều ẩn đồng thời (`BR-10`).
abstract interface class ReviewRepository {
  Future<Result<DoubleBlindReviewSession>> loadReviewSession({
    required String bookingId,
    required ReviewActorRole viewerRole,
  });

  Future<Result<DoubleBlindReviewSession>> submitReview({
    required String bookingId,
    required ReviewActorRole reviewerRole,
    required int rating,
    required String comment,
    required List<String> tags,
  });
}
