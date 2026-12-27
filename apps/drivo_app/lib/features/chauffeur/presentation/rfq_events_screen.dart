import 'package:drivo_design_system/drivo_design_system.dart';
import 'package:drivo_l10n/drivo_l10n.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../owner/dashboard/presentation/widgets/owner_shared_widgets.dart';
import '../application/chauffeur_controller.dart';
import '../domain/chauffeur_entities.dart';

/// Màn hình Gửi Yêu cầu Báo giá (RFQ) đa điểm / Cưới hỏi / Sự kiện (`/r/rfq` — WS 3).
///
/// Cho phép khách gửi lịch trình đa điểm -> so sánh các báo giá trọn gói All-in từ đối tác
/// biển vàng kèm đồng hồ đếm ngược TTL -> chọn 1 báo giá để chuyển đổi sang đơn TGTT.
class RfqEventsScreen extends ConsumerStatefulWidget {
  const RfqEventsScreen({super.key});

  @override
  ConsumerState<RfqEventsScreen> createState() => _RfqEventsScreenState();
}

class _RfqEventsScreenState extends ConsumerState<RfqEventsScreen> {
  final TextEditingController _titleCtrl = TextEditingController();
  final TextEditingController _stopsCtrl = TextEditingController(
    text: 'Sân bay Tân Sơn Nhất; Khách sạn Rex Q.1; Khu đô thị Sala',
  );
  final TextEditingController _passengersCtrl = TextEditingController(
    text: '6',
  );
  final TextEditingController _fleetCountCtrl = TextEditingController(
    text: '1',
  );
  final TextEditingController _datesCtrl = TextEditingController();
  final TextEditingController _notesCtrl = TextEditingController();

  RfqEventType _eventType = RfqEventType.corporateEvent;
  String _cityCode = 'SGN';
  int _seatClass = 7;
  int _daysOffset = 3;

  @override
  void initState() {
    super.initState();
    _syncDatesField();
  }

  void _syncDatesField() {
    final start = DateTime.now().toUtc().add(Duration(days: _daysOffset));
    final end = start.add(const Duration(hours: 8));
    _datesCtrl.text =
        '${formatVietnamDate(start)} (8h · ${formatVietnamDateTime(end).split(' ').last})';
  }

