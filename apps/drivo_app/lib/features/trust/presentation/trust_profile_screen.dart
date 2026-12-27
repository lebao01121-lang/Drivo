import 'dart:async';

import 'package:drivo_core/drivo_core.dart';
import 'package:drivo_design_system/drivo_design_system.dart';
import 'package:drivo_l10n/drivo_l10n.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../application/trust_notifier.dart';
import '../domain/trust_entities.dart';

/// Màn hình Hồ sơ Tín nhiệm Drivo (`/r/trust`, WS 1 — BR-11 & Luật 91/2025).
///
/// Hiển thị đồng hồ điểm tín nhiệm (`DrivoTrustScoreDial`), huy hiệu hạng
/// (`DrivoTrustTierBadge`), 4 tiêu chí hành vi minh bạch nội sàn, danh sách
/// 4 điều kiện Miễn cọc, đánh giá ML v2 Shadow/Live và quyền đề nghị soát xét
/// thủ công theo Luật BVDLCN 91/2025.
class TrustProfileScreen extends ConsumerStatefulWidget {
  const TrustProfileScreen({super.key});

  @override
  ConsumerState<TrustProfileScreen> createState() => _TrustProfileScreenState();
}

class _TrustProfileScreenState extends ConsumerState<TrustProfileScreen> {
  final TextEditingController _appealCtrl = TextEditingController();

  @override
  void dispose() {
    _appealCtrl.dispose();
    super.dispose();
  }

  int _resolveEffectiveScore(
    TrustProfileEntity profile,
    TrustScoreMlV2Assessment? ml,
  ) {
    if (ml != null) {
      return ml.effectiveScore;
    }
    return switch (profile.tierCode.toUpperCase()) {
      'S' => 94,
      'A' => 84,
      'B' => 70,
      _ => 54,
    };
  }

  @override
  Widget build(BuildContext context) {
    final l10n = DrivoL10n.of(context);
    final state = ref.watch(trustNotifierProvider);
    final notifier = ref.read(trustNotifierProvider.notifier);
    final profile = state.profile;
    final ml = state.mlAssessment;
    final localeCode = l10n.locale.languageCode;
    final effectiveScore = _resolveEffectiveScore(profile, ml);

    return Scaffold(
      backgroundColor: DrivoCheckoutTokens.surfaceWhite,
      appBar: AppBar(
        backgroundColor: DrivoCheckoutTokens.surfaceWhite,
        surfaceTintColor: Colors.transparent,
        foregroundColor: DrivoCheckoutTokens.deepNavy,
        elevation: 0,
        scrolledUnderElevation: 0,
        bottom: const PreferredSize(
          preferredSize: Size.fromHeight(1),
          child: Divider(
            height: 1,
            thickness: 1,
            color: DrivoCheckoutTokens.cardBorder,
          ),
        ),
        title: Text(
          l10n.trustProfileTitle,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(
            fontSize: 17,
            fontWeight: FontWeight.w800,
            color: DrivoCheckoutTokens.deepNavy,
            letterSpacing: -0.2,
          ),
        ),
      ),
      body: SingleChildScrollView(
        key: const Key('trust_profile_scroll_view'),
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 28),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            _TrustHeroCard(
              profile: profile,
              effectiveScore: effectiveScore,
              localeCode: localeCode,
            ),
            const SizedBox(height: 14),
            if (ml != null) ...<Widget>[
              _MlV2AssessmentCard(ml: ml, l10n: l10n, localeCode: localeCode),
              const SizedBox(height: 14),
            ],
            _BehavioralCriteriaCard(criteria: profile.criteria),
            const SizedBox(height: 14),
            _ZeroDepositChecklistCard(profile: profile),
            const SizedBox(height: 14),
            _HumanReviewAppealCard(
              controller: _appealCtrl,
              state: state,
              onSubmit: () =>
                  unawaited(notifier.submitHumanReviewAppeal(_appealCtrl.text)),
            ),
          ],
        ),
      ),
    );
  }
}

class _TrustHeroCard extends StatelessWidget {
  const _TrustHeroCard({
    required this.profile,
    required this.effectiveScore,
    required this.localeCode,
  });

