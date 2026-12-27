import 'package:drivo_design_system/drivo_design_system.dart';
import 'package:material_ui/material_ui.dart';

import '../../domain/discovery_entities.dart';

/// Block 6 — Thẻ xe gọn tinh tế trong băng chuyền ngang `Xe trống đặt ngay gần bạn`.
///
/// Bọc trong [RepaintBoundary] và dùng [DrivoVehicleIllustration] offline-first
/// kết hợp định dạng tiền nguyên VNĐ từ `VehicleSummaryCard.dailyPrice`.
class NearbyVehicleCard extends StatelessWidget {
  const NearbyVehicleCard({
    required this.vehicle,
    required this.onTap,
    super.key,
  });

  final VehicleSummaryCard vehicle;
  final VoidCallback onTap;

  DrivoCarIllustrationKind get _illustrationKind =>
      switch (vehicle.illustrationKey) {
        VehicleIllustrationKey.vf6BlueSuv =>
          DrivoCarIllustrationKind.vf6BlueSuv,
        VehicleIllustrationKey.vf3YellowMiniSuv =>
          DrivoCarIllustrationKind.vf3YellowMiniSuv,
        VehicleIllustrationKey.cx5WhiteCrossover =>
          DrivoCarIllustrationKind.cx5WhiteCrossover,
      };

  @override
  Widget build(BuildContext context) {
    return RepaintBoundary(
      child: SizedBox(
        width: 168,
        child: Material(
          color: DrivoHomeTokens.surfaceWhite,
          borderRadius: BorderRadius.circular(14),
          child: InkWell(
            key: Key('vehicle_card_${vehicle.id}'),
            borderRadius: BorderRadius.circular(14),
            onTap: onTap,
            child: Ink(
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
                    blurRadius: 10,
                    offset: Offset(0, 4),
                  ),
                ],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  SizedBox(
                    height: 108,
                    child: Stack(
                      fit: StackFit.expand,
                      children: <Widget>[
                        DrivoVehicleIllustration(
                          kind: _illustrationKind,
                          imageUrl: vehicle.imageUrl,
                          borderRadius: const BorderRadius.vertical(
                            top: Radius.circular(13),
                          ),
                        ),
                        Positioned(
                          top: 7,
                          left: 7,
                          right: 7,
                          child: Wrap(
                            spacing: 4,
                            runSpacing: 4,
                            children: <Widget>[
                              for (final badge in vehicle.badges)
                                _VehicleTagPill(badge: badge),
                            ],
                          ),
                        ),
                        Positioned(
                          bottom: 6,
                          right: 6,
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 7,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: const Color(0xC20F2336),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Text(
                              vehicle.locationBadge,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 9.5,
                                fontWeight: FontWeight.w600,
                                color: DrivoHomeTokens.surfaceWhite,
                                height: 1.1,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(10, 9, 10, 10),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Text(
                            vehicle.displayTitle,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                              height: 1.25,
                              color: DrivoHomeTokens.deepNavy,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Row(
                            children: <Widget>[
                              const Icon(
                                Icons.star_rounded,
                                size: 13,
                                color: DrivoHomeTokens.starAmber,
                              ),
                              const SizedBox(width: 2),
                              Text(
                                vehicle.rating.toStringAsFixed(1),
                                style: const TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w700,
                                  color: DrivoHomeTokens.deepNavy,
                                ),
                              ),
                              const SizedBox(width: 2),
                              const Icon(
                                Icons.star_rounded,
                                size: 11,
                                color: DrivoHomeTokens.starAmber,
                              ),
                              const SizedBox(width: 3),
                              Expanded(
                                child: Text(
                                  '(${vehicle.tripCount} chuyến)',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w400,
                                    color: DrivoHomeTokens.mutedGray,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const Spacer(),
                          FittedBox(
                            fit: BoxFit.scaleDown,
                            alignment: Alignment.centerLeft,
                            child: Text.rich(
                              TextSpan(
                                children: <InlineSpan>[
                                  TextSpan(
                                    text: vehicle.dailyPrice.format(),
                                    style: const TextStyle(
                                      fontSize: 14,
                                      fontWeight: FontWeight.w800,
                                      color: DrivoHomeTokens.electricTealDark,
                                    ),
                                  ),
                                  const TextSpan(
                                    text: ' / ngày',
                                    style: TextStyle(
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w500,
                                      color: DrivoHomeTokens.mutedGray,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _VehicleTagPill extends StatelessWidget {
  const _VehicleTagPill({required this.badge});

  final VehicleBadgeKind badge;

  Color get _backgroundColor => switch (badge) {
    VehicleBadgeKind.ev => DrivoHomeTokens.evTagBg,
    VehicleBadgeKind.zeroDeposit => DrivoHomeTokens.goldTagBg,
    VehicleBadgeKind.gasoline => DrivoHomeTokens.gasTagBg,
    VehicleBadgeKind.instantBook => DrivoHomeTokens.goldTagBg,
  };

  Color get _textColor => switch (badge) {
    VehicleBadgeKind.ev => DrivoHomeTokens.evTagText,
    VehicleBadgeKind.zeroDeposit => DrivoHomeTokens.goldTagText,
    VehicleBadgeKind.gasoline => DrivoHomeTokens.gasTagText,
    VehicleBadgeKind.instantBook => DrivoHomeTokens.goldTagText,
  };

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2.5),
      decoration: BoxDecoration(
        color: _backgroundColor,
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        badge.labelVi,
        style: TextStyle(
          fontSize: 9.5,
          fontWeight: FontWeight.w700,
          height: 1.1,
          color: _textColor,
        ),
      ),
    );
  }
}
