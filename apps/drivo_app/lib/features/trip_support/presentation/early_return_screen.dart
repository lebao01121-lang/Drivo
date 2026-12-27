import 'dart:async';

import 'package:drivo_core/drivo_core.dart';
import 'package:drivo_design_system/drivo_design_system.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../shared/domain/session_state.dart';
import '../application/trip_support_controller.dart';
import '../domain/entities/trip_support_entities.dart';

/// Màn hình Trả xe sớm (Early Return, Sprint 6):
/// Ghi nhận thời điểm trả thực tế và hiển thị bảng hoàn tiền tham số từ `SystemConfig`.
class EarlyReturnScreen extends ConsumerStatefulWidget {
  const EarlyReturnScreen({
    required this.bookingId,
    this.dailyBaseRate = const Money.vnd(900000),
    super.key,
  });

  final String bookingId;
  final Money dailyBaseRate;

  @override
  ConsumerState<EarlyReturnScreen> createState() => _EarlyReturnScreenState();
}

class _EarlyReturnScreenState extends ConsumerState<EarlyReturnScreen> {
  static const List<int> _earlyHourOptions = <int>[12, 36, 52];

  int _earlyHours = 36;
  bool _notified24hBefore = true;
  final TextEditingController _reasonCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final activeRole = ref.read(sessionProvider).activeRole;
      unawaited(
        ref
            .read(
              tripSupportControllerProvider((
                bookingId: widget.bookingId,
                activeRole: activeRole,
              )).notifier,
            )
            .loadPolicy(),
      );
    });
  }

  @override
  void dispose() {
    _reasonCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final activeRole = ref.watch(sessionProvider).activeRole;
    final key = (bookingId: widget.bookingId, activeRole: activeRole);
    final state = ref.watch(tripSupportControllerProvider(key));
    final controller = ref.read(tripSupportControllerProvider(key).notifier);
    final breakdown = state.earlyReturnBreakdown;
    final noticeHours = state.policy?.earlyReturnNoticeHours ?? 24;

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
          bottom: const PreferredSize(
            preferredSize: Size.fromHeight(1),
            child: Divider(
              height: 1,
              thickness: 1,
              color: DrivoCheckoutTokens.cardBorder,
            ),
          ),
          title: Text(
            'Trả xe sớm · ${widget.bookingId}',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 15.5,
              fontWeight: FontWeight.w800,
              color: DrivoCheckoutTokens.deepNavy,
            ),
          ),
          actions: const <Widget>[
            Padding(
              padding: EdgeInsets.only(right: 12),
              child: DrivoTripStatusPill(
                label: 'TGTT',
                tone: DrivoNoticeTone.emerald,
                icon: Icons.verified_outlined,
              ),
            ),
          ],
        ),
        body: ListView(
          key: const Key('early_return_screen_scroll'),
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
          children: <Widget>[
            DrivoTrustNoticeBanner(
              key: const Key('early_return_policy_banner'),
              tone: DrivoNoticeTone.info,
              icon: Icons.policy_outlined,
              title: 'Ghi nhận trả xe sớm & Hoàn tiền tham số',
              message:
                  'Ngày thuê đã bắt đầu không áp dụng hoàn tiền; ngày trọn vẹn (24h) chưa sử dụng được hoàn theo tỷ lệ tham số nếu báo trước ít nhất $noticeHours giờ.',
            ),
            const SizedBox(height: 14),
            DrivoSectionCard(
              title: 'Thông tin trả xe sớm',
              subtitle:
                  'Đơn giá tham chiếu: ${widget.dailyBaseRate.format()}/ngày',
              icon: Icons.event_repeat_rounded,
              trailing: DrivoTripStatusPill(
                label: _notified24hBefore
                    ? 'Đã báo >= ${noticeHours}h'
                    : 'Báo muộn',
                tone: _notified24hBefore
                    ? DrivoNoticeTone.emerald
                    : DrivoNoticeTone.warning,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  const Text(
                    'Khoảng thời gian trả sớm hơn hợp đồng',
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                      color: DrivoCheckoutTokens.bodySlate,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: <Widget>[
                      for (final hours in _earlyHourOptions)
                        ChoiceChip(
                          key: Key('early_return_hours_$hours'),
                          label: Text('Sớm ${hours}h'),
                          selected: _earlyHours == hours,
                          selectedColor: DrivoCheckoutTokens.iceTintBg,
                          backgroundColor: DrivoCheckoutTokens.surfaceMuted,
                          checkmarkColor: DrivoCheckoutTokens.electricTealDark,
                          side: BorderSide(
                            color: _earlyHours == hours
                                ? DrivoCheckoutTokens.electricTeal
                                : DrivoCheckoutTokens.cardBorder,
                            width: _earlyHours == hours ? 1.4 : 1.0,
                          ),
                          shape: const StadiumBorder(),
                          labelStyle: TextStyle(
                            fontSize: 13,
                            fontWeight: _earlyHours == hours
                                ? FontWeight.w800
                                : FontWeight.w600,
                            color: _earlyHours == hours
                                ? DrivoCheckoutTokens.electricTealDark
                                : DrivoCheckoutTokens.deepNavy,
                          ),
                          onSelected: (_) {
                            setState(() => _earlyHours = hours);
                          },
                        ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Material(
                    color: DrivoCheckoutTokens.surfaceMuted,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                      side: const BorderSide(
                        color: DrivoCheckoutTokens.cardBorder,
                      ),
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: SwitchListTile(
                      key: const Key('early_return_notice_switch'),
                      activeThumbColor: DrivoCheckoutTokens.electricTeal,
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 2,
                      ),
                      title: Text(
                        'Đã thông báo trả sớm trước >= $noticeHours giờ',
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: DrivoCheckoutTokens.deepNavy,
                        ),
                      ),
                      subtitle: Text(
                        _notified24hBefore
                            ? 'Đủ điều kiện xem xét hoàn một phần ngày trọn vẹn chưa sử dụng.'
                            : 'Thông báo muộn hơn $noticeHours giờ sẽ không áp dụng hoàn một phần.',
                        style: const TextStyle(
                          fontSize: 11.8,
                          color: DrivoCheckoutTokens.bodySlate,
                        ),
                      ),
                      value: _notified24hBefore,
                      onChanged: (v) => setState(() => _notified24hBefore = v),
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    key: const Key('early_return_reason_field'),
                    controller: _reasonCtrl,
                    maxLines: 2,
                    style: const TextStyle(
                      fontSize: 13.5,
                      color: DrivoCheckoutTokens.bodyDark,
                    ),
                    decoration: DrivoCheckoutTokens.floatingInputDecoration(
                      labelText: 'Lý do trả xe sớm (tùy chọn)',
                      hintText:
                          'VD: Hoàn tất lịch trình công tác sớm hơn dự kiến...',
                      prefixIcon: const Icon(
                        Icons.edit_note_rounded,
                        size: 18,
                        color: DrivoCheckoutTokens.electricTealDark,
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  DrivoGradientPillButton(
                    buttonKey: const Key('early_return_submit_button'),
                    icon: Icons.calculate_outlined,
                    height: 48,
                    label: 'Ghi nhận giờ trả thực tế & Tính hoàn',
                    onPressed: state.isBusy
                        ? null
                        : () {
                            final now = DateTime.now().toUtc();
                            final originalEnd = now.add(
                              Duration(hours: _earlyHours),
                            );
                            final noticedAt = _notified24hBefore
                                ? now.subtract(Duration(hours: noticeHours + 2))
                                : now.subtract(const Duration(hours: 4));
                            unawaited(
                              controller.submitEarlyReturn(
                                originalEndAtUtc: originalEnd,
                                actualCheckoutAtUtc: now,
                                noticedAtUtc: noticedAt,
                                dailyBaseRate: widget.dailyBaseRate,
                              ),
                            );
                          },
                  ),
                ],
              ),
            ),
            if (state.errorMessage != null) ...<Widget>[
              const SizedBox(height: 12),
              DrivoTrustNoticeBanner(
                tone: DrivoNoticeTone.danger,
                title: 'Không thể ghi nhận trả xe sớm',
                message: state.errorMessage!,
              ),
            ],
            if (breakdown != null) ...<Widget>[
              const SizedBox(height: 14),
              _buildBreakdownCard(breakdown),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildBreakdownCard(EarlyReturnBreakdownEntity breakdown) {
    final refundPercent = (breakdown.refundRateApplied * 100).round();
    return DrivoSectionCard(
      key: const Key('early_return_breakdown_card'),
      title: 'Kết quả đối soát Trả xe sớm',
      subtitle: 'Hoàn trả minh bạch qua cổng trung gian thanh toán (TGTT)',
      icon: Icons.receipt_long_outlined,
      trailing: DrivoTripStatusPill(
        label: breakdown.recordedOnServer ? 'Đã ghi nhận' : 'Tạm tính',
        tone: DrivoNoticeTone.emerald,
        icon: Icons.verified_outlined,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          _kvRow(
            'Số ngày trọn vẹn chưa sử dụng',
            '${breakdown.unusedFullDays} ngày',
          ),
          _kvRow('Tỷ lệ hoàn áp dụng', '$refundPercent%'),
          _kvRow(
            'Phần giữ lại theo điều khoản',
            breakdown.retainedAmount.format(),
          ),
          const SizedBox(height: 10),
          Container(
            key: const Key('early_return_refund_highlight'),
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: DrivoCheckoutTokens.emeraldSoftBg,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: DrivoCheckoutTokens.emeraldSoftBorder,
                width: 1.2,
              ),
            ),
            child: Row(
              children: <Widget>[
                Container(
                  width: 34,
                  height: 34,
                  decoration: BoxDecoration(
                    color: DrivoCheckoutTokens.emeraldBadgeBg,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  alignment: Alignment.center,
                  child: const Icon(
                    Icons.payments_outlined,
                    size: 18,
                    color: DrivoCheckoutTokens.emeraldDark,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      const Text(
                        'Dự kiến hoàn qua TGTT',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: DrivoCheckoutTokens.emeraldDark,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        breakdown.refundableAmount.format(),
                        style: const TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w800,
                          color: DrivoCheckoutTokens.deepNavy,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          Text(
            breakdown.policyExplanationVi,
            style: const TextStyle(
              fontSize: 12.2,
              color: DrivoCheckoutTokens.bodySlate,
              height: 1.4,
            ),
          ),
        ],
      ),
    );
  }

  Widget _kvRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Expanded(
            child: Text(
              label,
              style: const TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w500,
                color: DrivoCheckoutTokens.bodySlate,
              ),
            ),
          ),
          const SizedBox(width: 8),
          Text(
            value,
            style: const TextStyle(
              fontSize: 13.2,
              fontWeight: FontWeight.w700,
              color: DrivoCheckoutTokens.deepNavy,
            ),
          ),
        ],
      ),
    );
  }
}
