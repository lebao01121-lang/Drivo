import 'dart:async';

import 'package:drivo_design_system/drivo_design_system.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../shared/domain/session_state.dart';
import '../application/review_controller.dart';
import '../domain/entities/review_entities.dart';

/// Màn hình Đánh giá 2 chiều Ẩn đồng thời trong cửa sổ 7 ngày (`BR-10`, Sprint 6).
///
/// Bất biến:
/// - Ẩn đánh giá đối phương cho tới khi cả 2 bên cùng gửi hoặc hết 7 ngày.
/// - Không có bất kỳ logic tự động chấm 5 sao nào.
class TripReviewScreen extends ConsumerStatefulWidget {
  const TripReviewScreen({required this.bookingId, super.key});

  final String bookingId;

  @override
  ConsumerState<TripReviewScreen> createState() => _TripReviewScreenState();
}

class _TripReviewScreenState extends ConsumerState<TripReviewScreen> {
  static const Color _starGold = Color(0xFFF59E0B);
  static const Color _starGoldSoftBg = Color(0xFFFEF3C7);

  static const List<String> _renterTags = <String>[
    'Xe sạch sẽ',
    'Giao xe đúng giờ',
    'Biên bản minh bạch',
    'Chủ xe nhiệt tình',
  ];

  static const List<String> _ownerTags = <String>[
    'Giữ gìn xe tốt',
    'Trả xe đúng giờ',
    'Giao tiếp lịch sự',
    'Tuân thủ quy định',
  ];

