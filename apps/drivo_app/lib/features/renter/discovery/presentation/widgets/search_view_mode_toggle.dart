import 'package:drivo_design_system/drivo_design_system.dart';
import 'package:material_ui/material_ui.dart';

import '../../domain/discovery_entities.dart';

/// Thanh chuyển đổi chế độ xem dạng viên thuốc (`Danh sách` | `Bản đồ`).
class SearchViewModeToggle extends StatelessWidget {
  const SearchViewModeToggle({
    required this.viewMode,
    required this.onChanged,
    super.key,
  });

  final VehicleSearchViewMode viewMode;
  final ValueChanged<VehicleSearchViewMode> onChanged;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 6, 16, 0),
      child: Container(
        key: const Key('search_view_mode_segmented'),
        height: 42,
        padding: const EdgeInsets.all(3),
        decoration: BoxDecoration(
          color: DrivoSearchTokens.segmentedTrackBg,
          borderRadius: BorderRadius.circular(21),
          border: Border.all(color: DrivoSearchTokens.cardBorder, width: 1.0),
        ),
        child: Row(
          children: <Widget>[
            Expanded(
              child: _SegmentButton(
                key: const Key('search_view_mode_list'),
                icon: Icons.format_list_bulleted_rounded,
                label: VehicleSearchViewMode.list.labelVi,
                selected: viewMode == VehicleSearchViewMode.list,
                onTap: () => onChanged(VehicleSearchViewMode.list),
              ),
            ),
            Expanded(
              child: _SegmentButton(
                key: const Key('search_view_mode_map'),
                icon: Icons.map_outlined,
                label: VehicleSearchViewMode.map.labelVi,
                selected: viewMode == VehicleSearchViewMode.map,
                onTap: () => onChanged(VehicleSearchViewMode.map),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SegmentButton extends StatelessWidget {
  const _SegmentButton({
    required this.icon,
    required this.label,
    required this.selected,
    required this.onTap,
    super.key,
  });

  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final fgColor = selected
        ? DrivoSearchTokens.surfaceWhite
        : DrivoSearchTokens.bodySlate;

    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          curve: Curves.easeOutCubic,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: selected
                ? DrivoSearchTokens.electricTeal
                : Colors.transparent,
            borderRadius: BorderRadius.circular(18),
          ),
          padding: const EdgeInsets.symmetric(horizontal: 10),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Icon(icon, size: 17, color: fgColor),
              const SizedBox(width: 6),
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: selected ? FontWeight.w700 : FontWeight.w600,
                    color: fgColor,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
