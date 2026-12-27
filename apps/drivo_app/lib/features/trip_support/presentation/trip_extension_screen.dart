import 'dart:async';

import 'package:drivo_core/drivo_core.dart';
import 'package:drivo_design_system/drivo_design_system.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../shared/domain/session_state.dart';
import '../application/trip_support_controller.dart';
import '../domain/entities/trip_support_entities.dart';

/// Màn hình Gia hạn chuyến (`BR-03`, Sprint 6):
/// Yêu cầu trước >= 2h -> kiểm lịch trống -> thanh toán bổ sung TGTT ->
/// gia hạn đồng bộ Bảo hiểm chuyến & sinh Phụ lục hợp đồng điện tử.
class TripExtensionScreen extends ConsumerStatefulWidget {
  const TripExtensionScreen({
    required this.bookingId,
    this.bookingStatusApi = 'IN_PROGRESS',
    this.dailyBaseRate = const Money.vnd(900000),
    super.key,
  });

  final String bookingId;
  final String bookingStatusApi;
  final Money dailyBaseRate;

  @override
  ConsumerState<TripExtensionScreen> createState() =>
      _TripExtensionScreenState();
}

final class _ExtensionDurationOption {
  const _ExtensionDurationOption({
    required this.code,
    required this.label,
    required this.duration,
  });

  final String code;
  final String label;
  final Duration duration;
}

class _TripExtensionScreenState extends ConsumerState<TripExtensionScreen> {
  static const List<_ExtensionDurationOption> _durationOptions =
      <_ExtensionDurationOption>[
        _ExtensionDurationOption(
          code: '2h',
          label: '+2h',
          duration: Duration(hours: 2),
        ),
        _ExtensionDurationOption(
          code: '6h',
          label: '+6h',
          duration: Duration(hours: 6),
        ),
        _ExtensionDurationOption(
          code: '1d',
          label: '+1 ngày',
          duration: Duration(days: 1),
        ),
        _ExtensionDurationOption(
          code: '2d',
          label: '+2 ngày',
          duration: Duration(days: 2),
        ),
        _ExtensionDurationOption(
          code: '3d',
          label: '+3 ngày',
          duration: Duration(days: 3),
        ),
      ];

  String _selectedDurationCode = '1d';
  final TextEditingController _noteCtrl = TextEditingController();

