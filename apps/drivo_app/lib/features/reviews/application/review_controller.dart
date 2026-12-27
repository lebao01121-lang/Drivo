import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/config/system_config_provider.dart';
import '../../../core/network/api_client_provider.dart';
import '../../../shared/domain/session_state.dart';
import '../data/repositories/review_repository_impl.dart';
import '../domain/entities/review_entities.dart';
import '../domain/repositories/review_repository.dart';
import '../domain/usecases/double_blind_review_evaluator.dart';

/// Khóa cô lập phiên đánh giá theo chuyến & vai trò (`activeRole`).
typedef ReviewSessionKey = ({String bookingId, UserRole activeRole});

final reviewRepositoryProvider = Provider<ReviewRepository>((ref) {
  return ReviewRepositoryImpl(
    apiClient: ref.watch(drivoApiClientProvider),
    readSystemConfig: () => ref.read(systemConfigProvider),
  );
});

@immutable
final class ReviewUiState {
  const ReviewUiState({
    required this.bookingId,
    required this.viewerRole,
    required this.selectedRating,
    required this.selectedTags,
    required this.commentDraft,
    this.session,
    this.evaluated,
    this.isLoading = false,
    this.isSubmitting = false,
    this.errorMessage,
    this.statusBanner,
  });

  final String bookingId;
  final ReviewActorRole viewerRole;
  final int selectedRating;
  final Set<String> selectedTags;
  final String commentDraft;
  final DoubleBlindReviewSession? session;
  final EvaluatedReviewView? evaluated;
  final bool isLoading;
  final bool isSubmitting;
  final String? errorMessage;
  final String? statusBanner;

  ReviewUiState copyWith({
    int? selectedRating,
    Set<String>? selectedTags,
    String? commentDraft,
    DoubleBlindReviewSession? session,
    EvaluatedReviewView? evaluated,
    bool? isLoading,
    bool? isSubmitting,
    String? errorMessage,
    bool clearError = false,
    String? statusBanner,
  }) {
    return ReviewUiState(
      bookingId: bookingId,
      viewerRole: viewerRole,
      selectedRating: selectedRating ?? this.selectedRating,
      selectedTags: selectedTags ?? this.selectedTags,
      commentDraft: commentDraft ?? this.commentDraft,
      session: session ?? this.session,
      evaluated: evaluated ?? this.evaluated,
      isLoading: isLoading ?? this.isLoading,
      isSubmitting: isSubmitting ?? this.isSubmitting,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
      statusBanner: statusBanner ?? this.statusBanner,
    );
  }
}

/// Điều phối Đánh giá 2 chiều Ẩn đồng thời (`BR-10`, Sprint 6) dùng `autoDispose`.
/// Không bao giờ có cơ chế tự động chấm 5 sao.
final class ReviewController extends Notifier<ReviewUiState> {
  ReviewController(this.arg);

  final ReviewSessionKey arg;
  final DoubleBlindReviewEvaluator _evaluator =
      const DoubleBlindReviewEvaluator();

  @override
  ReviewUiState build() {
    final actorRole = arg.activeRole == UserRole.owner
        ? ReviewActorRole.owner
        : ReviewActorRole.renter;
    final config = ref.watch(systemConfigProvider);
    final nowUtc = config.serverAdjustedNowUtc;
    final seedSession = DoubleBlindReviewSession(
      bookingId: arg.bookingId,
      completedAtUtc: nowUtc.subtract(const Duration(hours: 4)),
      windowDays: config.reviewWindowDays,
      viewerRole: actorRole,
    );
    return ReviewUiState(
      bookingId: arg.bookingId,
      viewerRole: actorRole,
      selectedRating: 5,
      selectedTags: const <String>{},
      commentDraft: '',
      session: seedSession,
      evaluated: _evaluator.evaluate(session: seedSession, nowUtc: nowUtc),
    );
  }

  Future<void> loadSession() async {
    state = state.copyWith(isLoading: true, clearError: true);
    final repo = ref.read(reviewRepositoryProvider);
    final res = await repo.loadReviewSession(
      bookingId: state.bookingId,
      viewerRole: state.viewerRole,
    );
    final nowUtc = ref.read(systemConfigProvider).serverAdjustedNowUtc;
    res.when(
      success: (session) {
        state = state.copyWith(
          session: session,
          evaluated: _evaluator.evaluate(session: session, nowUtc: nowUtc),
          isLoading: false,
          clearError: true,
        );
      },
      failure: (err) {
        state = state.copyWith(isLoading: false, errorMessage: err.message);
      },
    );
  }

  void setRating(int rating) {
    if (rating < 1 || rating > 5) {
      return;
    }
    state = state.copyWith(selectedRating: rating, clearError: true);
  }

  void toggleTag(String tag) {
    final next = Set<String>.from(state.selectedTags);
    if (!next.add(tag)) {
      next.remove(tag);
    }
    state = state.copyWith(selectedTags: Set<String>.unmodifiable(next));
  }

  void updateComment(String value) {
    state = state.copyWith(commentDraft: value, clearError: true);
  }

  Future<bool> submitReview() async {
    state = state.copyWith(isSubmitting: true, clearError: true);
    final repo = ref.read(reviewRepositoryProvider);
    final res = await repo.submitReview(
      bookingId: state.bookingId,
      reviewerRole: state.viewerRole,
      rating: state.selectedRating,
      comment: state.commentDraft,
      tags: state.selectedTags.toList(growable: false),
    );
    final nowUtc = ref.read(systemConfigProvider).serverAdjustedNowUtc;
    return res.when(
      success: (updated) {
        final view = _evaluator.evaluate(session: updated, nowUtc: nowUtc);
        state = state.copyWith(
          session: updated,
          evaluated: view,
          isSubmitting: false,
          clearError: true,
          statusBanner: view.isPeerReviewVisible
              ? 'Cả hai bên đã đánh giá — kết quả đã được công bố đồng thời.'
              : 'Đã gửi đánh giá thành công. Đánh giá của đối phương được ẩn cho đến khi đối phương nộp hoặc hết cửa sổ ${updated.windowDays} ngày.',
        );
        return true;
      },
      failure: (err) {
        state = state.copyWith(isSubmitting: false, errorMessage: err.message);
        return false;
      },
    );
  }
}

final reviewControllerProvider = NotifierProvider.autoDispose
    .family<ReviewController, ReviewUiState, ReviewSessionKey>(
      ReviewController.new,
    );
