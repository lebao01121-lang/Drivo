import 'dart:async';

import 'package:drivo_design_system/drivo_design_system.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/notifications/notification_channel_router.dart';
import '../../../shared/domain/session_state.dart';
import '../../renter/discovery/application/renter_home_notifier.dart';

enum _NotificationFilter {
  all('Tất cả'),
  security('Bảo mật'),
  booking('Đặt xe'),
  chat('Chat'),
  promo('Ưu đãi');

  const _NotificationFilter(this.labelVi);
  final String labelVi;

  DrivoNotificationChannel? get channel => switch (this) {
    _NotificationFilter.all => null,
    _NotificationFilter.security => DrivoNotificationChannel.criticalSecurity,
    _NotificationFilter.booking => DrivoNotificationChannel.booking,
    _NotificationFilter.chat => DrivoNotificationChannel.chat,
    _NotificationFilter.promo => DrivoNotificationChannel.promo,
  };
}

@immutable
final class _NotificationItem {
  const _NotificationItem({
    required this.payload,
    required this.timestampLabel,
    required this.isRead,
  });

  final IncomingNotificationPayload payload;
  final String timestampLabel;
  final bool isRead;

  _NotificationItem copyWith({bool? isRead}) {
    return _NotificationItem(
      payload: payload,
      timestampLabel: timestampLabel,
      isRead: isRead ?? this.isRead,
    );
  }
}

/// Trung tâm thông báo Khách thuê (`/r/notifications`) tách 4 kênh chuẩn
/// (`critical_security`, `booking`, `chat`, `promo`) kèm hộp thoại xác nhận
/// chuyển ngữ cảnh Dual-Role khi chạm thông báo thuộc vai trò Chủ xe.
class NotificationCenterScreen extends ConsumerStatefulWidget {
  const NotificationCenterScreen({super.key});

  @override
  ConsumerState<NotificationCenterScreen> createState() =>
      _NotificationCenterScreenState();
}

