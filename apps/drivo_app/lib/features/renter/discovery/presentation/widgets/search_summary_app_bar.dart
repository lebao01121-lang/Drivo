import 'package:drivo_design_system/drivo_design_system.dart';
import 'package:material_ui/material_ui.dart';

/// Thanh tóm tắt tìm kiếm trên cùng (nền `#FFFFFF`) cho `/r/search`:
/// - Hàng trên (`56dp`):
///   - Trái: nút quay lại `Trang chủ` (`/r/explore`),
///   - Giữa: ô viên thuốc tóm tắt địa điểm + ngày thuê khối 24h + bút sửa nhanh,
///   - Phải: nút bộ lọc nâng cao đa lớp (`Icons.tune_rounded`) kèm chấm đếm khi đang lọc.
/// - Hàng dưới (tùy chọn khi truyền [onSearchQueryChanged]):
///   - Thanh tìm kiếm từ khóa trực tiếp chuẩn nhận diện DRIVO (`TextField`,
///     nền `#F8FAFC`, viền `#CBD5E1` -> focus `#00A9C6`, nút xóa nhanh).
class SearchSummaryAppBar extends StatelessWidget {
  const SearchSummaryAppBar({
    required this.summaryText,
    required this.activeAdvancedFilterCount,
    required this.onTapBack,
    required this.onTapEditSummary,
    required this.onTapAdvancedFilter,
    this.keywordController,
    this.keywordFocusNode,
    this.searchQuery = '',
    this.onSearchQueryChanged,
    this.onClearSearchQuery,
    super.key,
  });

  final String summaryText;
  final int activeAdvancedFilterCount;
  final VoidCallback onTapBack;
  final VoidCallback onTapEditSummary;
  final VoidCallback onTapAdvancedFilter;
  final TextEditingController? keywordController;
  final FocusNode? keywordFocusNode;
  final String searchQuery;
  final ValueChanged<String>? onSearchQueryChanged;
  final VoidCallback? onClearSearchQuery;

