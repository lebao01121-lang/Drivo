import 'dart:async';

import 'package:drivo_design_system/drivo_design_system.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

enum _InboxFilter {
  all('Tất cả'),
  unread('Chưa đọc'),
  active('Đang diễn ra'),
  archived('Lưu trữ');

  const _InboxFilter(this.labelVi);
  final String labelVi;
}

@immutable
final class _ChatThreadPreview {
  const _ChatThreadPreview({
    required this.bookingId,
    required this.vehicleCode,
    required this.vehicleTitle,
    required this.counterpartyName,
    required this.lastMessage,
    required this.timestampLabel,
    required this.unreadCount,
    required this.statusLabel,
    required this.statusTone,
    required this.isActiveTrip,
    required this.carKind,
  });

  final String bookingId;
  final String vehicleCode;
  final String vehicleTitle;
  final String counterpartyName;
  final String lastMessage;
  final String timestampLabel;
  final int unreadCount;
  final String statusLabel;
  final DrivoNoticeTone statusTone;
  final bool isActiveTrip;
  final DrivoCarIllustrationKind carKind;

  _ChatThreadPreview copyWith({int? unreadCount}) {
    return _ChatThreadPreview(
      bookingId: bookingId,
      vehicleCode: vehicleCode,
      vehicleTitle: vehicleTitle,
      counterpartyName: counterpartyName,
      lastMessage: lastMessage,
      timestampLabel: timestampLabel,
      unreadCount: unreadCount ?? this.unreadCount,
      statusLabel: statusLabel,
      statusTone: statusTone,
      isActiveTrip: isActiveTrip,
      carKind: carKind,
    );
  }
}

/// Màn hình Hộp thư chuyến đi (`/r/inbox`) nhắc quy tắc kiểm duyệt ẩn SĐT
/// `BR-09` và điều hướng vào từng hội thoại chuyến (`/trips/:bookingId/chat`).
class ChatInboxScreen extends ConsumerStatefulWidget {
  const ChatInboxScreen({super.key});

  @override
  ConsumerState<ChatInboxScreen> createState() => _ChatInboxScreenState();
}

class _ChatInboxScreenState extends ConsumerState<ChatInboxScreen> {
  _InboxFilter _activeFilter = _InboxFilter.all;
  late List<_ChatThreadPreview> _threads;

  @override
  void initState() {
    super.initState();
    _threads = const <_ChatThreadPreview>[
      _ChatThreadPreview(
        bookingId: 'bk_mvp_demo_001',
        vehicleCode: '#DRIVO-XP7',
        vehicleTitle: 'Mitsubishi Xpander AT · 7 chỗ',
        counterpartyName: 'Chủ xe Hoàng Long',
        lastMessage: 'Xe đã kiểm tra sạch sẽ tại Quận 7, mình sẽ bàn giao đúng 09:00 nhé.',
        timestampLabel: '10:24',
        unreadCount: 2,
        statusLabel: 'Sẵn sàng giao',
        statusTone: DrivoNoticeTone.emerald,
        isActiveTrip: true,
        carKind: DrivoCarIllustrationKind.cx5WhiteCrossover,
      ),
      _ChatThreadPreview(
        bookingId: 'bk_mvp_ev_002',
        vehicleCode: '#DRIVO-VF8',
        vehicleTitle: 'VinFast VF 8 Eco · 5 chỗ EV',
        counterpartyName: 'Chủ xe Ngọc Hân',
        lastMessage: 'Mình đã chia sẻ vị trí trạm sạc gần nhất trên tuyến, chúc bạn lái an toàn.',
        timestampLabel: '08:45',
        unreadCount: 1,
        statusLabel: 'Đang chạy',
        statusTone: DrivoNoticeTone.info,
        isActiveTrip: true,
        carKind: DrivoCarIllustrationKind.vf6BlueSuv,
      ),
      _ChatThreadPreview(
        bookingId: 'bk_mvp_done_003',
        vehicleCode: '#DRIVO-CNV',
        vehicleTitle: 'Kia Carnival Signature · 7 chỗ',
        counterpartyName: 'Chủ xe Minh Quân',
        lastMessage:
            'Cảm ơn bạn đã trả xe đúng giờ và giữ nội thất rất gọn gàng.',
        timestampLabel: '04/12',
        unreadCount: 0,
        statusLabel: 'Hoàn tất',
        statusTone: DrivoNoticeTone.emerald,
        isActiveTrip: false,
        carKind: DrivoCarIllustrationKind.cx5WhiteCrossover,
      ),
    ];
  }