  final TextEditingController _commentCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final activeRole = ref.read(sessionProvider).activeRole;
      unawaited(
        ref
            .read(
              reviewControllerProvider((
                bookingId: widget.bookingId,
                activeRole: activeRole,
              )).notifier,
            )
            .loadSession(),
      );
    });
  }

  @override
  void dispose() {
    _commentCtrl.dispose();
    super.dispose();
  }

  String _ratingLabelVi(int rating) => switch (rating) {
    1 => '1 ★ · Chưa hài lòng',
    2 => '2 ★ · Cần cải thiện',
    3 => '3 ★ · Bình thường',
    4 => '4 ★ · Hài lòng',
    _ => '5 ★ · Rất hài lòng',
  };

  @override
  Widget build(BuildContext context) {
    final activeRole = ref.watch(sessionProvider).activeRole;
    final key = (bookingId: widget.bookingId, activeRole: activeRole);
    final state = ref.watch(reviewControllerProvider(key));
    final controller = ref.read(reviewControllerProvider(key).notifier);
    final evaluated = state.evaluated;
    final tags = state.viewerRole == ReviewActorRole.owner
        ? _ownerTags
        : _renterTags;
    final windowDays = state.session?.windowDays ?? 7;

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.dark.copyWith(
        statusBarColor: Colors.transparent,
      ),
      child: Scaffold(
        backgroundColor: DrivoCheckoutTokens.surfaceWhite,
        appBar: AppBar(
          backgroundColor: DrivoCheckoutTokens.surfaceWhite,
          foregroundColor: DrivoCheckoutTokens.deepNavy,
          surfaceTintColor: Colors.transparent,
          elevation: 0,
          scrolledUnderElevation: 0,
          centerTitle: false,
          iconTheme: const IconThemeData(color: DrivoCheckoutTokens.deepNavy),
          title: Text(
            'Đánh giá 2 chiều · ${widget.bookingId}',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w800,
              color: DrivoCheckoutTokens.deepNavy,
            ),
          ),
        ),
        body: ListView(
          key: const Key('review_scroll'),
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
          children: <Widget>[
            DrivoTrustNoticeBanner(
              key: const Key('review_blind_trust_banner'),
              tone: DrivoNoticeTone.info,
              icon: Icons.visibility_off_outlined,
              title: 'Cơ chế Đánh giá Ẩn đồng thời ($windowDays ngày · BR-10)',
              message:
                  'Cửa sổ đánh giá kéo dài $windowDays ngày sau COMPLETED. '
                  'Nhận xét chỉ hiển thị khi cả hai bên cùng nộp hoặc khi hết hạn. '
                  'Drivo KHÔNG tự động chấm 5 sao nếu bỏ qua đánh giá.',
              messageKey: const Key('review_double_blind_policy_note'),
            ),
            if (evaluated != null) ...<Widget>[
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 6,
                children: <Widget>[
                  DrivoTripStatusPill(
                    key: const Key('review_window_status_pill'),
                    icon: evaluated.isWindowExpired
                        ? Icons.event_busy_outlined
                        : Icons.schedule_rounded,
                    label: evaluated.isWindowExpired
                        ? 'Đã hết cửa sổ đánh giá'
                        : 'Còn lại ${evaluated.remainingDuration.inDays} ngày '
                              '${evaluated.remainingDuration.inHours.remainder(24)} giờ',
                    tone: evaluated.isWindowExpired
                        ? DrivoNoticeTone.warning
                        : DrivoNoticeTone.emerald,
                  ),
                ],
              ),
            ],
            if (state.statusBanner != null) ...<Widget>[
              const SizedBox(height: 10),
              DrivoTrustNoticeBanner(
                key: const Key('review_status_banner'),
                tone: DrivoNoticeTone.emerald,
                icon: Icons.verified_rounded,
                title: 'Đã ghi nhận đánh giá',
                message: state.statusBanner,
              ),
            ],
            if (state.errorMessage != null) ...<Widget>[
              const SizedBox(height: 10),
              DrivoTrustNoticeBanner(
                key: const Key('review_error_banner'),
                tone: DrivoNoticeTone.danger,
                icon: Icons.error_outline_rounded,
                title: 'Chưa thể gửi đánh giá',
                message: state.errorMessage,
              ),
            ],
            const SizedBox(height: 12),
            if (evaluated != null && evaluated.canSubmitMyReview)
              DrivoSectionCard(
                key: const Key('review_compose_card'),
                title: 'Đánh giá của bạn (${state.viewerRole.labelVi})',
                subtitle:
                    'Chọn mức sao trực tiếp và điểm nổi bật của chuyến đi',
                icon: Icons.star_rate_rounded,
                trailing: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 9,
                    vertical: 4,
                  ),
                  decoration: const ShapeDecoration(
                    color: _starGoldSoftBg,
                    shape: StadiumBorder(),
                  ),
                  child: Text(
                    '${state.selectedRating} ★',
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                      color: DrivoCheckoutTokens.warningAmberText,
                    ),
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Container(
                      key: const Key('review_star_selector_box'),
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 8,
                      ),
                      decoration: BoxDecoration(
                        color: DrivoCheckoutTokens.surfaceMuted,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: DrivoCheckoutTokens.cardBorder,
                        ),
                      ),
                      child: Column(
                        children: <Widget>[
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                            children: List<Widget>.generate(5, (index) {
                              final star = index + 1;
                              final selected = star <= state.selectedRating;
                              return IconButton(
                                key: Key('review_star_$star'),
                                onPressed: () => controller.setRating(star),
                                tooltip: '$star sao',
                                visualDensity: VisualDensity.compact,
                                icon: Icon(
                                  selected
                                      ? Icons.star_rounded
                                      : Icons.star_outline_rounded,
                                  color: selected
                                      ? _starGold
                                      : DrivoCheckoutTokens.outlineBorder,
                                  size: 32,
                                ),
                              );
                            }),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            _ratingLabelVi(state.selectedRating),
                            key: const Key('review_rating_caption'),
                            style: const TextStyle(
                              fontSize: 12.2,
                              fontWeight: FontWeight.w700,
                              color: DrivoCheckoutTokens.deepNavy,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),
                    const Text(
                      'Điểm nổi bật của chuyến đi',
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                        color: DrivoCheckoutTokens.bodyDark,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      children: tags
                          .map((tag) {
                            final isSelected = state.selectedTags.contains(tag);
                            return FilterChip(
                              label: Text(
                                tag,
                                style: TextStyle(
                                  fontSize: 12.2,
                                  fontWeight: isSelected
                                      ? FontWeight.w700
                                      : FontWeight.w500,
                                  color: isSelected
                                      ? DrivoCheckoutTokens.electricTealDark
                                      : DrivoCheckoutTokens.bodyDark,
                                ),
                              ),
                              selected: isSelected,
                              selectedColor: DrivoCheckoutTokens.iceTintBg,
                              backgroundColor: DrivoCheckoutTokens.surfaceMuted,
                              checkmarkColor:
                                  DrivoCheckoutTokens.electricTealDark,
                              side: BorderSide(
                                color: isSelected
                                    ? DrivoCheckoutTokens.electricTeal
                                    : DrivoCheckoutTokens.cardBorder,
                              ),
                              shape: const StadiumBorder(),
                              visualDensity: VisualDensity.compact,
                              onSelected: (_) => controller.toggleTag(tag),
                            );
                          })
                          .toList(growable: false),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      key: const Key('review_comment_field'),
                      controller: _commentCtrl,
                      maxLines: 3,
                      onChanged: controller.updateComment,
                      decoration: DrivoCheckoutTokens.floatingInputDecoration(
                        labelText: 'Nhận xét khách quan về chuyến đi',
                        hintText: 'Chia sẻ tình trạng xe, sự đúng giờ và quy trình bàn giao...',
                      ),
                    ),
                    const SizedBox(height: 14),
                    DrivoGradientPillButton(
                      buttonKey: const Key('review_submit_button'),
                      icon: Icons.send_rounded,
                      label: state.isSubmitting
                          ? 'Đang gửi...'
                          : 'Gửi đánh giá ẩn đồng thời',
                      onPressed: state.isSubmitting
                          ? null
                          : () => unawaited(controller.submitReview()),
                    ),
                  ],
                ),
              )
            else if (state.session?.myReview != null)
              DrivoSectionCard(
                key: const Key('review_my_submitted_card'),
                title:
                    'Đánh giá bạn đã nộp: ${state.session!.myReview!.rating} ★',
                subtitle: 'Vai trò: ${state.viewerRole.labelVi}',
                icon: Icons.check_circle_outline_rounded,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Row(
                      children: List<Widget>.generate(5, (index) {
                        final filled = index < state.session!.myReview!.rating;
                        return Icon(
                          filled
                              ? Icons.star_rounded
                              : Icons.star_outline_rounded,
                          size: 20,
                          color: filled
                              ? _starGold
                              : DrivoCheckoutTokens.outlineBorder,
                        );
                      }),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      state.session!.myReview!.comment.isEmpty
                          ? 'Không có nhận xét bổ sung.'
                          : state.session!.myReview!.comment,
                      style: const TextStyle(
                        fontSize: 13,
                        color: DrivoCheckoutTokens.bodyDark,
                        height: 1.4,
                      ),
                    ),
                    if (state.session!.myReview!.tags.isNotEmpty) ...<Widget>[
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: state.session!.myReview!.tags
                            .map(
                              (tag) => Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 9,
                                  vertical: 4,
                                ),
                                decoration: const ShapeDecoration(
                                  color: DrivoCheckoutTokens.iceTintBg,
                                  shape: StadiumBorder(
                                    side: BorderSide(
                                      color: DrivoCheckoutTokens.cardBorder,
                                    ),
                                  ),
                                ),
                                child: Text(
                                  tag,
                                  style: const TextStyle(
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w600,
                                    color: DrivoCheckoutTokens.electricTealDark,
                                  ),
                                ),
                              ),
                            )
                            .toList(growable: false),
                      ),
                    ],
                  ],
                ),
              ),
            const SizedBox(height: 12),
            DrivoSectionCard(
              key: const Key('review_peer_visibility_card'),
              title: 'Đánh giá từ đối phương',
              subtitle:
                  evaluated != null &&
                      evaluated.isPeerReviewVisible &&
                      evaluated.visiblePeerReview != null
                  ? 'Đã công bố đồng thời theo BR-10'
                  : 'Ẩn hai chiều cho tới khi cả hai cùng nộp hoặc hết $windowDays ngày',
              icon:
                  evaluated != null &&
                      evaluated.isPeerReviewVisible &&
                      evaluated.visiblePeerReview != null
                  ? Icons.visibility_outlined
                  : Icons.lock_clock_outlined,
              child:
                  evaluated != null &&
                      evaluated.isPeerReviewVisible &&
                      evaluated.visiblePeerReview != null
                  ? Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Row(
                          children: <Widget>[
                            ...List<Widget>.generate(5, (index) {
                              final filled =
                                  index < evaluated.visiblePeerReview!.rating;
                              return Icon(
                                filled
                                    ? Icons.star_rounded
                                    : Icons.star_outline_rounded,
                                size: 20,
                                color: filled
                                    ? _starGold
                                    : DrivoCheckoutTokens.outlineBorder,
                              );
                            }),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                '${evaluated.visiblePeerReview!.rating} ★ · '
                                '${evaluated.visiblePeerReview!.reviewerRole.labelVi}',
                                style: const TextStyle(
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w800,
                                  color: DrivoCheckoutTokens.deepNavy,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        Text(
                          evaluated.visiblePeerReview!.comment,
                          style: const TextStyle(
                            fontSize: 13,
                            color: DrivoCheckoutTokens.bodyDark,
                            height: 1.4,
                          ),
                        ),
                      ],
                    )
                  : Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: DrivoCheckoutTokens.surfaceMuted,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: DrivoCheckoutTokens.cardBorder,
                        ),
                      ),
                      child: Text(
                        evaluated?.visibilityState ==
                                ReviewVisibilityState.expiredNoReview
                            ? 'Đã hết cửa sổ đánh giá mà chưa có nhận xét từ đối phương (không tự động chấm 5 sao).'
                            : 'Đang được ẩn theo quy tắc BR-10 cho đến khi cả hai bên cùng gửi hoặc hết hạn $windowDays ngày.',
                        style: const TextStyle(
                          fontSize: 12.5,
                          color: DrivoCheckoutTokens.bodySlate,
                          height: 1.4,
                        ),
                      ),
                    ),
            ),
          ],
        ),
      ),
    );
  }
}