  @override
  Widget build(BuildContext context) {
    final topBar = SizedBox(
      height: 56,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 6),
        child: Row(
          children: <Widget>[
            IconButton(
              key: const Key('search_back_btn'),
              tooltip: 'Quay lại',
              onPressed: onTapBack,
              visualDensity: VisualDensity.compact,
              icon: const Icon(
                Icons.arrow_back_rounded,
                size: 22,
                color: DrivoSearchTokens.deepNavy,
              ),
            ),
            const SizedBox(width: 2),
            Expanded(
              child: Material(
                color: DrivoSearchTokens.searchPillBg,
                borderRadius: BorderRadius.circular(20),
                child: InkWell(
                  key: const Key('search_summary_pill'),
                  borderRadius: BorderRadius.circular(20),
                  onTap: onTapEditSummary,
                  child: Container(
                    height: 40,
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(
                        color: DrivoSearchTokens.cardBorder,
                        width: 1.0,
                      ),
                    ),
                    child: Row(
                      children: <Widget>[
                        Expanded(
                          child: Text(
                            summaryText,
                            key: const Key('search_summary_pill_text'),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                              letterSpacing: -0.1,
                              color: DrivoSearchTokens.deepNavy,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        const Icon(
                          Icons.edit_outlined,
                          size: 16,
                          color: DrivoSearchTokens.bodySlate,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 2),
            Stack(
              clipBehavior: Clip.none,
              children: <Widget>[
                IconButton(
                  key: const Key('search_advanced_filter_btn'),
                  tooltip: 'Bộ lọc nâng cao',
                  onPressed: onTapAdvancedFilter,
                  visualDensity: VisualDensity.compact,
                  icon: const Icon(
                    Icons.tune_rounded,
                    size: 22,
                    color: DrivoSearchTokens.deepNavy,
                  ),
                ),
                if (activeAdvancedFilterCount > 0)
                  Positioned(
                    top: 5,
                    right: 5,
                    child: IgnorePointer(
                      child: Container(
                        key: const Key('search_advanced_filter_badge'),
                        constraints: const BoxConstraints(
                          minWidth: 16,
                          minHeight: 16,
                        ),
                        padding: const EdgeInsets.symmetric(horizontal: 4),
                        decoration: const BoxDecoration(
                          color: DrivoSearchTokens.electricTeal,
                          shape: BoxShape.circle,
                        ),
                        alignment: Alignment.center,
                        child: Text(
                          '$activeAdvancedFilterCount',
                          style: const TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.w700,
                            color: DrivoSearchTokens.surfaceWhite,
                            height: 1.0,
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );

    if (onSearchQueryChanged == null) {
      return ColoredBox(color: DrivoSearchTokens.surfaceWhite, child: topBar);
    }

    return ColoredBox(
      color: DrivoSearchTokens.surfaceWhite,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          topBar,
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 2, 16, 4),
            child: SearchKeywordInputBar(
              controller: keywordController,
              focusNode: keywordFocusNode,
              searchQuery: searchQuery,
              onChanged: onSearchQueryChanged!,
              onClear: onClearSearchQuery,
            ),
          ),
        ],
      ),
    );
  }
}

/// Ô nhập từ khóa tìm kiếm trực tiếp chuẩn nhận diện DRIVO trên `/r/search`
/// (chiều cao `42dp`, bo góc `13dp`, nền `#F8FAFC`, viền `#CBD5E1` -> focus `#00A9C6`).
class SearchKeywordInputBar extends StatelessWidget {
  const SearchKeywordInputBar({
    required this.searchQuery,
    required this.onChanged,
    this.controller,
    this.focusNode,
    this.onClear,
    super.key,
  });

  static const Color _inputSurface = Color(0xFFF8FAFC);

  final TextEditingController? controller;
  final FocusNode? focusNode;
  final String searchQuery;
  final ValueChanged<String> onChanged;
  final VoidCallback? onClear;

  @override
  Widget build(BuildContext context) {
    final hasQuery = searchQuery.isNotEmpty;
    final defaultBorder = OutlineInputBorder(
      borderRadius: BorderRadius.circular(13),
      borderSide: const BorderSide(
        color: DrivoSearchTokens.outlineBorder,
        width: 1.0,
      ),
    );
    final focusedBorder = OutlineInputBorder(
      borderRadius: BorderRadius.circular(13),
      borderSide: const BorderSide(
        color: DrivoSearchTokens.electricTeal,
        width: 1.6,
      ),
    );

    return SizedBox(
      height: 42,
      child: TextField(
        key: const Key('search_list_keyword_field'),
        controller: controller,
        focusNode: focusNode,
        textInputAction: TextInputAction.search,
        textAlignVertical: TextAlignVertical.center,
        onChanged: onChanged,
        onSubmitted: (_) => FocusScope.of(context).unfocus(),
        style: const TextStyle(
          fontSize: 13.5,
          fontWeight: FontWeight.w500,
          color: DrivoSearchTokens.deepNavy,
        ),
        decoration: InputDecoration(
          isDense: true,
          filled: true,
          fillColor: _inputSurface,
          hintText: 'Tìm tên xe, hãng xe, 7 chỗ, quận...',
          hintStyle: const TextStyle(
            fontSize: 13.5,
            fontWeight: FontWeight.w400,
            color: DrivoSearchTokens.mutedGray,
          ),
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 12,
            vertical: 10,
          ),
          prefixIcon: const Icon(
            Icons.search_rounded,
            size: 18,
            color: DrivoSearchTokens.electricTealDark,
          ),
          prefixIconConstraints: const BoxConstraints(
            minWidth: 38,
            minHeight: 38,
          ),
          suffixIcon: hasQuery
              ? IconButton(
                  key: const Key('search_list_keyword_clear'),
                  tooltip: 'Xóa từ khóa tìm kiếm',
                  visualDensity: VisualDensity.compact,
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(
                    minWidth: 36,
                    minHeight: 36,
                  ),
                  onPressed: () {
                    if (onClear != null) {
                      onClear!();
                    } else {
                      controller?.clear();
                      onChanged('');
                    }
                  },
                  icon: const Icon(
                    Icons.close_rounded,
                    size: 18,
                    color: DrivoSearchTokens.mutedGray,
                  ),
                )
              : null,
          suffixIconConstraints: const BoxConstraints(
            minWidth: 36,
            minHeight: 36,
          ),
          border: defaultBorder,
          enabledBorder: defaultBorder,
          focusedBorder: focusedBorder,
        ),
      ),
    );
  }
}
