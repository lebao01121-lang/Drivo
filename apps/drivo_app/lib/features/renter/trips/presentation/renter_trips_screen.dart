import 'package:drivo_core/drivo_core.dart';
import 'package:drivo_design_system/drivo_design_system.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../application/renter_trips_notifier.dart';
import '../domain/renter_trips_entities.dart';
import 'widgets/trip_visual_helpers.dart';

enum _TripsFilterTab { all, active, completed }

/// Màn hình Chuyến đi của Khách thuê (`/r/trips`):
/// Hiển thị danh sách chuyến chuẩn nhận diện DRIVO, mở tổng quan 12 trạng thái
/// (`TripDetailScreen` tại `/trips/:bookingId`) và giữ đầy đủ lối tắt nhanh
/// tới thanh toán TGTT, bàn giao 16+ điểm, chìa khóa số/hộp khóa, chat, SOS,
/// khiếu nại 24h, đánh giá ẩn 7 ngày và đối soát pin EV.
class RenterTripsScreen extends ConsumerStatefulWidget {
  const RenterTripsScreen({super.key});

  @override
  ConsumerState<RenterTripsScreen> createState() => _RenterTripsScreenState();
}

class _RenterTripsScreenState extends ConsumerState<RenterTripsScreen> {
  _TripsFilterTab _selectedTab = _TripsFilterTab.all;

  @override
  Widget build(BuildContext context) {
    final trips = ref.watch(renterTripsNotifierProvider);
    final activeCount = trips
        .where((t) => isTripActiveStatus(t.statusApiValue))
        .length;
    final completedCount = trips
        .where((t) => isTripCompletedStatus(t.statusApiValue))
        .length;

    final filteredTrips = switch (_selectedTab) {
      _TripsFilterTab.all => trips,
      _TripsFilterTab.active =>
        trips.where((t) => isTripActiveStatus(t.statusApiValue)).toList(),
      _TripsFilterTab.completed =>
        trips.where((t) => isTripCompletedStatus(t.statusApiValue)).toList(),
    };

    return ColoredBox(
      color: DrivoCheckoutTokens.surfaceWhite,
      child: ListView(
        key: const Key('renter_trips_scroll_list'),
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
        children: <Widget>[
          _buildHeaderStrip(
            totalCount: trips.length,
            activeCount: activeCount,
            completedCount: completedCount,
          ),
          const SizedBox(height: 14),
          if (filteredTrips.isEmpty)
            _buildEmptyStateCard()
          else
            for (final trip in filteredTrips)
              Padding(
                padding: const EdgeInsets.only(bottom: 14),
                child: _RenterTripCard(trip: trip),
              ),
        ],
      ),
    );
  }

