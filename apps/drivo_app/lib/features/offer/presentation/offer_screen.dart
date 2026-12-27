import 'dart:async';

import 'package:drivo_core/drivo_core.dart';
import 'package:drivo_design_system/drivo_design_system.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../shared/domain/session_state.dart';
import '../application/offer_controller.dart';
import '../domain/entities/offer_entities.dart';
import 'offer_chat_card.dart';

/// Màn hình Đề xuất giá dài ngày có rào chắn (`/trips/:bookingId/offer`, WS 4).
///
/// Rào chắn bắt buộc:
/// - Chỉ bật khi thời lượng thuê >= số ngày cấu hình (`SystemConfig`, mặc định 4 ngày)
///   và nằm trọn trong ngày thường (Thứ 2 – Thứ 6).
/// - Ẩn/chặn vào cuối tuần, dịp Lễ, Tết và ngày cao điểm.
/// - Xác nhận chốt 1 chạm bằng sinh trắc học (`local_auth`) và hiển thị `price_quote_id` mới.
class OfferScreen extends ConsumerStatefulWidget {
  const OfferScreen({
    required this.bookingId,
    this.vehicleId = 'veh_hcmc_001',
    this.vehicleName = 'VinFast VF 8 Plus',
    this.listedDailyRate = const Money.vnd(1100000),
    this.startAtUtc,
    this.endAtUtc,
    this.isHolidayOrPeak = false,
    super.key,
  });

  final String bookingId;
  final String vehicleId;
  final String vehicleName;
  final Money listedDailyRate;
  final DateTime? startAtUtc;
  final DateTime? endAtUtc;
  final bool isHolidayOrPeak;

  @override
  ConsumerState<OfferScreen> createState() => _OfferScreenState();
}

class _OfferScreenState extends ConsumerState<OfferScreen> {
  final TextEditingController _proposedRateCtrl = TextEditingController(
    text: '950000',
  );
  final TextEditingController _counterRateCtrl = TextEditingController(
    text: '1020000',
  );
  final TextEditingController _noteCtrl = TextEditingController();

  late DateTime _startAtUtc;
  late DateTime _endAtUtc;
  late bool _isHolidayOrPeak;

  @override
  void initState() {
    super.initState();
    // Mặc định chọn khung Thứ 2 -> Thứ 6 (4 ngày thường hợp lệ).
    _startAtUtc = widget.startAtUtc ?? DateTime.utc(2026, 12, 14, 2, 0);
    _endAtUtc = widget.endAtUtc ?? DateTime.utc(2026, 12, 18, 2, 0);
    _isHolidayOrPeak = widget.isHolidayOrPeak;

    WidgetsBinding.instance.addPostFrameCallback((_) {
      _reinitialize();
    });
  }

  void _reinitialize() {
    final activeRole = ref.read(sessionProvider).activeRole;
    unawaited(
      ref
          .read(
            offerControllerProvider((
              bookingId: widget.bookingId,
              activeRole: activeRole,
            )).notifier,
          )
          .initialize(
            startAtUtc: _startAtUtc,
            endAtUtc: _endAtUtc,
            isHolidayOrPeak: _isHolidayOrPeak,
          ),
    );
  }