  _ExtensionDurationOption get _selectedOption => _durationOptions.firstWhere(
    (opt) => opt.code == _selectedDurationCode,
    orElse: () => _durationOptions[2],
  );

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
    _noteCtrl.dispose();
    super.dispose();
  }

  void _triggerPreview(TripSupportController controller) {
    final now = DateTime.now().toUtc();
    final currentEnd = now.add(const Duration(hours: 6));
    final requestedEnd = currentEnd.add(_selectedOption.duration);
    unawaited(
      controller.previewExtension(
        bookingStatusApi: widget.bookingStatusApi,
        currentEndAtUtc: currentEnd,
        requestedEndAtUtc: requestedEnd,
        dailyBaseRate: widget.dailyBaseRate,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final activeRole = ref.watch(sessionProvider).activeRole;
    final key = (bookingId: widget.bookingId, activeRole: activeRole);
    final state = ref.watch(tripSupportControllerProvider(key));
    final controller = ref.read(tripSupportControllerProvider(key).notifier);
    final quote = state.extensionQuote;
    final minNoticeHours = state.policy?.minExtensionNoticeHours ?? 2;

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
            'Gia hạn chuyến · ${widget.bookingId}',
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
                label: 'BR-03',
                tone: DrivoNoticeTone.info,
                icon: Icons.event_available_outlined,
              ),
            ),
          ],
        ),
        body: ListView(
          key: const Key('extension_screen_scroll'),
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
          children: <Widget>[
            DrivoTrustNoticeBanner(
              key: const Key('extension_policy_banner'),
              tone: DrivoNoticeTone.info,
              icon: Icons.schedule_rounded,
              title: 'Quy tắc Gia hạn chuyến (BR-03)',
              message:
                  'Yêu cầu gia hạn cần gửi trước giờ trả xe ít nhất $minNoticeHours giờ. '
                  'Hệ thống kiểm tra lịch trống (gồm khoảng đệm), tính phí bổ sung qua TGTT và đồng bộ gia hạn Bảo hiểm chuyến + Phụ lục điện tử.',
            ),
            const SizedBox(height: 14),
            DrivoSectionCard(
              title: 'Chọn thời lượng gia hạn thêm',
              subtitle:
                  'Đơn giá cơ bản tham chiếu: ${widget.dailyBaseRate.format()}/ngày',
              icon: Icons.more_time_rounded,
              trailing: _buildAvailabilityPill(quote),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: <Widget>[
                      for (final option in _durationOptions)
                        ChoiceChip(
                          key: Key('extension_duration_${option.code}'),
                          label: Text(option.label),
                          selected: _selectedDurationCode == option.code,
                          selectedColor: DrivoCheckoutTokens.iceTintBg,
                          backgroundColor: DrivoCheckoutTokens.surfaceMuted,
                          checkmarkColor: DrivoCheckoutTokens.electricTealDark,
                          side: BorderSide(
                            color: _selectedDurationCode == option.code
                                ? DrivoCheckoutTokens.electricTeal
                                : DrivoCheckoutTokens.cardBorder,
                            width: _selectedDurationCode == option.code
                                ? 1.4
                                : 1.0,
                          ),
                          shape: const StadiumBorder(),
                          labelStyle: TextStyle(
                            fontSize: 13,
                            fontWeight: _selectedDurationCode == option.code
                                ? FontWeight.w800
                                : FontWeight.w600,
                            color: _selectedDurationCode == option.code
                                ? DrivoCheckoutTokens.electricTealDark
                                : DrivoCheckoutTokens.deepNavy,
                          ),
                          onSelected: (_) {
                            setState(() {
                              _selectedDurationCode = option.code;
                            });
                          },
                        ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  TextField(
                    key: const Key('extension_note_field'),
                    controller: _noteCtrl,
                    maxLines: 2,
                    style: const TextStyle(
                      fontSize: 13.5,
                      color: DrivoCheckoutTokens.bodyDark,
                    ),
                    decoration: DrivoCheckoutTokens.floatingInputDecoration(
                      labelText: 'Ghi chú gia hạn gửi Chủ xe (tùy chọn)',
                      hintText: 'VD: Kéo dài lịch trình công tác, giữ nguyên điểm trả xe...',
                      prefixIcon: const Icon(
                        Icons.edit_note_rounded,
                        size: 18,
                        color: DrivoCheckoutTokens.electricTealDark,
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  if (quote == null)
                    DrivoGradientPillButton(
                      buttonKey: const Key('extension_preview_button'),
                      icon: Icons.event_available_outlined,
                      height: 48,
                      label: 'Kiểm tra lịch & Tính phí gia hạn',
                      onPressed: state.isBusy
                          ? null
                          : () => _triggerPreview(controller),
                    )
                  else
                    FilledButton.tonalIcon(
                      key: const Key('extension_preview_button'),
                      style: FilledButton.styleFrom(
                        backgroundColor: DrivoCheckoutTokens.iceTintBg,
                        foregroundColor: DrivoCheckoutTokens.electricTealDark,
                        elevation: 0,
                        minimumSize: const Size(double.infinity, 46),
                        shape: const StadiumBorder(
                          side: BorderSide(color: Color(0xFFBAE6FD)),
                        ),
                        textStyle: const TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      onPressed: state.isBusy
                          ? null
                          : () => _triggerPreview(controller),
                      icon: const Icon(Icons.refresh_rounded, size: 18),
                      label: const Text('Kiểm tra lại lịch & Cập nhật báo giá'),
                    ),
                ],
              ),
            ),
            if (state.errorMessage != null) ...<Widget>[
              const SizedBox(height: 12),
              DrivoTrustNoticeBanner(
                tone: DrivoNoticeTone.danger,
                title: 'Không thể kiểm tra gia hạn',
                message: state.errorMessage!,
              ),
            ],
            if (quote != null) ...<Widget>[
              const SizedBox(height: 14),
              _buildQuoteSummaryCard(quote, state, controller),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildAvailabilityPill(TripExtensionQuoteEntity? quote) {
    if (quote == null) {
      return const DrivoTripStatusPill(
        key: Key('extension_availability_pill'),
        label: 'Lịch realtime',
        tone: DrivoNoticeTone.info,
        icon: Icons.event_note_outlined,
      );
    }
    if (quote.eligible && quote.isCalendarAvailable) {
      return const DrivoTripStatusPill(
        key: Key('extension_availability_pill'),
        label: 'Lịch xe trống',
        tone: DrivoNoticeTone.emerald,
        icon: Icons.verified_outlined,
      );
    }
    return const DrivoTripStatusPill(
      key: Key('extension_availability_pill'),
      label: 'Lịch bận',
      tone: DrivoNoticeTone.danger,
      icon: Icons.block_outlined,
    );
  }

  Widget _buildQuoteSummaryCard(
    TripExtensionQuoteEntity quote,
    TripSupportUiState state,
    TripSupportController controller,
  ) {
    return DrivoSectionCard(
      key: const Key('extension_quote_card'),
      title: quote.eligible
          ? 'Lịch xe trống · Đủ điều kiện gia hạn'
          : 'Không thể gia hạn',
      subtitle: quote.eligible
          ? 'Tóm tắt chi phí minh bạch (VNĐ) qua trung gian thanh toán TGTT'
          : 'Xe không đủ điều kiện gia hạn khung giờ vừa chọn',
      icon: quote.eligible ? Icons.receipt_long_outlined : Icons.block_outlined,
      trailing: DrivoTripStatusPill(
        label: quote.eligible
            ? (quote.paymentConfirmedViaIpn ? 'Đã gia hạn' : 'Đủ điều kiện')
            : 'Từ chối',
        tone: quote.eligible ? DrivoNoticeTone.emerald : DrivoNoticeTone.danger,
      ),
      child: quote.ineligibilityReasonVi != null
          ? DrivoTrustNoticeBanner(
              tone: DrivoNoticeTone.danger,
              title: 'Lý do không thể gia hạn',
              message: quote.ineligibilityReasonVi!,
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                _kvRow(
                  'Tiền thuê bổ sung (${quote.extraDays} ngày)',
                  quote.extraRentalFee.format(),
                ),
                _kvRow('Phí dịch vụ sàn', quote.extraServiceFee.format()),
                _kvRow(
                  'Gia hạn Bảo hiểm chuyến đồng bộ',
                  quote.extraInsuranceFee.format(),
                ),
                const SizedBox(height: 10),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: DrivoCheckoutTokens.emeraldSoftBg,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: DrivoCheckoutTokens.emeraldSoftBorder,
                    ),
                  ),
                  child: Row(
                    children: <Widget>[
                      const Expanded(
                        child: Text(
                          'Tổng thanh toán bổ sung qua TGTT',
                          style: TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w800,
                            color: DrivoCheckoutTokens.deepNavy,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        quote.totalExtraPayment.format(),
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                          color: DrivoCheckoutTokens.emeraldDark,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 10),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    color: DrivoCheckoutTokens.surfaceMuted,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: DrivoCheckoutTokens.cardBorder),
                  ),
                  child: Row(
                    children: <Widget>[
                      const Icon(
                        Icons.description_outlined,
                        size: 16,
                        color: DrivoCheckoutTokens.electricTealDark,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'Phụ lục hợp đồng điện tử: ${quote.electronicAddendumCode}',
                          style: const TextStyle(
                            fontSize: 12.2,
                            fontWeight: FontWeight.w600,
                            color: DrivoCheckoutTokens.bodyDark,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                DrivoGradientPillButton(
                  buttonKey: const Key('extension_confirm_payment_button'),
                  icon: quote.paymentConfirmedViaIpn
                      ? Icons.verified_rounded
                      : Icons.payments_outlined,
                  height: 48,
                  label: quote.paymentConfirmedViaIpn
                      ? 'Đã gia hạn & đồng bộ Bảo hiểm'
                      : 'Thanh toán bổ sung TGTT & Ký phụ lục',
                  onPressed: state.isBusy || quote.paymentConfirmedViaIpn
                      ? null
                      : () => unawaited(controller.confirmExtensionPayment()),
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
