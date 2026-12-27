import 'package:drivo_design_system/drivo_design_system.dart';
import 'package:material_ui/material_ui.dart';

import '../../domain/discovery_entities.dart';

/// Thẻ xe dọc toàn chiều rộng Material 3 trên `VehicleSearchListScreen` (`/r/search`):
/// - Khung ảnh bìa ngang `156dp` dùng [DrivoVehicleGalleryArtwork] offline-first
///   kèm nhãn nổi góc trên-trái và nhãn khoảng cách bán trong suốt góc dưới-phải.
/// - Phần thân hiển thị tên xe, thông số tóm tắt, đánh giá + tên chủ xe + biểu tượng
///   xác thực VNeID (`Icons.verified_rounded`, thuần Việt qua `Semantics`),
/// - Hàng đáy 2 cột gồm chip tiện ích (tuân thủ BR-12) + chính sách cọc (tuân thủ BR-11)
///   bên trái và đơn giá 2 lớp (giá/ngày + tổng N ngày tính sẵn từ tầng `domain/`) bên phải.
class VehicleFullWidthCard extends StatelessWidget {
  const VehicleFullWidthCard({
    required this.vehicle,
    required this.onTap,
    super.key,
  });

  final VehicleSearchCardItem vehicle;
  final VoidCallback onTap;

  DrivoCarIllustrationKind get _carKind => switch (vehicle.illustrationKey) {
    VehicleIllustrationKey.vf6BlueSuv => DrivoCarIllustrationKind.vf6BlueSuv,
    VehicleIllustrationKey.vf3YellowMiniSuv =>
      DrivoCarIllustrationKind.vf3YellowMiniSuv,
    VehicleIllustrationKey.cx5WhiteCrossover =>
      DrivoCarIllustrationKind.cx5WhiteCrossover,
  };