  final TrustProfileEntity profile;
  final int effectiveScore;
  final String localeCode;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      key: const Key('trust_profile_summary_card'),
      decoration: BoxDecoration(
        gradient: DrivoCheckoutTokens.iceHeaderGradient,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: DrivoCheckoutTokens.cardBorder),
        boxShadow: const <BoxShadow>[
          BoxShadow(
            color: Color(0x0D0F2336),
            blurRadius: 12,
            offset: Offset(0, 4),
          ),
        ],
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: <Widget>[
                DrivoTrustScoreDial(
                  key: const Key('trust_profile_score_dial'),
                  score: effectiveScore,
                  maxScore: 100,
                  tierLabel: 'Hạng ${profile.tierCode}',
                  size: 112,
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      DrivoTrustTierBadge(
                        tierCode: profile.tierCode,
                        isLiveMode: profile.isLiveMode,
                        localeCode: localeCode,
                      ),
                      const SizedBox(height: 8),
                      Text(
                        profile.tierLabelVi,
                        style: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w800,
                          color: DrivoCheckoutTokens.deepNavy,
                          height: 1.25,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 6,
                        ),
                        decoration: BoxDecoration(
                          color: DrivoCheckoutTokens.surfaceWhite,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                            color: DrivoCheckoutTokens.cardBorder,
                          ),
                        ),
                        child: Text(
                          'Trần giá trị xe mở khóa: ${Money.vnd(profile.unlockedVehicleValueCapVnd).format()}',
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: DrivoCheckoutTokens.electricTealDark,
                            height: 1.3,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            const DrivoTrustNoticeBanner(
              tone: DrivoNoticeTone.emerald,
              title: 'Dữ liệu nội sàn minh bạch · Không CIC / BHXH',
              message:
                  'Điểm tín nhiệm chỉ tổng hợp từ dữ liệu hợp pháp trên sàn Drivo '
                  '(chuyến hoàn tất, thâm niên GPLX, trả xe đúng giờ, không tranh chấp) '
                  '— không thu thập dữ liệu tín dụng bên thứ ba.',
            ),
          ],
        ),
      ),
    );
  }
}

class _BehavioralCriteriaCard extends StatelessWidget {
  const _BehavioralCriteriaCard({required this.criteria});

  final List<TrustCriterionProgress> criteria;

  @override
  Widget build(BuildContext context) {
    return DrivoSectionCard(
      key: const Key('trust_behavioral_criteria_card'),
      icon: Icons.fact_check_outlined,
      title: 'Tiêu chí minh bạch nâng hạng',
      subtitle: 'Cập nhật tự động theo lịch sử chuyến đi thực tế trên DRIVO',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          for (var i = 0; i < criteria.length; i++) ...<Widget>[
            _CriterionProgressRow(criterion: criteria[i]),
            if (i < criteria.length - 1) const SizedBox(height: 12),
          ],
        ],
      ),
    );
  }
}

class _CriterionProgressRow extends StatelessWidget {
  const _CriterionProgressRow({required this.criterion});

  final TrustCriterionProgress criterion;

  @override
  Widget build(BuildContext context) {
    final barColor = criterion.met
        ? DrivoCheckoutTokens.emeraldGreen
        : DrivoCheckoutTokens.electricTeal;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Expanded(
              child: Text(
                criterion.titleVi,
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: DrivoCheckoutTokens.deepNavy,
                  height: 1.3,
                ),
              ),
            ),
            const SizedBox(width: 8),
            DrivoTripStatusPill(
              label: criterion.met ? 'Đạt chuẩn' : 'Đang tích lũy',
              tone: criterion.met
                  ? DrivoNoticeTone.emerald
                  : DrivoNoticeTone.info,
              icon: criterion.met
                  ? Icons.check_circle_outline_rounded
                  : Icons.timelapse_rounded,
            ),
          ],
        ),
        const SizedBox(height: 6),
        ClipRRect(
          borderRadius: BorderRadius.circular(999),
          child: LinearProgressIndicator(
            value: criterion.progress.clamp(0.0, 1.0),
            minHeight: 8,
            backgroundColor: DrivoCheckoutTokens.surfaceMuted,
            valueColor: AlwaysStoppedAnimation<Color>(barColor),
          ),
        ),
        const SizedBox(height: 5),
        Text(
          criterion.summaryVi,
          style: const TextStyle(
            fontSize: 12,
            color: DrivoCheckoutTokens.bodySlate,
            height: 1.35,
          ),
        ),
      ],
    );
  }
}