  List<_ChatThreadPreview> get _filteredThreads {
    return switch (_activeFilter) {
      _InboxFilter.all => _threads,
      _InboxFilter.unread =>
        _threads.where((t) => t.unreadCount > 0).toList(growable: false),
      _InboxFilter.active =>
        _threads.where((t) => t.isActiveTrip).toList(growable: false),
      _InboxFilter.archived => const <_ChatThreadPreview>[],
    };
  }

  void _openThread(_ChatThreadPreview thread) {
    setState(() {
      _threads = _threads
          .map(
            (item) => item.bookingId == thread.bookingId
                ? item.copyWith(unreadCount: 0)
                : item,
          )
          .toList(growable: false);
    });
    final router = GoRouter.maybeOf(context);
    if (router != null) {
      unawaited(router.push('/trips/${thread.bookingId}/chat'));
    }
  }

  @override
  Widget build(BuildContext context) {
    final visibleThreads = _filteredThreads;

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
        title: const Text(
          'Hộp thư chuyến đi',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontSize: 17,
            fontWeight: FontWeight.w800,
            color: DrivoCheckoutTokens.deepNavy,
            letterSpacing: -0.2,
          ),
        ),
      ),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          const Padding(
            padding: EdgeInsets.fromLTRB(16, 12, 16, 8),
            child: DrivoTrustNoticeBanner(
              key: Key('chat_inbox_br09_banner'),
              tone: DrivoNoticeTone.info,
              icon: Icons.security_outlined,
              title: 'Kiểm duyệt chống rò rỉ liên hệ (BR-09)',
              message:
                  'Tin nhắn tự động che số điện thoại, đường dẫn mạng xã hội '
                  'và mã QR thanh toán ngoài sàn. Hãy gọi qua tổng đài số ảo '
                  'trên DRIVO để bảo vệ quyền lợi bảo hiểm.',
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 10),
            child: SingleChildScrollView(
              key: const Key('chat_inbox_filter_bar'),
              scrollDirection: Axis.horizontal,
              child: Row(
                children: <Widget>[
                  for (final filter in _InboxFilter.values) ...<Widget>[
                    _InboxFilterPill(
                      key: Key('inbox_filter_${filter.name}'),
                      label: filter.labelVi,
                      selected: _activeFilter == filter,
                      onTap: () => setState(() => _activeFilter = filter),
                    ),
                    const SizedBox(width: 8),
                  ],
                ],
              ),
            ),
          ),
          const Divider(height: 1, color: DrivoCheckoutTokens.cardBorder),
          Expanded(
            child: visibleThreads.isEmpty
                ? SingleChildScrollView(
                    padding: const EdgeInsets.all(16),
                    child: DrivoEmptyStateCard(
                      key: const Key('chat_inbox_empty_state'),
                      icon: Icons.forum_outlined,
                      title: 'Chưa có hội thoại trong mục này',
                      message:
                          'Mọi trao đổi trước cọc, bàn giao xe và hỗ trợ trong '
                          'chuyến đi sẽ được lưu tập trung tại đây.',
                      actionLabel: 'Xem tất cả hội thoại',
                      actionKey: const Key('chat_inbox_reset_filter_btn'),
                      onAction: () =>
                          setState(() => _activeFilter = _InboxFilter.all),
                    ),
                  )
                : ListView.separated(
                    key: const Key('chat_inbox_list_view'),
                    padding: const EdgeInsets.fromLTRB(16, 14, 16, 28),
                    itemCount: visibleThreads.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 10),
                    itemBuilder: (context, index) {
                      final thread = visibleThreads[index];
                      return _ChatThreadCard(
                        thread: thread,
                        onTap: () => _openThread(thread),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}

class _InboxFilterPill extends StatelessWidget {
  const _InboxFilterPill({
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
          ? DrivoCheckoutTokens.electricTeal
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
          padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
          child: Text(
            label,
            style: TextStyle(
              fontSize: 12.2,
              fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
              color: selected
                  ? DrivoCheckoutTokens.surfaceWhite
                  : DrivoCheckoutTokens.deepNavy,
            ),
          ),
        ),
      ),
    );
  }
}

