import 'package:drivo_design_system/drivo_design_system.dart';
import 'package:material_ui/material_ui.dart';

/// Block 3 — Hàng 5 biểu tượng dịch vụ nhanh chia 5 cột đều nhau:
/// 1) `Xe tự lái`, 2) `Xe điện ⚡` (có nhãn `HOT` cam nổi), 3) `Có tài xế`,
/// 4) `Tiện chuyến (-50%)`, 5) `Thuê tháng` (biểu tượng lịch 31).
class QuickServiceIconRow extends StatelessWidget {
  const QuickServiceIconRow({
    required this.onTapSelfDrive,
    required this.onTapEv,
    required this.onTapChauffeur,
    required this.onTapEmptyLeg,
    required this.onTapMonthly,
    super.key,
  });

  final VoidCallback onTapSelfDrive;
  final VoidCallback onTapEv;
  final VoidCallback onTapChauffeur;
  final VoidCallback onTapEmptyLeg;
  final VoidCallback onTapMonthly;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 18, 16, 0),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Expanded(
            child: _QuickServiceItem(
              key: const Key('home_quick_service_self_drive'),
              label: 'Xe tự lái',
              iconWidget: const Icon(
                Icons.directions_car_rounded,
                size: 22,
                color: DrivoHomeTokens.deepNavy,
              ),
              onTap: onTapSelfDrive,
            ),
          ),
          Expanded(
            child: _QuickServiceItem(
              key: const Key('home_quick_service_ev'),
              label: 'Xe điện ⚡',
              badgeLabel: 'HOT',
              iconWidget: const Icon(
                Icons.ev_station_rounded,
                size: 22,
                color: DrivoHomeTokens.deepNavy,
              ),
              onTap: onTapEv,
            ),
          ),
          Expanded(
            child: _QuickServiceItem(
              key: const Key('home_quick_service_chauffeur'),
              label: 'Có tài xế',
              iconWidget: const Icon(
                Icons.person_pin_rounded,
                size: 22,
                color: DrivoHomeTokens.deepNavy,
              ),
              onTap: onTapChauffeur,
            ),
          ),
          Expanded(
            child: _QuickServiceItem(
              key: const Key('home_quick_service_empty_leg'),
              label: 'Tiện chuyến\n(-50%)',
              iconWidget: const Icon(
                Icons.commute_rounded,
                size: 22,
                color: DrivoHomeTokens.deepNavy,
              ),
              onTap: onTapEmptyLeg,
            ),
          ),
          Expanded(
            child: _QuickServiceItem(
              key: const Key('home_quick_service_monthly'),
              label: 'Thuê tháng',
              iconWidget: const _Calendar31Icon(),
              onTap: onTapMonthly,
            ),
          ),
        ],
      ),
    );
  }
}

class _QuickServiceItem extends StatelessWidget {
  const _QuickServiceItem({
    required this.label,
    required this.iconWidget,
    required this.onTap,
    this.badgeLabel,
    super.key,
  });

  final String label;
  final Widget iconWidget;
  final VoidCallback onTap;
  final String? badgeLabel;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 2),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Stack(
              clipBehavior: Clip.none,
              children: <Widget>[
                Container(
                  width: 48,
                  height: 48,
                  alignment: Alignment.center,
                  decoration: const BoxDecoration(
                    color: DrivoHomeTokens.quickIconCircleBg,
                    shape: BoxShape.circle,
                  ),
                  child: iconWidget,
                ),
                if (badgeLabel != null)
                  Positioned(
                    top: -3,
                    right: -6,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 5,
                        vertical: 1.5,
                      ),
                      decoration: const ShapeDecoration(
                        color: DrivoHomeTokens.hotBadgeOrange,
                        shape: StadiumBorder(),
                      ),
                      child: Text(
                        badgeLabel!,
                        style: const TextStyle(
                          fontSize: 8.5,
                          fontWeight: FontWeight.w800,
                          height: 1.1,
                          letterSpacing: 0.2,
                          color: DrivoHomeTokens.surfaceWhite,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              label,
              textAlign: TextAlign.center,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 11.2,
                height: 1.2,
                fontWeight: FontWeight.w500,
                color: DrivoHomeTokens.deepNavy,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Biểu tượng lịch số 31 gọn sắc nét cho mục `Thuê tháng`.
class _Calendar31Icon extends StatelessWidget {
  const _Calendar31Icon();

  @override
  Widget build(BuildContext context) {
    return const Stack(
      alignment: Alignment.center,
      children: <Widget>[
        Icon(
          Icons.calendar_today_rounded,
          size: 22,
          color: DrivoHomeTokens.deepNavy,
        ),
        Padding(
          padding: EdgeInsets.only(top: 4),
          child: Text(
            '31',
            style: TextStyle(
              fontSize: 8.5,
              fontWeight: FontWeight.w800,
              color: DrivoHomeTokens.deepNavy,
              height: 1.0,
            ),
          ),
        ),
      ],
    );
  }
}