class _ZeroDepositChecklistCard extends StatelessWidget {
  const _ZeroDepositChecklistCard({required this.profile});

  final TrustProfileEntity profile;

  @override
  Widget build(BuildContext context) {
    return DrivoSectionCard(
      key: const Key('trust_zero_deposit_checklist_card'),
      icon: Icons.verified_user_outlined,
      title: '4 điều kiện bắt buộc để Miễn cọc (BR-11)',
      subtitle: 'Cần đáp ứng đồng thời cả 4 điều kiện an toàn trên mỗi chuyến',
      trailing: DrivoTripStatusPill(
        label: profile.zeroDepositConditionsMet
            ? 'Đủ điều kiện'
            : 'Chưa mở khóa',
        tone: profile.zeroDepositConditionsMet
            ? DrivoNoticeTone.emerald
            : DrivoNoticeTone.warning,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          for (
            var i = 0;
            i < profile.zeroDepositExplanationsVi.length;
            i++
          ) ...<Widget>[
            _ZeroDepositConditionTile(
              text: profile.zeroDepositExplanationsVi[i],
              highlighted:
                  profile.zeroDepositExplanationsVi[i].contains(
                    'Đang hoạt động',
                  ) ||
                  profile.zeroDepositExplanationsVi[i].contains('Đã bật') ||
                  profile.zeroDepositExplanationsVi[i].contains('LIVE_MODE'),
            ),
            if (i < profile.zeroDepositExplanationsVi.length - 1)
              const SizedBox(height: 8),
          ],
        ],
      ),
    );
  }
}

class _ZeroDepositConditionTile extends StatelessWidget {
  const _ZeroDepositConditionTile({
    required this.text,
    required this.highlighted,
  });

