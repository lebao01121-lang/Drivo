import 'package:drivo_design_system/drivo_design_system.dart';
import 'package:material_ui/material_ui.dart';

import '../../domain/discovery_entities.dart';

/// Thanh 7 chip lọc nhanh cuộn ngang được cắt gọn hoàn toàn bên trong khung màn hình
/// (`Clip.hardEdge`, lề ngang `16dp`, chiều cao `36dp`).
class SearchQuickFilterBar extends StatelessWidget {
  const SearchQuickFilterBar({
    required this.activeFilters,
    required this.onToggleFilter,
    super.key,
  });

  final Set<SearchQuickFilterTag> activeFilters;
  final ValueChanged<SearchQuickFilterTag> onToggleFilter;

  static String chipKeyName(SearchQuickFilterTag tag) => switch (tag) {
    SearchQuickFilterTag.nearbyUnder2Km => 'search_quick_chip_nearby',
    SearchQuickFilterTag.ev => 'search_quick_chip_ev',
    SearchQuickFilterTag.zeroDeposit => 'search_quick_chip_zero_deposit',
    SearchQuickFilterTag.instantBook => 'search_quick_chip_instant_book',
    SearchQuickFilterTag.sevenSeats => 'search_quick_chip_seven_seats',
    SearchQuickFilterTag.under600k => 'search_quick_chip_under_600k',
    SearchQuickFilterTag.automaticTransmission => 'search_quick_chip_auto',
  };

  @override
  Widget build(BuildContext context) {
    const tags = SearchQuickFilterTag.values;
    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: SizedBox(
        height: 36,
        child: ListView.separated(
          key: const Key('search_quick_filters_list'),
          scrollDirection: Axis.horizontal,
          clipBehavior: Clip.hardEdge,
          padding: const EdgeInsets.symmetric(horizontal: 16),
          itemCount: tags.length,
          separatorBuilder: (_, _) => const SizedBox(width: 8),
          itemBuilder: (context, index) {
            final tag = tags[index];
            final isSelected = activeFilters.contains(tag);
            return Material(
              color: Colors.transparent,
              child: InkWell(
                key: Key(chipKeyName(tag)),
                borderRadius: BorderRadius.circular(18),
                onTap: () => onToggleFilter(tag),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 150),
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: isSelected
                        ? DrivoSearchTokens.activeChipBg
                        : DrivoSearchTokens.surfaceWhite,
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(
                      color: isSelected
                          ? DrivoSearchTokens.electricTeal
                          : DrivoSearchTokens.outlineBorder,
                      width: isSelected ? 1.2 : 1.0,
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      if (isSelected) ...<Widget>[
                        const Icon(
                          Icons.check_rounded,
                          size: 14,
                          color: DrivoSearchTokens.electricTealDark,
                        ),
                        const SizedBox(width: 4),
                      ],
                      Text(
                        tag.labelVi,
                        style: TextStyle(
                          fontSize: 12.2,
                          fontWeight: isSelected
                              ? FontWeight.w600
                              : FontWeight.w500,
                          color: isSelected
                              ? DrivoSearchTokens.electricTealDark
                              : DrivoSearchTokens.bodyDark,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}
