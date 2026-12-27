import 'package:drivo_design_system/drivo_design_system.dart';
import 'package:material_ui/material_ui.dart';

import '../../domain/vehicle_detail_entities.dart';

/// Khối hồ sơ Chủ xe xác thực VNeID kèm 2 nút liên hệ tuân thủ chống giao dịch ngoài sàn (**BR-09**):
/// `Nhắn tin` (Chat có cấu trúc ẩn SĐT) và `Gọi điện` (Tổng đài số ảo).
class VehicleOwnerCard extends StatelessWidget {
  const VehicleOwnerCard({
    required this.owner,
    required this.onTapChat,
    required this.onTapCall,
    super.key,
  });

  final OwnerSummary owner;
  final VoidCallback onTapChat;
  final VoidCallback onTapCall;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: <Widget>[
        _OwnerVerifiedAvatar(
          initials: owner.initials,
          isVerified: owner.isVneidVerified,
        ),
        const SizedBox(width: 8),
        Expanded(
          flex: 5,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Text(
                'Chủ xe: ${owner.displayName}',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w700,
                  color: DrivoDetailTokens.deepNavy,
                  height: 1.2,
                ),
              ),
              const SizedBox(height: 3),
              Row(
                children: <Widget>[
                  const Icon(
                    Icons.star_rounded,
                    size: 13.5,
                    color: DrivoDetailTokens.starAmber,
                  ),
                  const SizedBox(width: 3),
                  Expanded(
                    child: Text.rich(
                      TextSpan(
                        children: <InlineSpan>[
                          TextSpan(
                            text: owner.rating.toStringAsFixed(1),
                            style: const TextStyle(
                              fontSize: 11.8,
                              fontWeight: FontWeight.w700,
                              color: DrivoDetailTokens.deepNavy,
                            ),
                          ),
                          TextSpan(
                            text: ' (${owner.tripCount} chuyến)',
                            style: const TextStyle(
                              fontSize: 11.8,
                              fontWeight: FontWeight.w400,
                              color: DrivoDetailTokens.mutedGray,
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
            ],
          ),
        ),
        const SizedBox(width: 8),
        Flexible(
          flex: 6,
          child: FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerRight,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                _OwnerActionButton(
                  key: const Key('vehicle_owner_chat_btn'),
                  icon: Icons.chat_bubble_outline_rounded,
                  label: 'Nhắn tin',
                  onTap: onTapChat,
                ),
                const SizedBox(width: 6),
                _OwnerActionButton(
                  key: const Key('vehicle_owner_call_btn'),
                  icon: Icons.phone_outlined,
                  label: 'Gọi điện',
                  onTap: onTapCall,
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _OwnerVerifiedAvatar extends StatelessWidget {
  const _OwnerVerifiedAvatar({
    required this.initials,
    required this.isVerified,
  });

  final String initials;
  final bool isVerified;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 42,
      height: 42,
      child: Stack(
        clipBehavior: Clip.none,
        children: <Widget>[
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: const LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: <Color>[Color(0xFF0E7490), Color(0xFF0F2336)],
              ),
              border: Border.all(
                color: DrivoDetailTokens.cardBorder,
                width: 1.2,
              ),
            ),
            alignment: Alignment.center,
            child: Text(
              initials,
              style: const TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w800,
                color: DrivoDetailTokens.surfaceWhite,
                letterSpacing: 0.3,
              ),
            ),
          ),
          if (isVerified)
            Positioned(
              right: -1,
              bottom: -1,
              child: Container(
                width: 15,
                height: 15,
                decoration: BoxDecoration(
                  color: DrivoDetailTokens.emeraldGreen,
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: DrivoDetailTokens.surfaceWhite,
                    width: 1.5,
                  ),
                ),
                alignment: Alignment.center,
                child: const Icon(
                  Icons.check_rounded,
                  size: 9,
                  color: DrivoDetailTokens.surfaceWhite,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _OwnerActionButton extends StatelessWidget {
  const _OwnerActionButton({
    required this.icon,
    required this.label,
    required this.onTap,
    super.key,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: DrivoDetailTokens.surfaceWhite,
      borderRadius: BorderRadius.circular(8),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(8),
        child: Container(
          height: 34,
          padding: const EdgeInsets.symmetric(horizontal: 9),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: DrivoDetailTokens.outlineBorder),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Icon(icon, size: 13.5, color: DrivoDetailTokens.electricTealDark),
              const SizedBox(width: 4),
              Text(
                label,
                style: const TextStyle(
                  fontSize: 11.8,
                  fontWeight: FontWeight.w600,
                  color: DrivoDetailTokens.deepNavy,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
