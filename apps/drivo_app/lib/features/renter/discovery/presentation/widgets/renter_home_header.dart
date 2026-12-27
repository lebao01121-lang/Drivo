import 'package:drivo_design_system/drivo_design_system.dart';
import 'package:material_ui/material_ui.dart';

import '../../domain/discovery_entities.dart';

/// Block 1 — Phần đầu Trang chủ Khách thuê cá nhân hóa:
/// - Chọn khu vực (`TP. Hồ Chí Minh v`),
/// - Lời chào đậm `Chào Duy! 👋`,
/// - Cụm chuông thông báo (có chấm đỏ) & ảnh đại diện viền xanh ngọc xác thực eKYC,
/// - Dải viên thuốc `Tín nhiệm eKYC: 98/100 • Zero Cọc ⚡`.
class RenterHomeHeader extends StatelessWidget {
  const RenterHomeHeader({
    required this.cityName,
    required this.trustSummary,
    required this.onTapAreaSelector,
    required this.onTapNotifications,
    required this.onTapAvatar,
    required this.onTapTrustBadge,
    super.key,
  });

  final String cityName;
  final UserTrustSummary trustSummary;
  final VoidCallback onTapAreaSelector;
  final VoidCallback onTapNotifications;
  final VoidCallback onTapAvatar;
  final VoidCallback onTapTrustBadge;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: <Widget>[
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    InkWell(
                      key: const Key('home_area_selector_btn'),
                      borderRadius: BorderRadius.circular(8),
                      onTap: onTapAreaSelector,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 2),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: <Widget>[
                            const Icon(
                              Icons.location_on_rounded,
                              size: 15,
                              color: DrivoHomeTokens.deepNavy,
                            ),
                            const SizedBox(width: 3),
                            Flexible(
                              child: Text(
                                cityName,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w600,
                                  color: DrivoHomeTokens.bodyDark,
                                ),
                              ),
                            ),
                            const Icon(
                              Icons.arrow_drop_down_rounded,
                              size: 18,
                              color: DrivoHomeTokens.bodyDark,
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Chào ${trustSummary.firstName}! 👋',
                      key: const Key('home_greeting_text'),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 21,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -0.3,
                        height: 1.2,
                        color: DrivoHomeTokens.deepNavy,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              _NotificationBellButton(
                unreadCount: trustSummary.unreadNotificationCount,
                onTap: onTapNotifications,
              ),
              const SizedBox(width: 10),
              _VerifiedRenterAvatar(
                isVerified: trustSummary.isEkycVerified,
                onTap: onTapAvatar,
              ),
            ],
          ),
          const SizedBox(height: 10),
          InkWell(
            key: const Key('home_trust_ekyc_pill'),
            borderRadius: BorderRadius.circular(14),
            onTap: onTapTrustBadge,
            child: Container(
              constraints: const BoxConstraints(minHeight: 28),
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
              decoration: BoxDecoration(
                color: DrivoHomeTokens.surfaceWhite,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: DrivoHomeTokens.cardBorder,
                  width: 1.0,
                ),
                boxShadow: const <BoxShadow>[
                  BoxShadow(
                    color: Color(0x0D0F2336),
                    blurRadius: 8,
                    offset: Offset(0, 2),
                  ),
                ],
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  const Icon(
                    Icons.verified_user_rounded,
                    size: 15,
                    color: DrivoHomeTokens.emeraldGreen,
                  ),
                  const SizedBox(width: 5),
                  Flexible(
                    child: Text.rich(
                      TextSpan(
                        style: const TextStyle(
                          fontSize: 12,
                          height: 1.2,
                          color: DrivoHomeTokens.gasTagText,
                        ),
                        children: <InlineSpan>[
                          const TextSpan(
                            text: 'Tín nhiệm eKYC: ',
                            style: TextStyle(fontWeight: FontWeight.w500),
                          ),
                          TextSpan(
                            text: trustSummary.scoreLabel,
                            style: const TextStyle(
                              fontWeight: FontWeight.w700,
                              color: DrivoHomeTokens.emeraldDark,
                            ),
                          ),
                          if (trustSummary.isZeroDepositUnlocked)
                            const TextSpan(
                              text: ' • Zero Cọc ⚡',
                              style: TextStyle(
                                fontWeight: FontWeight.w700,
                                color: DrivoHomeTokens.deepNavy,
                              ),
                            ),
                        ],
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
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

class _NotificationBellButton extends StatelessWidget {
  const _NotificationBellButton({
    required this.unreadCount,
    required this.onTap,
  });

  final int unreadCount;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      key: const Key('home_notification_btn'),
      customBorder: const CircleBorder(),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.all(6),
        child: Stack(
          clipBehavior: Clip.none,
          children: <Widget>[
            const Icon(
              Icons.notifications_none_rounded,
              size: 24,
              color: DrivoHomeTokens.deepNavy,
            ),
            if (unreadCount > 0)
              Positioned(
                top: 1,
                right: 2,
                child: Container(
                  width: 8,
                  height: 8,
                  decoration: BoxDecoration(
                    color: const Color(0xFFEF4444),
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: DrivoHomeTokens.surfaceWhite,
                      width: 1.2,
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

class _VerifiedRenterAvatar extends StatelessWidget {
  const _VerifiedRenterAvatar({required this.isVerified, required this.onTap});

  final bool isVerified;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      key: const Key('home_avatar_btn'),
      customBorder: const CircleBorder(),
      onTap: onTap,
      child: Stack(
        clipBehavior: Clip.none,
        children: <Widget>[
          Container(
            width: 40,
            height: 40,
            padding: const EdgeInsets.all(2),
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: DrivoHomeTokens.surfaceWhite,
              border: Border.all(
                color: DrivoHomeTokens.emeraldGreen,
                width: 2.0,
              ),
            ),
            child: ClipOval(
              child: CustomPaint(
                size: const Size(36, 36),
                painter: _RenterPortraitAvatarPainter(),
              ),
            ),
          ),
          if (isVerified)
            Positioned(
              right: -1,
              bottom: -1,
              child: Container(
                width: 14,
                height: 14,
                decoration: BoxDecoration(
                  color: DrivoHomeTokens.emeraldGreen,
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: DrivoHomeTokens.surfaceWhite,
                    width: 1.5,
                  ),
                ),
                child: const Icon(
                  Icons.check_rounded,
                  size: 9,
                  color: DrivoHomeTokens.surfaceWhite,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Minh họa chân dung người dùng thuần vector (không phụ thuộc ảnh cục bộ).
final class _RenterPortraitAvatarPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    // Nền tròn tông xanh băng ấm
    canvas.drawRect(
      Offset.zero & size,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: <Color>[Color(0xFFDDEEF3), Color(0xFFC4E1EA)],
        ).createShader(Offset.zero & size),
    );

    // Áo sơ mi xanh navy lịch sự
    final shirtPath = Path()
      ..moveTo(w * 0.12, h * 1.02)
      ..quadraticBezierTo(w * 0.22, h * 0.68, w * 0.50, h * 0.68)
      ..quadraticBezierTo(w * 0.78, h * 0.68, w * 0.88, h * 1.02)
      ..close();
    canvas.drawPath(shirtPath, Paint()..color = const Color(0xFF1E3A5F));

    // Cổ áo chữ V sáng nhẹ
    final collarPath = Path()
      ..moveTo(w * 0.40, h * 0.69)
      ..lineTo(w * 0.50, h * 0.82)
      ..lineTo(w * 0.60, h * 0.69)
      ..close();
    canvas.drawPath(collarPath, Paint()..color = const Color(0xFFF8FAFC));

    // Cổ
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(
          center: Offset(w * 0.50, h * 0.63),
          width: w * 0.18,
          height: h * 0.18,
        ),
        const Radius.circular(4),
      ),
      Paint()..color = const Color(0xFFE7BA98),
    );

    // Khuôn mặt
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(w * 0.50, h * 0.43),
        width: w * 0.40,
        height: h * 0.44,
      ),
      Paint()..color = const Color(0xFFF3CBA9),
    );

    // Mái tóc gọn gàng
    final hairPath = Path()
      ..moveTo(w * 0.29, h * 0.42)
      ..quadraticBezierTo(w * 0.27, h * 0.18, w * 0.50, h * 0.17)
      ..quadraticBezierTo(w * 0.73, h * 0.18, w * 0.71, h * 0.42)
      ..quadraticBezierTo(w * 0.66, h * 0.29, w * 0.50, h * 0.28)
      ..quadraticBezierTo(w * 0.34, h * 0.29, w * 0.29, h * 0.42)
      ..close();
    canvas.drawPath(hairPath, Paint()..color = const Color(0xFF1E293B));

    // Nét mắt & nụ cười thân thiện
    final featurePaint = Paint()
      ..color = const Color(0xFF1E293B)
      ..style = PaintingStyle.fill;
    canvas.drawCircle(Offset(w * 0.43, h * 0.43), w * 0.025, featurePaint);
    canvas.drawCircle(Offset(w * 0.57, h * 0.43), w * 0.025, featurePaint);

    final smilePath = Path()
      ..moveTo(w * 0.44, h * 0.51)
      ..quadraticBezierTo(w * 0.50, h * 0.56, w * 0.56, h * 0.51);
    canvas.drawPath(
      smilePath,
      Paint()
        ..color = const Color(0xFF9A553B)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.4
        ..strokeCap = StrokeCap.round,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
