import 'package:drivo_design_system/drivo_design_system.dart';
import 'package:material_ui/material_ui.dart';

import '../../domain/entities/handover_entities.dart';

/// Ánh xạ mã điểm kiểm tra 16+ điểm sang 6 vùng của bản vẽ [DrivoVehicleDamageMapArtwork].
String mapCheckpointCodeToDamageZone(String checkpointCode) {
  return switch (checkpointCode) {
    'FRONT' || 'FRONT_LEFT_CORNER' || 'FRONT_RIGHT_CORNER' => 'front',
    'REAR' || 'REAR_LEFT_CORNER' || 'REAR_RIGHT_CORNER' => 'rear',
    'LEFT_SIDE' || 'WHEEL_FRONT_LEFT' || 'WHEEL_REAR_LEFT' => 'left',
    'RIGHT_SIDE' || 'WHEEL_FRONT_RIGHT' || 'WHEEL_REAR_RIGHT' => 'right',
    'WINDSHIELD_MIRRORS' => 'roof',
    _ => 'interior',
  };
}

/// Danh sách 6 vùng chuẩn trên bản vẽ kiểm tra xe nhìn từ trên xuống.
const List<({String zoneId, String labelVi})> kHandoverDamageZones =
    <({String zoneId, String labelVi})>[
      (zoneId: 'front', labelVi: 'Đầu xe'),
      (zoneId: 'rear', labelVi: 'Đuôi xe'),
      (zoneId: 'left', labelVi: 'Hông trái'),
      (zoneId: 'right', labelVi: 'Hông phải'),
      (zoneId: 'roof', labelVi: 'Kính & Mái'),
      (zoneId: 'interior', labelVi: 'Nội thất'),
    ];

/// AppBar trắng phẳng chuẩn thương hiệu DRIVO cho màn hình Bàn giao 16+ điểm.
PreferredSizeWidget buildDrivoHandoverAppBar({
  required String title,
  required String subtitle,
  required String badgeLabel,
  required DrivoNoticeTone badgeTone,
  IconData? badgeIcon,
}) {
  return AppBar(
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
          title,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w800,
            color: DrivoCheckoutTokens.deepNavy,
            height: 1.15,
          ),
        ),
        Text(
          subtitle,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(
            fontSize: 11.5,
            fontWeight: FontWeight.w600,
            color: DrivoCheckoutTokens.mutedGray,
            height: 1.15,
          ),
        ),
      ],
    ),
    actions: <Widget>[
      Padding(
        padding: const EdgeInsets.only(right: 12),
        child: Center(
          child: DrivoTripStatusPill(
            label: badgeLabel,
            tone: badgeTone,
            icon: badgeIcon,
          ),
        ),
      ),
    ],
  );
}

/// Khung bọc nguyên vẹn thẻ [HandoverReportCard] (đã khóa Alchemist Golden)
/// trong lớp đổ bóng & viền trắng chuẩn DRIVO.
class HandoverFramedReportCard extends StatelessWidget {
  const HandoverFramedReportCard({required this.child, super.key});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        boxShadow: const <BoxShadow>[
          BoxShadow(
            color: Color(0x0D0F2336),
            blurRadius: 12,
            offset: Offset(0, 4),
          ),
        ],
      ),
      child: Theme(
        data: theme.copyWith(
          cardTheme: CardThemeData(
            color: DrivoCheckoutTokens.surfaceWhite,
            surfaceTintColor: Colors.transparent,
            elevation: 0,
            margin: EdgeInsets.zero,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
              side: const BorderSide(color: DrivoCheckoutTokens.cardBorder),
            ),
          ),
        ),
        child: child,
      ),
    );
  }
}

/// Khối bản vẽ kiểm tra xe tương tác ([DrivoVehicleDamageMapArtwork]) hiển thị
/// các góc đã chụp và cho phép chạm vùng để đối chiếu nhanh.
class HandoverDamageMapSection extends StatelessWidget {
  const HandoverDamageMapSection({
    required this.capturedCheckpointCodes,
    required this.selectedZone,
    required this.onZoneToggle,
    this.title = 'Sơ đồ kiểm tra 16+ điểm trực quan',
    super.key,
  });

  final Set<String> capturedCheckpointCodes;
  final String? selectedZone;
  final ValueChanged<String?> onZoneToggle;
  final String title;

  @override
  Widget build(BuildContext context) {
    final capturedZones = capturedCheckpointCodes
        .map(mapCheckpointCodeToDamageZone)
        .toSet();
    final highlightedZones = <String>{...capturedZones, ?selectedZone};

    return DrivoSectionCard(
      key: const Key('handover_damage_map_card'),
      title: title,
      subtitle: selectedZone == null
          ? 'Chạm từng vùng để làm nổi bật góc kiểm tra tương ứng'
          : 'Đang làm nổi bật vùng kiểm tra đã chọn (chạm lại để bỏ chọn)',
      icon: Icons.directions_car_filled_outlined,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          DrivoVehicleDamageMapArtwork(
            highlightedZones: highlightedZones,
            height: 132,
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: <Widget>[
              for (final zone in kHandoverDamageZones)
                _ZoneChip(
                  zoneId: zone.zoneId,
                  labelVi: zone.labelVi,
                  capturedCount: _countCapturedInZone(zone.zoneId),
                  totalCount: _countTotalInZone(zone.zoneId),
                  isSelected: selectedZone == zone.zoneId,
                  onTap: () => onZoneToggle(
                    selectedZone == zone.zoneId ? null : zone.zoneId,
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }

  int _countCapturedInZone(String zoneId) {
    return HandoverCheckpoint.required16Points
        .where(
          (p) =>
              mapCheckpointCodeToDamageZone(p.code) == zoneId &&
              capturedCheckpointCodes.contains(p.code),
        )
        .length;
  }

  int _countTotalInZone(String zoneId) {
    return HandoverCheckpoint.required16Points
        .where((p) => mapCheckpointCodeToDamageZone(p.code) == zoneId)
        .length;
  }
}

class _ZoneChip extends StatelessWidget {
  const _ZoneChip({
    required this.zoneId,
    required this.labelVi,
    required this.capturedCount,
    required this.totalCount,
    required this.isSelected,
    required this.onTap,
  });

  final String zoneId;
  final String labelVi;
  final int capturedCount;
  final int totalCount;
  final bool isSelected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final isComplete = totalCount > 0 && capturedCount >= totalCount;
    final Color bg = isSelected
        ? DrivoCheckoutTokens.iceTintBg
        : isComplete
        ? DrivoCheckoutTokens.emeraldSoftBg
        : DrivoCheckoutTokens.surfaceMuted;
    final Color border = isSelected
        ? DrivoCheckoutTokens.electricTeal
        : isComplete
        ? DrivoCheckoutTokens.emeraldSoftBorder
        : DrivoCheckoutTokens.cardBorder;
    final Color fg = isComplete
        ? DrivoCheckoutTokens.emeraldDark
        : DrivoCheckoutTokens.deepNavy;

    return Material(
      key: Key('handover_zone_chip_$zoneId'),
      color: bg,
      shape: StadiumBorder(
        side: BorderSide(color: border, width: isSelected ? 1.4 : 1.0),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              if (isComplete) ...<Widget>[
                const Icon(
                  Icons.check_circle_rounded,
                  size: 13,
                  color: DrivoCheckoutTokens.emeraldGreen,
                ),
                const SizedBox(width: 4),
              ],
              Text(
                '$labelVi ($capturedCount/$totalCount)',
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: isSelected || isComplete
                      ? FontWeight.w800
                      : FontWeight.w600,
                  color: fg,
                  height: 1.15,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