  @override
  Widget build(BuildContext context) {
    return RepaintBoundary(
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: DrivoSearchTokens.surfaceWhite,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: DrivoSearchTokens.cardBorder, width: 1.0),
          boxShadow: const <BoxShadow>[
            BoxShadow(
              color: Color(0x0D0F2336),
              blurRadius: 12,
              offset: Offset(0, 4),
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(15),
          child: Material(
            color: DrivoSearchTokens.surfaceWhite,
            child: InkWell(
              key: Key('search_vehicle_card_${vehicle.id}'),
              onTap: onTap,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  SizedBox(
                    height: 156,
                    child: Stack(
                      fit: StackFit.expand,
                      children: <Widget>[
                        DrivoVehicleGalleryArtwork(
                          carKind: _carKind,
                          angle: DrivoVehicleGalleryAngle.frontThreeQuarter,
                          imageUrl: vehicle.imageUrl,
                          width: double.infinity,
                          height: 156,
                        ),
                        Positioned(
                          top: 10,
                          left: 10,
                          right: 10,
                          child: Wrap(
                            spacing: 6,
                            runSpacing: 6,
                            children: <Widget>[
                              for (final badge in vehicle.topBadges)
                                _TopOverlayBadge(badge: badge),
                            ],
                          ),
                        ),
                        Positioned(
                          right: 10,
                          bottom: 10,
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 9,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: DrivoSearchTokens.distanceOverlayBg,
                              borderRadius: BorderRadius.circular(8),
                              boxShadow: const <BoxShadow>[
                                BoxShadow(
                                  color: Color(0x140F2336),
                                  blurRadius: 6,
                                  offset: Offset(0, 2),
                                ),
                              ],
                            ),
                            child: Text(
                              vehicle.locationPillLabel,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                                color: DrivoSearchTokens.bodyDark,
                                height: 1.15,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          vehicle.displayTitle,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 15.5,
                            fontWeight: FontWeight.w800,
                            letterSpacing: -0.2,
                            color: DrivoSearchTokens.deepNavy,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          vehicle.specsSummaryVi,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w500,
                            color: DrivoSearchTokens.bodySlate,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Row(
                          children: <Widget>[
                            const Icon(
                              Icons.star_rounded,
                              size: 15,
                              color: DrivoSearchTokens.starAmber,
                            ),
                            const SizedBox(width: 3),
                            Text(
                              vehicle.rating.toStringAsFixed(1),
                              style: const TextStyle(
                                fontSize: 12.2,
                                fontWeight: FontWeight.w700,
                                color: DrivoSearchTokens.deepNavy,
                              ),
                            ),
                            const SizedBox(width: 4),
                            Flexible(
                              child: Text.rich(
                                TextSpan(
                                  children: <InlineSpan>[
                                    TextSpan(
                                      text:
                                          '(${vehicle.tripCount} chuyến) • Chủ xe: ',
                                      style: const TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w400,
                                        color: DrivoSearchTokens.bodySlate,
                                      ),
                                    ),
                                    TextSpan(
                                      text: vehicle.ownerName,
                                      style: const TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w600,
                                        color: DrivoSearchTokens.bodyDark,
                                      ),
                                    ),
                                  ],
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            if (vehicle.isOwnerVneidVerified) ...<Widget>[
                              const SizedBox(width: 4),
                              Semantics(
                                label: 'Đã xác thực VNeID',
                                child: Icon(
                                  Icons.verified_rounded,
                                  key: Key('search_vneid_icon_${vehicle.id}'),
                                  size: 15,
                                  color: DrivoSearchTokens.electricTealDark,
                                ),
                              ),
                            ],
                          ],
                        ),
                        const SizedBox(height: 9),
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: <Widget>[
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                mainAxisSize: MainAxisSize.min,
                                children: <Widget>[
                                  Wrap(
                                    spacing: 6,
                                    runSpacing: 5,
                                    children: <Widget>[
                                      for (final chip
                                          in vehicle.bodyFeatureChips)
                                        _FeatureTagChip(label: chip),
                                    ],
                                  ),
                                  if (vehicle
                                      .depositPolicy
                                      .showLineOnCard) ...<Widget>[
                                    const SizedBox(height: 6),
                                    Text(
                                      vehicle.depositPolicy.headlineVi,
                                      key: Key(
                                        'search_deposit_line_${vehicle.id}',
                                      ),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontSize: 11.3,
                                        fontWeight: FontWeight.w600,
                                        color:
                                            vehicle.depositPolicy.isZeroDeposit
                                            ? DrivoSearchTokens.emeraldDark
                                            : DrivoSearchTokens
                                                  .zeroDepositBadgeText,
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                            ),
                            const SizedBox(width: 10),
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.end,
                              mainAxisSize: MainAxisSize.min,
                              children: <Widget>[
                                Text.rich(
                                  TextSpan(
                                    children: <InlineSpan>[
                                      TextSpan(
                                        text: vehicle.dailyAllInPrice.format(),
                                        style: const TextStyle(
                                          fontSize: 15.5,
                                          fontWeight: FontWeight.w800,
                                          letterSpacing: -0.2,
                                          color: DrivoSearchTokens.electricTeal,
                                        ),
                                      ),
                                      const TextSpan(
                                        text: ' / ngày',
                                        style: TextStyle(
                                          fontSize: 11.5,
                                          fontWeight: FontWeight.w500,
                                          color: DrivoSearchTokens.bodySlate,
                                        ),
                                      ),
                                    ],
                                  ),
                                  maxLines: 1,
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  vehicle.tripTotalCaptionVi,
                                  key: Key('search_trip_total_${vehicle.id}'),
                                  maxLines: 1,
                                  style: const TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w500,
                                    color: DrivoSearchTokens.mutedGray,
                                  ),
                                ),
                              ],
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
        ),
      ),
    );
  }
}

class _TopOverlayBadge extends StatelessWidget {
  const _TopOverlayBadge({required this.badge});

  final VehicleSearchTopBadge badge;

  Color get _bgColor => switch (badge.kind) {
    VehicleSearchTopBadgeKind.ev => DrivoSearchTokens.evBadgeBg,
    VehicleSearchTopBadgeKind.zeroDeposit =>
      DrivoSearchTokens.zeroDepositBadgeBg,
    VehicleSearchTopBadgeKind.gasoline ||
    VehicleSearchTopBadgeKind.diesel ||
    VehicleSearchTopBadgeKind.hybrid => DrivoSearchTokens.iceFuelBadgeBg,
    VehicleSearchTopBadgeKind.insuranceMic =>
      DrivoSearchTokens.insuranceBadgeBg,
  };

  Color get _textColor => switch (badge.kind) {
    VehicleSearchTopBadgeKind.ev => DrivoSearchTokens.evBadgeText,
    VehicleSearchTopBadgeKind.zeroDeposit =>
      DrivoSearchTokens.zeroDepositBadgeText,
    VehicleSearchTopBadgeKind.gasoline ||
    VehicleSearchTopBadgeKind.diesel ||
    VehicleSearchTopBadgeKind.hybrid => DrivoSearchTokens.iceFuelTagText,
    VehicleSearchTopBadgeKind.insuranceMic =>
      DrivoSearchTokens.insuranceBadgeText,
  };

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3.5),
      decoration: BoxDecoration(
        color: _bgColor,
        borderRadius: BorderRadius.circular(7),
        boxShadow: const <BoxShadow>[
          BoxShadow(
            color: Color(0x140F2336),
            blurRadius: 4,
            offset: Offset(0, 1),
          ),
        ],
      ),
      child: Text(
        badge.labelVi,
        style: TextStyle(
          fontSize: 10.5,
          fontWeight: FontWeight.w700,
          color: _textColor,
          height: 1.1,
        ),
      ),
    );
  }
}

class _FeatureTagChip extends StatelessWidget {
  const _FeatureTagChip({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3.5),
      decoration: BoxDecoration(
        color: DrivoSearchTokens.iceFuelBadgeBg,
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        label,
        style: const TextStyle(
          fontSize: 10.8,
          fontWeight: FontWeight.w600,
          color: DrivoSearchTokens.iceFuelBadgeText,
          height: 1.1,
        ),
      ),
    );
  }
}