  @override
  void dispose() {
    _proposedRateCtrl.dispose();
    _counterRateCtrl.dispose();
    _noteCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final activeRole = ref.watch(sessionProvider).activeRole;
    final key = (bookingId: widget.bookingId, activeRole: activeRole);
    final state = ref.watch(offerControllerProvider(key));
    final controller = ref.read(offerControllerProvider(key).notifier);
    final eligibility = state.eligibility;
    final minDays = state.policy?.minRentalDays ?? 4;
    final isAllowed = eligibility?.isAllowed ?? true;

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
            'Đề xuất giá dài ngày · ${widget.bookingId}',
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
          key: const Key('offer_screen_scroll'),
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
          children: <Widget>[
            DrivoTrustNoticeBanner(
              key: const Key('offer_guardrails_banner'),
              tone: isAllowed
                  ? DrivoNoticeTone.emerald
                  : DrivoNoticeTone.danger,
              icon: isAllowed ? Icons.verified_outlined : Icons.block_outlined,
              title: isAllowed
                  ? 'Đủ điều kiện Make an Offer (>= $minDays ngày thường T2–T6)'
                  : 'Đề xuất giá đang bị khóa theo rào chắn',
              message:
                  eligibility?.reasonVi ??
                  'Áp dụng cho chuyến từ $minDays ngày trở lên trong khung Thứ 2 – Thứ 6, không áp dụng cuối tuần hoặc dịp Lễ, Tết.',
            ),
            if (state.statusBanner != null) ...<Widget>[
              const SizedBox(height: 10),
              DrivoTrustNoticeBanner(
                key: const Key('offer_status_banner'),
                tone: DrivoNoticeTone.info,
                icon: Icons.info_outline_rounded,
                title: 'Cập nhật thương lượng',
                message: state.statusBanner!,
              ),
            ],
            if (state.errorMessage != null) ...<Widget>[
              const SizedBox(height: 10),
              DrivoTrustNoticeBanner(
                key: const Key('offer_error_banner'),
                tone: DrivoNoticeTone.danger,
                title: 'Không thể gửi đề xuất giá',
                message: state.errorMessage!,
              ),
            ],
            const SizedBox(height: 12),
            if (state.offer == null && (eligibility?.isAllowed ?? false))
              DrivoSectionCard(
                key: const Key('offer_submit_form_card'),
                title: 'Gửi đề xuất giá cho ${widget.vehicleName}',
                icon: Icons.local_offer_outlined,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      children: <Widget>[
                        _OfferInfoPill(
                          icon: Icons.sell_outlined,
                          label:
                              'Giá niêm yết: ${widget.listedDailyRate.format()}/ngày',
                          backgroundColor: DrivoCheckoutTokens.iceTintBg,
                          foregroundColor: DrivoCheckoutTokens.electricTealDark,
                        ),
                        _OfferInfoPill(
                          icon: Icons.calendar_today_outlined,
                          label:
                              'Thời lượng: ${eligibility?.rentalDays ?? minDays} ngày thường',
                          backgroundColor: DrivoCheckoutTokens.emeraldBadgeBg,
                          foregroundColor: DrivoCheckoutTokens.emeraldDark,
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    TextField(
                      key: const Key('offer_proposed_rate_field'),
                      controller: _proposedRateCtrl,
                      keyboardType: TextInputType.number,
                      style: const TextStyle(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w700,
                        color: DrivoCheckoutTokens.deepNavy,
                      ),
                      decoration: DrivoCheckoutTokens.floatingInputDecoration(
                        labelText: 'Giá đề xuất mỗi ngày (VNĐ)',
                        hintText: 'Ví dụ: 950000',
                        prefixIcon: const Icon(
                          Icons.payments_outlined,
                          size: 18,
                          color: DrivoCheckoutTokens.electricTealDark,
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      key: const Key('offer_note_field'),
                      controller: _noteCtrl,
                      maxLines: 2,
                      style: const TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w500,
                        color: DrivoCheckoutTokens.bodyDark,
                      ),
                      decoration: DrivoCheckoutTokens.floatingInputDecoration(
                        labelText: 'Ghi chú lịch trình (không nhập SĐT)',
                        hintText: 'Lịch trình dự kiến Thứ 2 – Thứ 6...',
                      ),
                    ),
                    const SizedBox(height: 14),
                    DrivoGradientPillButton(
                      buttonKey: const Key('offer_submit_button'),
                      icon: Icons.send_outlined,
                      height: 48,
                      label: 'Gửi thẻ đề xuất vào Chat',
                      onPressed: state.isBusy
                          ? null
                          : () {
                              final rate =
                                  int.tryParse(_proposedRateCtrl.text.trim()) ??
                                  0;
                              unawaited(
                                controller.submitOffer(
                                  vehicleId: widget.vehicleId,
                                  vehicleName: widget.vehicleName,
                                  startAtUtc: _startAtUtc,
                                  endAtUtc: _endAtUtc,
                                  isHolidayOrPeak: _isHolidayOrPeak,
                                  listedDailyRate: widget.listedDailyRate,
                                  proposedDailyRate: Money.vnd(rate),
                                  noteVi: _noteCtrl.text,
                                ),
                              );
                            },
                    ),
                  ],
                ),
              ),
            if (state.offer != null) ...<Widget>[
              // Bao bọc OfferChatCard nguyên vẹn (được khóa bởi Alchemist Golden Test)
              // trong khung thẻ chuẩn nhận diện DRIVO.
              DecoratedBox(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(16),
                  boxShadow: const <BoxShadow>[
                    BoxShadow(
                      color: Color(0x0D0F2336),
                      blurRadius: 12,
                      offset: Offset(0, 4),
                    ),
                  ],
                ),
                child: Theme(
                  data: theme.copyWith(
                    cardTheme: CardThemeData(
                      color: DrivoCheckoutTokens.surfaceWhite,
                      surfaceTintColor: Colors.transparent,
                      elevation: 0,
                      margin: EdgeInsets.zero,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                        side: const BorderSide(
                          color: DrivoCheckoutTokens.cardBorder,
                        ),
                      ),
                    ),
                  ),
                  child: OfferChatCard(
                    offer: state.offer!,
                    viewerRole: activeRole,
                    isBusy: state.isBusy,
                    onAcceptWithBiometric: () =>
                        unawaited(controller.acceptOfferWithBiometric()),
                    onCounter: () {
                      final rate =
                          int.tryParse(_counterRateCtrl.text.trim()) ??
                          (state.offer!.proposedDailyRate.amount + 50000);
                      unawaited(
                        controller.counterOffer(
                          counterDailyRate: Money.vnd(rate),
                          noteVi:
                              'Đề xuất mức giá cân bằng cho chuyến dài ngày.',
                        ),
                      );
                    },
                    onReject: () => unawaited(controller.rejectOffer()),
                  ),
                ),
              ),
              if (!state.offer!.status.isTerminal &&
                  activeRole == UserRole.owner &&
                  state.offer!.status == OfferStatus.offerSent) ...<Widget>[
                const SizedBox(height: 12),
                DrivoSectionCard(
                  key: const Key('offer_owner_counter_card'),
                  title: 'Đề xuất lại mức giá (Chủ xe)',
                  subtitle: 'Nhập đơn giá cân bằng trước khi nhấn Đề xuất lại trên thẻ chat',
                  icon: Icons.swap_horiz_rounded,
                  child: TextField(
                    key: const Key('offer_counter_rate_field'),
                    controller: _counterRateCtrl,
                    keyboardType: TextInputType.number,
                    style: const TextStyle(
                      fontSize: 14.5,
                      fontWeight: FontWeight.w700,
                      color: DrivoCheckoutTokens.deepNavy,
                    ),
                    decoration: DrivoCheckoutTokens.floatingInputDecoration(
                      labelText: 'Mức giá chủ xe đề xuất lại (VNĐ/ngày)',
                      hintText: 'Ví dụ: 1020000',
                      prefixIcon: const Icon(
                        Icons.edit_note_rounded,
                        size: 18,
                        color: DrivoCheckoutTokens.electricTealDark,
                      ),
                    ),
                  ),
                ),
              ],
            ],
          ],
        ),
      ),
    );
  }
}

class _OfferInfoPill extends StatelessWidget {
  const _OfferInfoPill({
    required this.icon,
    required this.label,
    required this.backgroundColor,
    required this.foregroundColor,
  });

  final IconData icon;
  final String label;
  final Color backgroundColor;
  final Color foregroundColor;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: backgroundColor,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Icon(icon, size: 14, color: foregroundColor),
          const SizedBox(width: 5),
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 11.8,
                fontWeight: FontWeight.w700,
                color: foregroundColor,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