  Widget _buildHeaderStrip({
    required int totalCount,
    required int activeCount,
    required int completedCount,
  }) {
    return DecoratedBox(
      key: const Key('renter_trips_header_strip'),
      decoration: BoxDecoration(
        gradient: DrivoCheckoutTokens.iceHeaderGradient,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: DrivoCheckoutTokens.cardBorder),
      ),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Row(
              children: <Widget>[
                const Expanded(
                  child: Text(
                    'Chuyến đi của tôi',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w800,
                      color: DrivoCheckoutTokens.deepNavy,
                      height: 1.2,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                DrivoTripStatusPill(
                  key: const Key('renter_trips_count_pill'),
                  label: '$totalCount chuyến',
                  tone: DrivoNoticeTone.info,
                  icon: Icons.directions_car_outlined,
                ),
              ],
            ),
            const SizedBox(height: 6),
            const Text(
              'Theo dõi vòng đời 12 trạng thái, thanh toán TGTT 2 nhịp, bàn giao 16+ điểm offline, hỗ trợ SOS 24/7 và đánh giá ẩn 7 ngày.',
              style: TextStyle(
                fontSize: 12.2,
                fontWeight: FontWeight.w500,
                color: DrivoCheckoutTokens.bodySlate,
                height: 1.35,
              ),
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: <Widget>[
                _FilterPill(
                  key: const Key('trips_filter_all'),
                  label: 'Tất cả ($totalCount)',
                  selected: _selectedTab == _TripsFilterTab.all,
                  onTap: () =>
                      setState(() => _selectedTab = _TripsFilterTab.all),
                ),
                _FilterPill(
                  key: const Key('trips_filter_active'),
                  label: 'Đang hoạt động ($activeCount)',
                  selected: _selectedTab == _TripsFilterTab.active,
                  onTap: () =>
                      setState(() => _selectedTab = _TripsFilterTab.active),
                ),
                _FilterPill(
                  key: const Key('trips_filter_completed'),
                  label: 'Hoàn tất ($completedCount)',
                  selected: _selectedTab == _TripsFilterTab.completed,
                  onTap: () =>
                      setState(() => _selectedTab = _TripsFilterTab.completed),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildEmptyStateCard() {
    return DrivoSectionCard(
      key: const Key('renter_trips_empty_state'),
      child: Column(
        children: <Widget>[
          Container(
            width: 48,
            height: 48,
            decoration: const BoxDecoration(
              color: DrivoCheckoutTokens.iceTintBg,
              shape: BoxShape.circle,
            ),
            alignment: Alignment.center,
            child: const Icon(
              Icons.directions_car_outlined,
              color: DrivoCheckoutTokens.electricTealDark,
              size: 24,
            ),
          ),
          const SizedBox(height: 10),
          const Text(
            'Chưa có chuyến đi trong bộ lọc này',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 14.5,
              fontWeight: FontWeight.w800,
              color: DrivoCheckoutTokens.deepNavy,
            ),
          ),
          const SizedBox(height: 4),
          const Text(
            'Chuyển về danh sách tất cả chuyến để theo dõi tiến độ bàn giao và thanh toán.',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 12.2,
              color: DrivoCheckoutTokens.bodySlate,
              height: 1.35,
            ),
          ),
          if (_selectedTab != _TripsFilterTab.all) ...<Widget>[
            const SizedBox(height: 12),
            OutlinedButton(
              onPressed: () =>
                  setState(() => _selectedTab = _TripsFilterTab.all),
              style: OutlinedButton.styleFrom(
                foregroundColor: DrivoCheckoutTokens.deepNavy,
                side: const BorderSide(color: DrivoCheckoutTokens.electricTeal),
                shape: const StadiumBorder(),
              ),
              child: const Text('Xem tất cả chuyến đi'),
            ),
          ],
        ],
      ),
    );
  }
}

class _FilterPill extends StatelessWidget {
  const _FilterPill({
    required this.label,
    required this.selected,
    required this.onTap,
    super.key,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: selected
          ? DrivoCheckoutTokens.iceTintBg
          : DrivoCheckoutTokens.surfaceWhite,
      shape: StadiumBorder(
        side: BorderSide(
          color: selected
              ? DrivoCheckoutTokens.electricTeal
              : DrivoCheckoutTokens.outlineBorder,
          width: selected ? 1.4 : 1.0,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
          child: Text(
            label,
            style: TextStyle(
              fontSize: 12,
              fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
              color: selected
                  ? DrivoCheckoutTokens.deepNavy
                  : DrivoCheckoutTokens.bodySlate,
              height: 1.15,
            ),
          ),
        ),
      ),
    );
  }
}

class _RenterTripCard extends StatelessWidget {
  const _RenterTripCard({required this.trip});

  final RenterTripItem trip;

  @override
  Widget build(BuildContext context) {
    final statusMeta = resolveTripStatusMeta(trip.statusApiValue);
    final carKind = resolveTripCarKind(
      vehicleId: trip.vehicleId,
      vehicleTitle: trip.vehicleTitle,
      isEvVehicle: trip.isEvVehicle,
    );
    final scheduleText = formatTripScheduleVi(trip.startAtUtc, trip.endAtUtc);

    return DrivoSectionCard(
      key: Key('renter_trip_card_${trip.bookingId}'),
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          // Vùng tiêu đề có thể chạm để mở TripDetailScreen (/trips/:bookingId)
          InkWell(
            key: Key('renter_trip_header_${trip.bookingId}'),
            borderRadius: BorderRadius.circular(12),
            onTap: () => context.push('/trips/${trip.bookingId}'),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                DrivoVehicleGalleryArtwork(
                  carKind: carKind,
                  angle: DrivoVehicleGalleryAngle.frontThreeQuarter,
                  width: 92,
                  height: 66,
                  borderRadius: BorderRadius.circular(12),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Expanded(
                            child: Text(
                              trip.vehicleTitle,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 14.5,
                                fontWeight: FontWeight.w800,
                                color: DrivoCheckoutTokens.deepNavy,
                                height: 1.25,
                              ),
                            ),
                          ),
                          const SizedBox(width: 4),
                          const Icon(
                            Icons.chevron_right_rounded,
                            size: 20,
                            color: DrivoCheckoutTokens.mutedGray,
                          ),
                        ],
                      ),
                      const SizedBox(height: 5),
                      Wrap(
                        spacing: 6,
                        runSpacing: 5,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: <Widget>[
                          DrivoTripStatusPill(
                            label: statusMeta.labelVi,
                            tone: statusMeta.tone,
                            icon: statusMeta.icon,
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: DrivoCheckoutTokens.surfaceMuted,
                              borderRadius: BorderRadius.circular(999),
                              border: Border.all(
                                color: DrivoCheckoutTokens.cardBorder,
                              ),
                            ),
                            child: Text(
                              '#${trip.bookingId}',
                              style: const TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                                color: DrivoCheckoutTokens.bodySlate,
                                height: 1.15,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          // Khối lịch trình & tổng quan tài chính VNĐ
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 9),
            decoration: BoxDecoration(
              color: DrivoCheckoutTokens.surfaceMuted,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: DrivoCheckoutTokens.cardBorder),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    const Icon(
                      Icons.calendar_today_outlined,
                      size: 14,
                      color: DrivoCheckoutTokens.electricTealDark,
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        scheduleText,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: DrivoCheckoutTokens.bodyDark,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 12,
                  runSpacing: 4,
                  children: <Widget>[
                    Text(
                      'Tổng All-in: ${Money.vnd(trip.totalCustomerVnd).format()}',
                      style: const TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w800,
                        color: DrivoCheckoutTokens.deepNavy,
                      ),
                    ),
                    Text(
                      'Cọc TGTT: ${Money.vnd(trip.securityDepositVnd).format()}',
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: DrivoCheckoutTokens.bodySlate,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          // Hàng hành động nổi bật: Chi tiết 12 bước & Thanh toán TGTT
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: <Widget>[
              DrivoGradientPillButton(
                buttonKey: Key('trip_btn_detail_${trip.bookingId}'),
                expand: false,
                height: 38,
                icon: Icons.timeline_rounded,
                label: 'Chi tiết 12 bước',
                onPressed: () => context.push('/trips/${trip.bookingId}'),
              ),
              FilledButton.tonalIcon(
                key: Key('trip_btn_payment_${trip.bookingId}'),
                onPressed: () =>
                    context.push('/trips/${trip.bookingId}/payment'),
                style: FilledButton.styleFrom(
                  backgroundColor: DrivoCheckoutTokens.iceTintBg,
                  foregroundColor: DrivoCheckoutTokens.deepNavy,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 8,
                  ),
                  minimumSize: const Size(0, 38),
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  shape: const StadiumBorder(
                    side: BorderSide(color: Color(0xFF99E2EE)),
                  ),
                  textStyle: const TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                icon: const Icon(
                  Icons.qr_code_2_rounded,
                  size: 16,
                  color: DrivoCheckoutTokens.electricTealDark,
                ),
                label: const Text('Thanh toán & HĐ'),
              ),
            ],
          ),
          const SizedBox(height: 10),
          // Nhóm nút thao tác nhanh giữ đầy đủ 100% key cho Patrol E2E
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: <Widget>[
              _TripActionPill(
                buttonKey: Key('trip_btn_guarantee_${trip.bookingId}'),
                icon: Icons.credit_score_outlined,
                label: 'Pre-auth / Cọc',
                onPressed: () =>
                    context.push('/trips/${trip.bookingId}/guarantee'),
              ),
              _TripActionPill(
                buttonKey: Key('trip_btn_keybox_${trip.bookingId}'),
                icon: Icons.vpn_key_outlined,
                label: 'PIN Hộp khóa',
                onPressed: () =>
                    context.push('/trips/${trip.bookingId}/keybox'),
              ),
              _TripActionPill(
                buttonKey: Key('trip_btn_digital_key_${trip.bookingId}'),
                icon: Icons.bluetooth_connected_rounded,
                label: 'Chìa khóa số',
                onPressed: () =>
                    context.push('/trips/${trip.bookingId}/digital-key'),
              ),
              _TripActionPill(
                buttonKey: Key('trip_btn_offer_${trip.bookingId}'),
                icon: Icons.handshake_outlined,
                label: 'Đề xuất giá',
                onPressed: () => context.push('/trips/${trip.bookingId}/offer'),
              ),
              _TripActionPill(
                buttonKey: Key('trip_btn_micro_claim_${trip.bookingId}'),
                icon: Icons.build_circle_outlined,
                label: 'Micro-Claim <2tr',
                onPressed: () =>
                    context.push('/trips/${trip.bookingId}/micro-claim'),
              ),
              _TripActionPill(
                buttonKey: Key('trip_btn_checkin_${trip.bookingId}'),
                icon: Icons.fact_check_outlined,
                label: 'Nhận xe 16+ điểm',
                onPressed: () =>
                    context.push('/trips/${trip.bookingId}/check-in'),
              ),
              _TripActionPill(
                buttonKey: Key('trip_btn_checkout_${trip.bookingId}'),
                icon: Icons.assignment_turned_in_outlined,
                label: 'Trả xe & Quyết toán',
                onPressed: () =>
                    context.push('/trips/${trip.bookingId}/check-out'),
              ),
              _TripActionPill(
                buttonKey: Key('trip_btn_chat_${trip.bookingId}'),
                icon: Icons.chat_outlined,
                label: 'Chat & Số ảo',
                onPressed: () => context.push('/trips/${trip.bookingId}/chat'),
              ),
              _TripActionPill(
                buttonKey: Key('trip_btn_sos_${trip.bookingId}'),
                icon: Icons.sos_outlined,
                label: 'SOS 24/7',
                isDanger: true,
                onPressed: () => context.push('/trips/${trip.bookingId}/sos'),
              ),
              _TripActionPill(
                buttonKey: Key('trip_btn_extend_${trip.bookingId}'),
                icon: Icons.more_time_outlined,
                label: 'Gia hạn',
                onPressed: () =>
                    context.push('/trips/${trip.bookingId}/extend'),
              ),
              _TripActionPill(
                buttonKey: Key('trip_btn_cancel_${trip.bookingId}'),
                icon: Icons.cancel_outlined,
                label: 'Hủy chuyến',
                onPressed: () =>
                    context.push('/trips/${trip.bookingId}/cancel'),
              ),
              _TripActionPill(
                buttonKey: Key('trip_btn_dispute_${trip.bookingId}'),
                icon: Icons.gavel_outlined,
                label: 'Khiếu nại 24h',
                onPressed: () =>
                    context.push('/trips/${trip.bookingId}/dispute'),
              ),
              _TripActionPill(
                buttonKey: Key('trip_btn_review_${trip.bookingId}'),
                icon: Icons.star_outline_rounded,
                label: 'Đánh giá ẩn',
                onPressed: () =>
                    context.push('/trips/${trip.bookingId}/review'),
              ),
              if (trip.isEvVehicle)
                _TripActionPill(
                  buttonKey: Key('trip_btn_ev_${trip.bookingId}'),
                  icon: Icons.electric_car_outlined,
                  label: 'Đối soát pin EV',
                  onPressed: () => context.push('/trips/${trip.bookingId}/ev'),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _TripActionPill extends StatelessWidget {
  const _TripActionPill({
    required this.buttonKey,
    required this.icon,
    required this.label,
    required this.onPressed,
    this.isDanger = false,
  });

  final Key buttonKey;
  final IconData icon;
  final String label;
  final VoidCallback onPressed;
  final bool isDanger;

  @override
  Widget build(BuildContext context) {
    final fg = isDanger
        ? DrivoCheckoutTokens.dangerRed
        : DrivoCheckoutTokens.deepNavy;
    final iconColor = isDanger
        ? DrivoCheckoutTokens.dangerRed
        : DrivoCheckoutTokens.electricTealDark;
    final bg = isDanger
        ? DrivoCheckoutTokens.dangerSoftBg
        : DrivoCheckoutTokens.surfaceWhite;
    final border = isDanger
        ? DrivoCheckoutTokens.dangerSoftBorder
        : DrivoCheckoutTokens.cardBorder;

    return OutlinedButton.icon(
      key: buttonKey,
      onPressed: onPressed,
      style: OutlinedButton.styleFrom(
        backgroundColor: bg,
        foregroundColor: fg,
        side: BorderSide(color: border),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
        minimumSize: const Size(0, 34),
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        shape: const StadiumBorder(),
        textStyle: const TextStyle(fontSize: 11.8, fontWeight: FontWeight.w600),
      ),
      icon: Icon(icon, size: 15, color: iconColor),
      label: Text(label),
    );
  }
}