  final String text;
  final bool highlighted;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 9),
      decoration: BoxDecoration(
        color: highlighted
            ? DrivoCheckoutTokens.emeraldSoftBg
            : DrivoCheckoutTokens.surfaceMuted,
        borderRadius: BorderRadius.circular(11),
        border: Border.all(
          color: highlighted
              ? DrivoCheckoutTokens.emeraldSoftBorder
              : DrivoCheckoutTokens.cardBorder,
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Icon(
            highlighted
                ? Icons.check_circle_rounded
                : Icons.info_outline_rounded,
            size: 17,
            color: highlighted
                ? DrivoCheckoutTokens.emeraldGreen
                : DrivoCheckoutTokens.bodySlate,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              text,
              style: const TextStyle(
                fontSize: 12.2,
                color: DrivoCheckoutTokens.bodyDark,
                height: 1.35,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _MlV2AssessmentCard extends StatelessWidget {
  const _MlV2AssessmentCard({
    required this.ml,
    required this.l10n,
    required this.localeCode,
  });

  final TrustScoreMlV2Assessment ml;
  final DrivoL10n l10n;
  final String localeCode;

  @override
  Widget build(BuildContext context) {
    return DrivoSectionCard(
      key: const Key('trust_ml_v2_reasons_card'),
      icon: ml.isActiveDecision
          ? Icons.auto_awesome_outlined
          : Icons.science_outlined,
      title: 'Đánh giá mô hình Trust Score ML v2',
      subtitle: 'Cổng kiểm định dữ liệu >= 10.000 chuyến có nhãn',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Wrap(
            spacing: 8,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: <Widget>[
              DrivoTripStatusPill(
                key: const Key('trust_ml_v2_mode_badge'),
                label: ml.isActiveDecision
                    ? l10n.trustMlV2BadgeActive
                    : l10n.trustMlV2BadgeShadow,
                tone: ml.isActiveDecision
                    ? DrivoNoticeTone.emerald
                    : DrivoNoticeTone.info,
                icon: ml.isActiveDecision
                    ? Icons.auto_awesome_outlined
                    : Icons.science_outlined,
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 5,
                ),
                decoration: BoxDecoration(
                  color: DrivoCheckoutTokens.surfaceMuted,
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(color: DrivoCheckoutTokens.cardBorder),
                ),
                child: Text(
                  'ML ${ml.mlNormalizedScore} (${ml.mlTierCode}) · v1 ${ml.ruleBasedV1Score} (${ml.ruleBasedV1TierCode})',
                  style: const TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                    color: DrivoCheckoutTokens.deepNavy,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            '${l10n.trustMlV2TripsGateLabel}: ${ml.labeledCompletedTripsCount} / ${ml.minLabeledTripsRequired}',
            style: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: DrivoCheckoutTokens.bodySlate,
            ),
          ),
          const SizedBox(height: 6),
          ClipRRect(
            borderRadius: BorderRadius.circular(999),
            child: LinearProgressIndicator(
              key: const Key('trust_ml_v2_trips_gate_progress'),
              value: ml.tripsGateProgress,
              minHeight: 8,
              backgroundColor: DrivoCheckoutTokens.surfaceMuted,
              valueColor: AlwaysStoppedAnimation<Color>(
                ml.isActiveDecision
                    ? DrivoCheckoutTokens.emeraldGreen
                    : DrivoCheckoutTokens.electricTeal,
              ),
            ),
          ),
          const SizedBox(height: 12),
          Text(
            l10n.trustMlV2TopReasonsTitle,
            style: const TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w800,
              color: DrivoCheckoutTokens.deepNavy,
            ),
          ),
          const SizedBox(height: 8),
          for (final reason in ml.topReasonCodes)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 8,
                ),
                decoration: BoxDecoration(
                  color: reason.impactDirection == 'POSITIVE'
                      ? DrivoCheckoutTokens.emeraldSoftBg
                      : DrivoCheckoutTokens.dangerSoftBg,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: reason.impactDirection == 'POSITIVE'
                        ? DrivoCheckoutTokens.emeraldSoftBorder
                        : DrivoCheckoutTokens.dangerSoftBorder,
                  ),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Icon(
                      reason.impactDirection == 'POSITIVE'
                          ? Icons.trending_up_rounded
                          : Icons.warning_amber_rounded,
                      size: 16,
                      color: reason.impactDirection == 'POSITIVE'
                          ? DrivoCheckoutTokens.emeraldDark
                          : DrivoCheckoutTokens.dangerRed,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        '${reason.labelForLocale(localeCode)} (${reason.code})',
                        style: const TextStyle(
                          fontSize: 12,
                          color: DrivoCheckoutTokens.bodyDark,
                          height: 1.35,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _HumanReviewAppealCard extends StatelessWidget {
  const _HumanReviewAppealCard({
    required this.controller,
    required this.state,
    required this.onSubmit,
  });

  final TextEditingController controller;
  final TrustUiState state;
  final VoidCallback onSubmit;

  @override
  Widget build(BuildContext context) {
    return DrivoSectionCard(
      key: const Key('trust_human_review_card'),
      icon: Icons.support_agent_outlined,
      title: 'Quyền giải thích & đề nghị soát xét thủ công (Luật 91/2025)',
      subtitle: 'Nhân sự vận hành Drivo sẽ kiểm tra hồ sơ và phản hồi theo SLA',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          TextField(
            key: const Key('trust_appeal_input'),
            controller: controller,
            maxLines: 3,
            decoration: DrivoCheckoutTokens.floatingInputDecoration(
              labelText: 'Nêu rõ nội dung cần nhân sự Drivo kiểm tra lại',
              hintText: 'Gợi ý: Tôi đã hoàn tất đủ chuyến không tranh chấp, đề nghị rà soát hạng tín nhiệm.',
            ),
          ),
          if (state.errorMessage != null) ...<Widget>[
            const SizedBox(height: 10),
            DrivoTrustNoticeBanner(
              tone: DrivoNoticeTone.danger,
              title: 'Chưa thể gửi yêu cầu',
              message: state.errorMessage!,
            ),
          ],
          if (state.appealReceipt != null) ...<Widget>[
            const SizedBox(height: 10),
            DrivoTrustNoticeBanner(
              tone: DrivoNoticeTone.emerald,
              title: 'Đã tiếp nhận yêu cầu soát xét',
              message:
                  '${state.appealReceipt!.appealId}: ${state.appealReceipt!.slaNoticeVi}',
              messageKey: const Key('trust_appeal_receipt_text'),
            ),
          ],
          const SizedBox(height: 12),
          DrivoGradientPillButton(
            buttonKey: const Key('trust_appeal_submit_btn'),
            onPressed: state.isSubmittingAppeal ? null : onSubmit,
            icon: Icons.support_agent_outlined,
            label: state.isSubmittingAppeal
                ? 'Đang gửi yêu cầu soát xét...'
                : 'Gửi yêu cầu soát xét thủ công',
          ),
        ],
      ),
    );
  }
}