class _NotificationCenterScreenState
    extends ConsumerState<NotificationCenterScreen> {
  _NotificationFilter _activeFilter = _NotificationFilter.all;
  bool _unreadOnly = false;

  late List<_NotificationItem> _items;

  @override
  void initState() {
    super.initState();
    _items = <_NotificationItem>[
      const _NotificationItem(
        payload: IncomingNotificationPayload(
          id: 'notif_security_01',
          channel: DrivoNotificationChannel.criticalSecurity,
          title: 'Xác thực eKYC NFC & Hồ sơ Tín nhiệm đã cập nhật',
          body:
              'Tài khoản đã xác thực chip CCCD NFC hợp lệ. Mở Hồ sơ Tín nhiệm '
              'để theo dõi điều kiện Miễn cọc và tiến độ ML v2.',
          targetRoute: '/r/trust',
          targetRole: UserRole.renter,
        ),
        timestampLabel: '5 phút trước',
        isRead: false,
      ),
      const _NotificationItem(
        payload: IncomingNotificationPayload(
          id: 'notif_owner_booking_01',
          channel: DrivoNotificationChannel.booking,
          title: 'Yêu cầu đặt xe mới cho Chủ xe · VinFast VF 6 Plus',
          body:
              'Khách thuê gửi yêu cầu đặt chuyến 3 ngày tại TP. Thủ Đức. '
              'Chuyển sang chế độ Chủ xe để duyệt trong 15 phút.',
          targetRoute: '/o/requests',
          targetRole: UserRole.owner,
        ),
        timestampLabel: '18 phút trước',
        isRead: false,
      ),
      const _NotificationItem(
        payload: IncomingNotificationPayload(
          id: 'notif_booking_01',
          channel: DrivoNotificationChannel.booking,
          title: 'Đơn #bk_mvp_demo_001 sẵn sàng bàn giao 16+ điểm',
          body:
              'Khoản đặt cọc TGTT đã được xác nhận. Hoàn tất kiểm tra xe trực '
              'tiếp bằng camera trước khi nhận chìa.',
          targetRoute: '/trips/bk_mvp_demo_001',
          targetRole: UserRole.renter,
        ),
        timestampLabel: '2 giờ trước',
        isRead: false,
      ),
      const _NotificationItem(
        payload: IncomingNotificationPayload(
          id: 'notif_chat_01',
          channel: DrivoNotificationChannel.chat,
          title: 'Chủ xe Ngọc Hân đã gửi tin nhắn mới',
          body:
              'Xe VinFast VF 8 Eco đã sạc sẵn 92% pin tại Quận 2, sẵn sàng giao '
              'đúng giờ hẹn.',
          targetRoute: '/trips/bk_mvp_ev_002/chat',
          targetRole: UserRole.renter,
        ),
        timestampLabel: 'Hôm qua',
        isRead: true,
      ),
      const _NotificationItem(
        payload: IncomingNotificationPayload(
          id: 'notif_promo_01',
          channel: DrivoNotificationChannel.promo,
          title: 'Kho mã ưu đãi cập nhật DRIVO150K',
          body:
              'Áp dụng giảm 150.000đ cho chuyến thuê từ 2 ngày tại TP.HCM & '
              'Hà Nội với bảo vệ biên CM2.',
          targetRoute: '/r/growth',
          targetRole: UserRole.renter,
        ),
        timestampLabel: '2 ngày trước',
        isRead: true,
      ),
    ];
  }

  int get _unreadCount => _items.where((item) => !item.isRead).length;

  List<_NotificationItem> get _filteredItems {
    final targetChannel = _activeFilter.channel;
    return _items
        .where((item) {
          if (targetChannel != null && item.payload.channel != targetChannel) {
            return false;
          }
          if (_unreadOnly && item.isRead) {
            return false;
          }
          return true;
        })
        .toList(growable: false);
  }

  void _markAllRead() {
    setState(() {
      _items = _items
          .map((item) => item.copyWith(isRead: true))
          .toList(growable: false);
    });
    ref.read(renterHomeNotifierProvider.notifier).markNotificationsRead();
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Đã đánh dấu tất cả thông báo là đã đọc.'),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  void _markSingleRead(String id) {
    setState(() {
      _items = _items
          .map(
            (item) =>
                item.payload.id == id ? item.copyWith(isRead: true) : item,
          )
          .toList(growable: false);
    });
    if (_unreadCount == 0) {
      ref.read(renterHomeNotifierProvider.notifier).markNotificationsRead();
    }
  }

  Future<void> _handleTapItem(_NotificationItem item) async {
    _markSingleRead(item.payload.id);

    final session = ref.read(sessionProvider);
    final decision = ref
        .read(notificationChannelRouterProvider)
        .evaluateIncoming(
          payload: item.payload,
          currentActiveRole: session.activeRole,
        );

    if (!decision.requiresRoleSwitchConfirmation) {
      final router = GoRouter.maybeOf(context);
      if (router != null) {
        unawaited(router.push(decision.targetRoute));
      }
      return;
    }

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          key: const Key('notif_role_switch_dialog'),
          backgroundColor: DrivoCheckoutTokens.surfaceWhite,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
          ),
          title: Row(
            children: <Widget>[
              Container(
                width: 34,
                height: 34,
                decoration: const BoxDecoration(
                  color: DrivoCheckoutTokens.iceTintBg,
                  shape: BoxShape.circle,
                ),
                alignment: Alignment.center,
                child: const Icon(
                  Icons.swap_horiz_rounded,
                  size: 18,
                  color: DrivoCheckoutTokens.electricTealDark,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  'Chuyển sang ${decision.targetRole.displayName}?',
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                    color: DrivoCheckoutTokens.deepNavy,
                  ),
                ),
              ),
            ],
          ),
          content: Text(
            decision.confirmationPromptVi ??
                'Thông báo này thuộc chế độ ${decision.targetRole.displayName}. '
                    'Bạn có muốn chuyển chế độ để xem ngay không?',
            style: const TextStyle(
              fontSize: 13.5,
              color: DrivoCheckoutTokens.bodySlate,
              height: 1.4,
            ),
          ),
          actions: <Widget>[
            TextButton(
              key: const Key('notif_role_switch_cancel_btn'),
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: const Text('Để sau'),
            ),
            FilledButton(
              key: const Key('notif_role_switch_confirm_btn'),
              style: FilledButton.styleFrom(
                backgroundColor: DrivoCheckoutTokens.electricTeal,
                foregroundColor: DrivoCheckoutTokens.surfaceWhite,
                shape: const StadiumBorder(),
              ),
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: Text('Chuyển sang ${decision.targetRole.displayName}'),
            ),
          ],
        );
      },
    );

    if (confirmed != true || !mounted) {
      return;
    }

    final router = GoRouter.maybeOf(context);
    if (decision.targetRole == UserRole.owner) {
      if (session.canAccessOwnerShell) {
        ref.read(sessionProvider.notifier).switchRole(UserRole.owner);
        router?.go(decision.targetRoute);
      } else {
        unawaited(router?.push('/role/become-owner'));
      }
      return;
    }
    ref.read(sessionProvider.notifier).switchRole(UserRole.renter);
    router?.go(decision.targetRoute);
  }

  @override
  Widget build(BuildContext context) {
    final visibleItems = _filteredItems;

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
          'Thông báo',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontSize: 17,
            fontWeight: FontWeight.w800,
            color: DrivoCheckoutTokens.deepNavy,
            letterSpacing: -0.2,
          ),
        ),
        actions: <Widget>[
          TextButton(
            key: const Key('notifications_mark_all_read_btn'),
            onPressed: _unreadCount == 0 ? null : _markAllRead,
            style: TextButton.styleFrom(
              foregroundColor: DrivoCheckoutTokens.electricTealDark,
              textStyle: const TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w700,
              ),
            ),
            child: const Text('Đọc tất cả'),
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          // 5 filter chips + unread summary strip
          Container(
            color: DrivoCheckoutTokens.surfaceWhite,
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 10),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                SingleChildScrollView(
                  key: const Key('notifications_filter_bar'),
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: <Widget>[
                      for (final filter
                          in _NotificationFilter.values) ...<Widget>[
                        _NotificationFilterChip(
                          key: Key('notif_filter_${filter.name}'),
                          label: filter.labelVi,
                          selected: _activeFilter == filter,
                          onTap: () => setState(() => _activeFilter = filter),
                        ),
                        const SizedBox(width: 8),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: 10),
                Row(
                  children: <Widget>[
                    Expanded(
                      child: Text(
                        _unreadCount > 0
                            ? '$_unreadCount thông báo chưa đọc'
                            : 'Bạn đã đọc toàn bộ thông báo',
                        style: const TextStyle(
                          fontSize: 12.2,
                          fontWeight: FontWeight.w600,
                          color: DrivoCheckoutTokens.bodySlate,
                        ),
                      ),
                    ),
                    FilterChip(
                      key: const Key('notif_unread_only_chip'),
                      label: const Text(
                        'Chưa đọc',
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      selected: _unreadOnly,
                      selectedColor: DrivoCheckoutTokens.iceTintBg,
                      side: BorderSide(
                        color: _unreadOnly
                            ? DrivoCheckoutTokens.electricTeal
                            : DrivoCheckoutTokens.outlineBorder,
                      ),
                      visualDensity: VisualDensity.compact,
                      materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      onSelected: (value) =>
                          setState(() => _unreadOnly = value),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const Divider(height: 1, color: DrivoCheckoutTokens.cardBorder),
          Expanded(
            child: visibleItems.isEmpty
                ? SingleChildScrollView(
                    padding: const EdgeInsets.all(16),
                    child: DrivoEmptyStateCard(
                      key: const Key('notifications_empty_state'),
                      icon: Icons.notifications_none_rounded,
                      title: 'Không có thông báo phù hợp',
                      message:
                          'Chưa có thông báo mới trong bộ lọc hiện tại. '
                          'Mọi cập nhật bảo mật, chuyến đi và ưu đãi sẽ hiển thị tại đây.',
                      actionLabel: 'Xem tất cả thông báo',
                      actionKey: const Key('notifications_reset_filter_btn'),
                      onAction: () => setState(() {
                        _activeFilter = _NotificationFilter.all;
                        _unreadOnly = false;
                      }),
                    ),
                  )
                : ListView.separated(
                    key: const Key('notifications_list_view'),
                    padding: const EdgeInsets.fromLTRB(16, 14, 16, 28),
                    itemCount: visibleItems.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 10),
                    itemBuilder: (context, index) {
                      final item = visibleItems[index];
                      return _NotificationCard(
                        item: item,
                        onTap: () => unawaited(_handleTapItem(item)),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}

class _NotificationFilterChip extends StatelessWidget {
  const _NotificationFilterChip({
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
          padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 7),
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

class _NotificationCard extends StatelessWidget {
  const _NotificationCard({required this.item, required this.onTap});

  final _NotificationItem item;
  final VoidCallback onTap;

  (IconData, Color, Color, String) _channelStyle(
    DrivoNotificationChannel channel,
  ) {
    return switch (channel) {
      DrivoNotificationChannel.criticalSecurity => (
        Icons.verified_user_outlined,
        DrivoCheckoutTokens.emeraldBadgeBg,
        DrivoCheckoutTokens.emeraldDark,
        'Bảo mật',
      ),
      DrivoNotificationChannel.booking => (
        Icons.directions_car_outlined,
        DrivoCheckoutTokens.iceTintBg,
        DrivoCheckoutTokens.electricTealDark,
        'Đặt xe',
      ),
      DrivoNotificationChannel.chat => (
        Icons.forum_outlined,
        DrivoCheckoutTokens.infoBlueBg,
        DrivoCheckoutTokens.infoBlueText,
        'Chat',
      ),
      DrivoNotificationChannel.promo => (
        Icons.local_offer_outlined,
        DrivoCheckoutTokens.warningAmberBg,
        DrivoCheckoutTokens.warningAmberText,
        'Ưu đãi',
      ),
    };
  }

  @override
  Widget build(BuildContext context) {
    final (icon, iconBg, iconFg, channelLabel) = _channelStyle(
      item.payload.channel,
    );
    final isOwnerAlert = item.payload.targetRole == UserRole.owner;

    return Material(
      color: item.isRead
          ? DrivoCheckoutTokens.surfaceWhite
          : const Color(0xFFF3FBFC),
      borderRadius: BorderRadius.circular(16),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        key: Key('notif_card_${item.payload.id}'),
        onTap: onTap,
        child: Ink(
          decoration: BoxDecoration(
            color: item.isRead
                ? DrivoCheckoutTokens.surfaceWhite
                : const Color(0xFFF3FBFC),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: item.isRead
                  ? DrivoCheckoutTokens.cardBorder
                  : const Color(0xFF99E2EE),
            ),
          ),
          padding: const EdgeInsets.all(14),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: iconBg,
                  borderRadius: BorderRadius.circular(11),
                ),
                alignment: Alignment.center,
                child: Icon(icon, size: 20, color: iconFg),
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
                            item.payload.title,
                            style: TextStyle(
                              fontSize: 13.8,
                              fontWeight: item.isRead
                                  ? FontWeight.w700
                                  : FontWeight.w800,
                              color: DrivoCheckoutTokens.deepNavy,
                              height: 1.25,
                            ),
                          ),
                        ),
                        if (!item.isRead) ...<Widget>[
                          const SizedBox(width: 8),
                          Container(
                            key: Key('notif_unread_dot_${item.payload.id}'),
                            width: 9,
                            height: 9,
                            margin: const EdgeInsets.only(top: 4),
                            decoration: const BoxDecoration(
                              color: DrivoCheckoutTokens.electricTeal,
                              shape: BoxShape.circle,
                            ),
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 5),
                    Text(
                      item.payload.body,
                      style: const TextStyle(
                        fontSize: 12.2,
                        color: DrivoCheckoutTokens.bodySlate,
                        height: 1.38,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: <Widget>[
                        DrivoTripStatusPill(
                          label: channelLabel,
                          tone:
                              item.payload.channel ==
                                  DrivoNotificationChannel.criticalSecurity
                              ? DrivoNoticeTone.emerald
                              : item.payload.channel ==
                                    DrivoNotificationChannel.promo
                              ? DrivoNoticeTone.warning
                              : DrivoNoticeTone.info,
                        ),
                        if (isOwnerAlert)
                          const DrivoTripStatusPill(
                            label: 'Chế độ Chủ xe',
                            tone: DrivoNoticeTone.warning,
                            icon: Icons.swap_horiz_rounded,
                          ),
                        Text(
                          item.timestampLabel,
                          style: const TextStyle(
                            fontSize: 11.2,
                            color: DrivoCheckoutTokens.mutedGray,
                            fontWeight: FontWeight.w500,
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
      ),
    );
  }
}