class _ChatThreadCard extends StatelessWidget {
  const _ChatThreadCard({required this.thread, required this.onTap});

  final _ChatThreadPreview thread;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final hasUnread = thread.unreadCount > 0;

    return Material(
      color: hasUnread
          ? const Color(0xFFF3FBFC)
          : DrivoCheckoutTokens.surfaceWhite,
      borderRadius: BorderRadius.circular(16),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        key: Key('chat_thread_card_${thread.bookingId}'),
        onTap: onTap,
        child: Ink(
          decoration: BoxDecoration(
            color: hasUnread
                ? const Color(0xFFF3FBFC)
                : DrivoCheckoutTokens.surfaceWhite,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: hasUnread
                  ? const Color(0xFF99E2EE)
                  : DrivoCheckoutTokens.cardBorder,
            ),
          ),
          padding: const EdgeInsets.all(12),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              DrivoVehicleGalleryArtwork(
                carKind: thread.carKind,
                angle: DrivoVehicleGalleryAngle.frontThreeQuarter,
                width: 68,
                height: 48,
                borderRadius: BorderRadius.circular(10),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Row(
                      children: <Widget>[
                        Expanded(
                          child: Text(
                            thread.counterpartyName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w800,
                              color: DrivoCheckoutTokens.deepNavy,
                            ),
                          ),
                        ),
                        const SizedBox(width: 6),
                        Text(
                          thread.timestampLabel,
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: hasUnread
                                ? FontWeight.w700
                                : FontWeight.w500,
                            color: hasUnread
                                ? DrivoCheckoutTokens.electricTealDark
                                : DrivoCheckoutTokens.mutedGray,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 3),
                    Wrap(
                      spacing: 6,
                      runSpacing: 4,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: <Widget>[
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 7,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: DrivoCheckoutTokens.surfaceMuted,
                            borderRadius: BorderRadius.circular(6),
                            border: Border.all(
                              color: DrivoCheckoutTokens.cardBorder,
                            ),
                          ),
                          child: Text(
                            thread.vehicleCode,
                            style: const TextStyle(
                              fontSize: 10.5,
                              fontWeight: FontWeight.w800,
                              color: DrivoCheckoutTokens.deepNavy,
                            ),
                          ),
                        ),
                        DrivoTripStatusPill(
                          label: thread.statusLabel,
                          tone: thread.statusTone,
                        ),
                      ],
                    ),
                    const SizedBox(height: 5),
                    Text(
                      thread.vehicleTitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: DrivoCheckoutTokens.bodyDark,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: <Widget>[
                        Expanded(
                          child: Text(
                            thread.lastMessage,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 12.2,
                              color: DrivoCheckoutTokens.bodySlate,
                              height: 1.35,
                            ),
                          ),
                        ),
                        if (hasUnread) ...<Widget>[
                          const SizedBox(width: 8),
                          Container(
                            key: Key('chat_unread_badge_${thread.bookingId}'),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 3,
                            ),
                            decoration: const ShapeDecoration(
                              color: DrivoCheckoutTokens.electricTeal,
                              shape: StadiumBorder(),
                            ),
                            child: Text(
                              '${thread.unreadCount}',
                              style: const TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w800,
                                color: DrivoCheckoutTokens.surfaceWhite,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
