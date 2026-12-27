import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../shared/domain/session_state.dart';

/// 4 kênh thông báo chuẩn của Drivo (`lotrinh.md` §4.5 & §4.8):
/// `critical_security`, `booking`, `chat`, `promo`.
enum DrivoNotificationChannel {
  criticalSecurity(
    channelId: 'critical_security',
    titleVi: 'Cảnh báo an ninh & SOS 24/7',
    importanceHigh: true,
  ),
  booking(
    channelId: 'booking',
    titleVi: 'Đơn đặt xe & thanh toán TGTT',
    importanceHigh: true,
  ),
  chat(
    channelId: 'chat',
    titleVi: 'Tin nhắn trong chuyến',
    importanceHigh: true,
  ),
  promo(
    channelId: 'promo',
    titleVi: 'Ưu đãi & thông tin sản phẩm',
    importanceHigh: false,
  );

  const DrivoNotificationChannel({
    required this.channelId,
    required this.titleVi,
    required this.importanceHigh,
  });

  final String channelId;
  final String titleVi;
  final bool importanceHigh;

  static DrivoNotificationChannel fromId(String raw) {
    for (final channel in DrivoNotificationChannel.values) {
      if (channel.channelId == raw.trim().toLowerCase()) {
        return channel;
      }
    }
    return DrivoNotificationChannel.booking;
  }
}

/// Tải tin Push / Deep Link mang vai trò đích để kiểm tra chuyển ngữ cảnh Dual-Role.
@immutable
final class IncomingNotificationPayload {
  const IncomingNotificationPayload({
    required this.id,
    required this.channel,
    required this.title,
    required this.body,
    required this.targetRoute,
    required this.targetRole,
  });

  final String id;
  final DrivoNotificationChannel channel;
  final String title;
  final String body;
  final String targetRoute;
  final UserRole targetRole;
}

/// Kết quả định tuyến push/deep-link: nếu vai trò đích khác `activeRole` thì
/// yêu cầu xác nhận *"Chuyển sang chế độ Chủ xe/Khách thuê?"* (`lotrinh.md` §4.6).
@immutable
final class NotificationRouteDecision {
  const NotificationRouteDecision({
    required this.requiresRoleSwitchConfirmation,
    required this.targetRole,
    required this.targetRoute,
    this.confirmationPromptVi,
  });

  final bool requiresRoleSwitchConfirmation;
  final UserRole targetRole;
  final String targetRoute;
  final String? confirmationPromptVi;
}

final class NotificationChannelRouter {
  const NotificationChannelRouter();

  NotificationRouteDecision evaluateIncoming({
    required IncomingNotificationPayload payload,
    required UserRole currentActiveRole,
  }) {
    if (payload.targetRole != currentActiveRole) {
      return NotificationRouteDecision(
        requiresRoleSwitchConfirmation: true,
        targetRole: payload.targetRole,
        targetRoute: payload.targetRoute,
        confirmationPromptVi:
            'Thông báo này thuộc chế độ ${payload.targetRole.displayName}. '
            'Bạn có muốn chuyển sang chế độ ${payload.targetRole.displayName}?',
      );
    }
    return NotificationRouteDecision(
      requiresRoleSwitchConfirmation: false,
      targetRole: payload.targetRole,
      targetRoute: payload.targetRoute,
    );
  }
}

final notificationChannelRouterProvider = Provider<NotificationChannelRouter>(
  (ref) => const NotificationChannelRouter(),
);
