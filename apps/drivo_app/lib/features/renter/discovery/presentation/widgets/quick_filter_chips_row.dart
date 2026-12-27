import 'package:drivo_design_system/drivo_design_system.dart';
import 'package:material_ui/material_ui.dart';

import '../../domain/discovery_entities.dart';

/// Block 5 — Thanh 6 chip lọc nhanh cuộn ngang lọc trực tiếp băng chuyền xe gần bạn.
class QuickFilterChipsRow extends StatelessWidget {
  const QuickFilterChipsRow({
    required this.activeFilter,
    required this.onToggleFilter,
    super.key,
  });

  final QuickFilterTag? activeFilter;
  final ValueChanged<QuickFilterTag> onToggleFilter;

  static String chipKeyName(QuickFilterTag tag) => switch (tag) {
    QuickFilterTag.nearbyUnder2Km => 'quick_filter_nearby',
    QuickFilterTag.ev => 'quick_filter_ev',
    QuickFilterTag.zeroDeposit => 'quick_filter_zero_deposit',
    QuickFilterTag.instantBook => 'quick_filter_instant_book',
    QuickFilterTag.sevenSeats => 'quick_filter_seven_seats',
    QuickFilterTag.under600k => 'quick_filter_under_600k',
  };

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 14),
      child: SizedBox(
        height: 34,
        child: SingleChildScrollView(
          key: const Key('home_quick_filters_scroll'),
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Row(
            children: <Widget>[
              for (var index = 0; index < QuickFilterTag.values.length; index++)
                Builder(
                  builder: (context) {
                    final tag = QuickFilterTag.values[index];
                    final isSelected = activeFilter == tag;
                    return Padding(
                      padding: EdgeInsets.only(
                        right: index == QuickFilterTag.values.length - 1
                            ? 0
                            : 8,
                      ),
                      child: InkWell(
                        key: Key(chipKeyName(tag)),
                        borderRadius: BorderRadius.circular(17),
                        onTap: () => onToggleFilter(tag),
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 160),
                          padding: const EdgeInsets.symmetric(horizontal: 11),
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: isSelected
                                ? DrivoHomeTokens.activeChipFill
                                : DrivoHomeTokens.surfaceWhite,
                            borderRadius: BorderRadius.circular(17),
                            border: Border.all(
                              color: isSelected
                                  ? DrivoHomeTokens.electricTeal
                                  : DrivoHomeTokens.chipBorder,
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
                                  color: DrivoHomeTokens.deepNavy,
                                ),
                                const SizedBox(width: 4),
                              ],
                              Text(
                                tag.labelVi,
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: isSelected
                                      ? FontWeight.w600
                                      : FontWeight.w500,
                                  color: isSelected
                                      ? DrivoHomeTokens.deepNavy
                                      : DrivoHomeTokens.gasTagText,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    );
                  },
                ),
            ],
          ),
        ),
      ),
    );
  }
}