  @override
  void dispose() {
    _titleCtrl.dispose();
    _stopsCtrl.dispose();
    _passengersCtrl.dispose();
    _fleetCountCtrl.dispose();
    _datesCtrl.dispose();
    _notesCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = DrivoL10n.of(context);
    final state = ref.watch(rfqEventsControllerProvider);
    final controller = ref.read(rfqEventsControllerProvider.notifier);
    final nowUtc = DateTime.now().toUtc();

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
          title: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Text(
                l10n.rfqEventsServiceTitle,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                  color: DrivoCheckoutTokens.deepNavy,
                  height: 1.15,
                ),
              ),
              const Text(
                'Đội xe sự kiện & đa chặng biển vàng · Báo giá All-in',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w500,
                  color: DrivoCheckoutTokens.mutedGray,
                  height: 1.25,
                ),
              ),
            ],
          ),
        ),
        body: !state.featureEnabled
            ? const Center(
                child: Padding(
                  padding: EdgeInsets.all(24),
                  child: DrivoEmptyStateCard(
                    icon: Icons.event_busy_outlined,
                    title: 'Tính năng RFQ sự kiện đang tạm tắt',
                    message: 'Tính năng RFQ đa điểm / sự kiện đang tắt bởi flag_v20_rfq_events.',
                  ),
                ),
              )
            : ListView(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
                children: <Widget>[
                  const DrivoTrustNoticeBanner(
                    key: Key('rfq_nd158_compliance_banner'),
                    tone: DrivoNoticeTone.emerald,
                    icon: Icons.verified_user_rounded,
                    title:
                        'Đội xe Sự kiện & Doanh nghiệp Biển vàng (NĐ 158/2024)',
                    message:
                        'Báo giá trọn gói All-in từ đơn vị KDVT có GPKD & phù hiệu xe hợp đồng còn hạn. '
                        'Thanh toán đối soát TGTT, hỗ trợ xuất hóa đơn VAT doanh nghiệp minh bạch.',
                  ),
                  const SizedBox(height: 12),
                  if (state.errorMessage != null) ...<Widget>[
                    DrivoTrustNoticeBanner(
                      tone: DrivoNoticeTone.danger,
                      title: 'Không thể xử lý yêu cầu RFQ',
                      message: state.errorMessage,
                    ),
                    const SizedBox(height: 12),
                  ],
                  if (state.feedbackMessage != null) ...<Widget>[
                    DrivoTrustNoticeBanner(
                      tone: DrivoNoticeTone.emerald,
                      icon: Icons.check_circle_rounded,
                      title: 'Cập nhật yêu cầu báo giá',
                      message: state.feedbackMessage,
                    ),
                    const SizedBox(height: 12),
                  ],
                  DrivoSectionCard(
                    title: '1. Tạo Yêu cầu Báo giá (RFQ Biển vàng)',
                    subtitle: 'Chọn loại sự kiện, khu vực, số xe & lịch trình đa điểm',
                    icon: Icons.request_quote_rounded,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        const Text(
                          'Loại hành trình / sự kiện',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: DrivoCheckoutTokens.bodySlate,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Wrap(
                          spacing: 6,
                          runSpacing: 6,
                          children: RfqEventType.values
                              .map(
                                (type) => _RfqFilterChip(
                                  chipKey: Key('rfq_type_${type.apiValue}'),
                                  label: type.labelVi,
                                  selected: _eventType == type,
                                  onSelected: () =>
                                      setState(() => _eventType = type),
                                ),
                              )
                              .toList(growable: false),
                        ),
                        const SizedBox(height: 10),
                        const Text(
                          'Khu vực phục vụ (5 vùng trọng điểm)',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: DrivoCheckoutTokens.bodySlate,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Wrap(
                          spacing: 6,
                          runSpacing: 6,
                          children: state.policy.supportedCityCodes
                              .map(
                                (city) => _RfqFilterChip(
                                  label: city,
                                  selected: _cityCode == city,
                                  onSelected: () =>
                                      setState(() => _cityCode = city),
                                ),
                              )
                              .toList(growable: false),
                        ),
                        const SizedBox(height: 12),
                        TextField(
                          key: const Key('rfq_title_field'),
                          controller: _titleCtrl,
                          decoration:
                              DrivoCheckoutTokens.floatingInputDecoration(
                                labelText: 'Tiêu đề sự kiện / hành trình',
                                hintText: 'VD: Đoàn hội thảo đối tác Quận 1',
                                prefixIcon: const Icon(
                                  Icons.event_note_rounded,
                                  size: 18,
                                  color: DrivoCheckoutTokens.electricTealDark,
                                ),
                              ),
                        ),
                        const SizedBox(height: 10),
                        TextField(
                          key: const Key('rfq_stops_field'),
                          controller: _stopsCtrl,
                          decoration:
                              DrivoCheckoutTokens.floatingInputDecoration(
                                labelText:
                                    'Các điểm dừng (phân tách bằng dấu ;)',
                                prefixIcon: const Icon(
                                  Icons.route_rounded,
                                  size: 18,
                                  color: DrivoCheckoutTokens.electricTealDark,
                                ),
                              ),
                        ),
                        const SizedBox(height: 10),
                        Row(
                          children: <Widget>[
                            Expanded(
                              flex: 2,
                              child: TextField(
                                key: const Key('rfq_passengers_field'),
                                controller: _passengersCtrl,
                                keyboardType: TextInputType.number,
                                decoration:
                                    DrivoCheckoutTokens.floatingInputDecoration(
                                      labelText: 'Số hành khách',
                                    ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              flex: 3,
                              child: DropdownButtonFormField<int>(
                                initialValue: _seatClass,
                                isExpanded: true,
                                decoration:
                                    DrivoCheckoutTokens.floatingInputDecoration(
                                      labelText: 'Loại ô tô',
                                    ),
                                items: const <int>[5, 7, 16, 29]
                                    .map(
                                      (seats) => DropdownMenuItem<int>(
                                        value: seats,
                                        child: Text(
                                          '$seats chỗ (Biển vàng)',
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                      ),
                                    )
                                    .toList(growable: false),
                                onChanged: (v) {
                                  if (v != null) {
                                    setState(() => _seatClass = v);
                                  }
                                },
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        Row(
                          children: <Widget>[
                            Expanded(
                              flex: 2,
                              child: TextField(
                                key: const Key('rfq_fleet_count_field'),
                                controller: _fleetCountCtrl,
                                keyboardType: TextInputType.number,
                                decoration:
                                    DrivoCheckoutTokens.floatingInputDecoration(
                                      labelText: 'Số lượng xe',
                                    ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              flex: 3,
                              child: TextField(
                                key: const Key('rfq_event_dates_field'),
                                controller: _datesCtrl,
                                readOnly: true,
                                decoration:
                                    DrivoCheckoutTokens.floatingInputDecoration(
                                      labelText: 'Ngày & khung giờ sự kiện',
                                      suffixIcon: IconButton(
                                        tooltip:
                                            'Đổi ngày sự kiện (+3/+7/+14 ngày)',
                                        onPressed: () {
                                          setState(() {
                                            _daysOffset = _daysOffset == 3
                                                ? 7
                                                : _daysOffset == 7
                                                ? 14
                                                : 3;
                                            _syncDatesField();
                                          });
                                        },
                                        icon: const Icon(
                                          Icons.calendar_month_rounded,
                                          size: 18,
                                          color: DrivoCheckoutTokens
                                              .electricTealDark,
                                        ),
                                      ),
                                    ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        TextField(
                          controller: _notesCtrl,
                          decoration:
                              DrivoCheckoutTokens.floatingInputDecoration(
                                labelText:
                                    'Ghi chú (hóa đơn VAT, trang trí, ...)',
                                prefixIcon: const Icon(
                                  Icons.notes_rounded,
                                  size: 18,
                                  color: DrivoCheckoutTokens.electricTealDark,
                                ),
                              ),
                        ),
                        const SizedBox(height: 14),
                        DrivoGradientPillButton(
                          buttonKey: const Key('rfq_submit_btn'),
                          icon: Icons.send_outlined,
                          label: state.isSubmitting
                              ? 'Đang gửi yêu cầu RFQ...'
                              : 'Gửi RFQ tới Đối tác Biển vàng',
                          onPressed: state.isSubmitting
                              ? null
                              : () async {
                                  final stops = _stopsCtrl.text
                                      .split(';')
                                      .map((s) => s.trim())
                                      .where((s) => s.isNotEmpty)
                                      .toList(growable: false);
                                  final start = nowUtc.add(
                                    Duration(days: _daysOffset),
                                  );
                                  final fleetCount =
                                      int.tryParse(
                                        _fleetCountCtrl.text.trim(),
                                      ) ??
                                      1;
                                  final baseNotes = _notesCtrl.text.trim();
                                  final combinedNotes = fleetCount > 1
                                      ? (baseNotes.isEmpty
                                            ? 'Đội xe $fleetCount chiếc'
                                            : 'Đội xe $fleetCount chiếc · $baseNotes')
                                      : baseNotes;
                                  await controller.submitRfq(
                                    eventType: _eventType,
                                    title: _titleCtrl.text,
                                    cityCode: _cityCode,
                                    stops: stops,
                                    eventStartAtUtc: start,
                                    eventEndAtUtc: start.add(
                                      const Duration(hours: 8),
                                    ),
                                    passengerCount:
                                        int.tryParse(
                                          _passengersCtrl.text.trim(),
                                        ) ??
                                        1,
                                    requestedSeatClass: _seatClass,
                                    notes: combinedNotes,
                                  );
                                },
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 18),
                  Row(
                    children: <Widget>[
                      Expanded(
                        child: Text(
                          '2. So sánh báo giá All-in cạnh tranh (${state.requests.length})',
                          style: const TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w800,
                            color: DrivoCheckoutTokens.deepNavy,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  if (state.isLoading)
                    const Center(
                      child: Padding(
                        padding: EdgeInsets.all(20),
                        child: CircularProgressIndicator(
                          color: DrivoCheckoutTokens.electricTeal,
                        ),
                      ),
                    )
                  else if (state.requests.isEmpty)
                    const DrivoEmptyStateCard(
                      icon: Icons.inbox_outlined,
                      title: 'Chưa có yêu cầu báo giá nào',
                      message: 'Gửi lịch trình sự kiện ở trên để nhận báo giá trọn gói All-in từ các đối tác biển vàng.',
                    )
                  else
                    ...state.requests.map(
                      (rfq) => Padding(
                        padding: const EdgeInsets.only(bottom: 12),
                        child: _RfqQuoteListCard(
                          rfq: rfq,
                          nowUtc: nowUtc,
                          isSubmitting: state.isSubmitting,
                          onSelectBid: (bidId) =>
                              controller.selectBidToConvertTgtt(
                                rfqId: rfq.id,
                                bidId: bidId,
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

class _RfqFilterChip extends StatelessWidget {
  const _RfqFilterChip({
    required this.label,
    required this.selected,
    required this.onSelected,
    this.chipKey,
  });

  final Key? chipKey;
  final String label;
  final bool selected;
  final VoidCallback onSelected;

  @override
  Widget build(BuildContext context) {
    return ChoiceChip(
      key: chipKey,
      selected: selected,
      showCheckmark: false,
      selectedColor: DrivoCheckoutTokens.iceTintBg,
      backgroundColor: DrivoCheckoutTokens.surfaceMuted,
      side: BorderSide(
        color: selected
            ? DrivoCheckoutTokens.electricTeal
            : DrivoCheckoutTokens.cardBorder,
        width: selected ? 1.4 : 1.0,
      ),
      shape: const StadiumBorder(),
      label: Text(
        label,
        style: TextStyle(
          fontSize: 12.2,
          fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
          color: selected
              ? DrivoCheckoutTokens.electricTealDark
              : DrivoCheckoutTokens.bodyDark,
        ),
      ),
      onSelected: (_) => onSelected(),
    );
  }
}

class _RfqQuoteListCard extends StatelessWidget {
  const _RfqQuoteListCard({
    required this.rfq,
    required this.nowUtc,
    required this.isSubmitting,
    required this.onSelectBid,
  });

  final RfqRequest rfq;
  final DateTime nowUtc;
  final bool isSubmitting;
  final ValueChanged<String> onSelectBid;

  @override
  Widget build(BuildContext context) {
    final bool isAwarded = rfq.status == RfqStatus.bidAwarded;

    return DrivoSectionCard(
      key: Key('rfq_card_${rfq.id}'),
      title: rfq.title,
      subtitle:
          '${rfq.cityCode} · ${rfq.requestedSeatClass} chỗ · ${rfq.passengerCount} hành khách · ${formatVietnamDate(rfq.eventStartAtUtc)}',
      icon: Icons.groups_2_rounded,
      trailing: DrivoTripStatusPill(
        label: rfq.status.labelVi,
        tone: isAwarded ? DrivoNoticeTone.emerald : DrivoNoticeTone.info,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: <Widget>[
              DrivoTripStatusPill(
                label: rfq.eventType.labelVi,
                tone: DrivoNoticeTone.info,
              ),
              DrivoTripStatusPill(
                label: '${rfq.bids.length} báo giá Biển vàng',
                tone: DrivoNoticeTone.emerald,
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            'Điểm dừng (${rfq.stops.length}): ${rfq.stops.join(' → ')}',
            style: const TextStyle(
              fontSize: 12.2,
              color: DrivoCheckoutTokens.bodySlate,
              height: 1.35,
            ),
          ),
          if (rfq.convertedBookingCode != null) ...<Widget>[
            const SizedBox(height: 8),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              decoration: BoxDecoration(
                color: DrivoCheckoutTokens.emeraldSoftBg,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(
                  color: DrivoCheckoutTokens.emeraldSoftBorder,
                ),
              ),
              child: Text(
                'Mã đơn TGTT đã chuyển đổi: ${rfq.convertedBookingCode}',
                key: Key('rfq_converted_${rfq.id}'),
                style: const TextStyle(
                  fontSize: 12.5,
                  color: DrivoCheckoutTokens.emeraldDark,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ],
          const Divider(height: 18, color: DrivoCheckoutTokens.cardBorder),
          ...rfq.bids.map((bid) {
            final remMin = bid.remainingTtl(nowUtc).inMinutes;
            final expired = bid.isExpiredAt(nowUtc);
            return Container(
              margin: const EdgeInsets.only(bottom: 8),
              padding: const EdgeInsets.all(11),
              decoration: BoxDecoration(
                color: bid.selected
                    ? DrivoCheckoutTokens.emeraldSoftBg
                    : DrivoCheckoutTokens.surfaceMuted,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: bid.selected
                      ? DrivoCheckoutTokens.emeraldSoftBorder
                      : DrivoCheckoutTokens.cardBorder,
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: <Widget>[
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 7,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xFFFFD54F),
                          borderRadius: BorderRadius.circular(5),
                          border: Border.all(
                            color: const Color(0xFF1A1A1A),
                            width: 1.1,
                          ),
                        ),
                        child: Text(
                          bid.vehicle.licensePlate,
                          style: const TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w800,
                            color: Color(0xFF1A1A1A),
                          ),
                        ),
                      ),
                      Text(
                        bid.vehicle.enterprise.companyName,
                        style: const TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                          color: DrivoCheckoutTokens.deepNavy,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(
                    '${bid.allInQuote.format()} All-in',
                    style: const TextStyle(
                      fontSize: 15,
                      color: DrivoCheckoutTokens.electricTealDark,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    bid.inclusionsSummaryVi,
                    style: const TextStyle(
                      fontSize: 12,
                      color: DrivoCheckoutTokens.bodySlate,
                      height: 1.35,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: <Widget>[
                      DrivoTripStatusPill(
                        label: expired
                            ? 'Hết hạn TTL'
                            : 'Hiệu lực còn: $remMin phút',
                        tone: expired
                            ? DrivoNoticeTone.danger
                            : DrivoNoticeTone.info,
                        icon: Icons.timer_outlined,
                      ),
                      if (rfq.status == RfqStatus.openForBids && !expired)
                        FilledButton.tonal(
                          key: Key('select_rfq_bid_${bid.id}'),
                          style: FilledButton.styleFrom(
                            backgroundColor: DrivoCheckoutTokens.iceTintBg,
                            foregroundColor:
                                DrivoCheckoutTokens.electricTealDark,
                            shape: const StadiumBorder(),
                            side: const BorderSide(
                              color: DrivoCheckoutTokens.electricTeal,
                            ),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 8,
                            ),
                            textStyle: const TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          onPressed: isSubmitting
                              ? null
                              : () => onSelectBid(bid.id),
                          child: const Text('Chọn báo giá → Đặt TGTT'),
                        )
                      else if (bid.selected)
                        const DrivoTripStatusPill(
                          label: 'Đã chốt báo giá',
                          tone: DrivoNoticeTone.emerald,
                          icon: Icons.check_circle_rounded,
                        ),
                    ],
                  ),
                ],
              ),
            );
          }),
        ],
      ),
    );
  }
}
