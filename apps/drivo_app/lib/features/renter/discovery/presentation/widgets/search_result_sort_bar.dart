import 'package:drivo_design_system/drivo_design_system.dart';
import 'package:material_ui/material_ui.dart';

import '../../domain/discovery_entities.dart';

/// Thanh đếm số lượng xe trống bên trái & nút mở bảng sắp xếp bên phải (`pad 16x10dp`).
class SearchResultSortBar extends StatelessWidget {
  const SearchResultSortBar({
    required this.resultCountLabel,
    required this.sortOption,
    required this.onTapSort,
    super.key,
  });

  final String resultCountLabel;
  final VehicleSearchSortOption sortOption;
  final VoidCallback onTapSort;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      child: Row(
        children: <Widget>[
          Expanded(
            child: Text(
              resultCountLabel,
              key: const Key('search_result_count_text'),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w500,
                color: DrivoSearchTokens.mutedGray,
              ),
            ),
          ),
          const SizedBox(width: 8),
          Material(
            color: Colors.transparent,
            child: InkWell(
              key: const Key('search_sort_btn'),
              borderRadius: BorderRadius.circular(8),
              onTap: onTapSort,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    const Icon(
                      Icons.sort_rounded,
                      size: 17,
                      color: DrivoSearchTokens.deepNavy,
                    ),
                    const SizedBox(width: 5),
                    Text(
                      sortOption.labelVi,
                      key: const Key('search_sort_label'),
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: DrivoSearchTokens.deepNavy,
                      ),
                    ),
                    const SizedBox(width: 2),
                    const Icon(
                      Icons.arrow_drop_down_rounded,
                      size: 18,
                      color: DrivoSearchTokens.deepNavy,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
