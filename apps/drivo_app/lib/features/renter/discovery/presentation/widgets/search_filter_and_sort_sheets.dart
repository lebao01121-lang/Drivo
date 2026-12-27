import 'package:drivo_core/drivo_core.dart';
import 'package:drivo_design_system/drivo_design_system.dart';
import 'package:material_ui/material_ui.dart';

import '../../domain/discovery_entities.dart';

/// Kết quả chỉnh sửa nhanh điểm nhận xe & thời lượng thuê khối 24h trên `/r/search`.
final class SearchLocationDurationEditResult {
  const SearchLocationDurationEditResult({
    required this.pickupAddress,
    required this.rentalDays24h,
  });

  final String pickupAddress;
  final int rentalDays24h;
}

/// BottomSheet chọn tiêu chí sắp xếp (`Phù hợp nhất`, `Khoảng cách gần nhất`,
/// `Giá thấp đến cao`, `Giá cao đến thấp`, `Đánh giá cao nhất`).
Future<VehicleSearchSortOption?> showSearchSortSheet(
  BuildContext context, {
  required VehicleSearchSortOption currentSort,
}) {
  return showModalBottomSheet<VehicleSearchSortOption>(
    context: context,
    useRootNavigator: true,
    backgroundColor: DrivoSearchTokens.surfaceWhite,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
    ),
    builder: (sheetContext) {
      return SafeArea(
        top: false,
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              const _SheetDragHandle(),
              const SizedBox(height: 10),
              const Text(
                'Sắp xếp kết quả',
                key: Key('search_sort_sheet_title'),
                style: TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w800,
                  color: DrivoSearchTokens.deepNavy,
                ),
              ),
              const SizedBox(height: 8),
              for (final option in VehicleSearchSortOption.values)
                ListTile(
                  key: Key('search_sort_option_${option.name}'),
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 2,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  title: Text(
                    option.labelVi,
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: option == currentSort
                          ? FontWeight.w700
                          : FontWeight.w500,
                      color: option == currentSort
                          ? DrivoSearchTokens.electricTealDark
                          : DrivoSearchTokens.deepNavy,
                    ),
                  ),
                  subtitle: Text(
                    option.descriptionVi,
                    style: const TextStyle(
                      fontSize: 12,
                      color: DrivoSearchTokens.mutedGray,
                    ),
                  ),
                  trailing: option == currentSort
                      ? const Icon(
                          Icons.check_circle_rounded,
                          color: DrivoSearchTokens.electricTeal,
                        )
                      : const Icon(
                          Icons.radio_button_unchecked_rounded,
                          color: DrivoSearchTokens.outlineBorder,
                        ),
                  onTap: () => Navigator.of(sheetContext).pop(option),
                ),
            ],
          ),
        ),
      );
    },
  );
}

/// BottomSheet chỉnh sửa nhanh địa điểm nhận xe & số ngày thuê khối 24h.
Future<SearchLocationDurationEditResult?> showQuickLocationAndDurationSheet(
  BuildContext context, {
  required String currentAddress,
  required List<String> addressPresets,
  required int selectedDays,
}) {
  return showModalBottomSheet<SearchLocationDurationEditResult>(
    context: context,
    useRootNavigator: true,
    isScrollControlled: true,
    backgroundColor: DrivoSearchTokens.surfaceWhite,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
    ),
    builder: (sheetContext) {
      return _QuickLocationDurationSheet(
        currentAddress: currentAddress,
        addressPresets: addressPresets,
        selectedDays: selectedDays,
      );
    },
  );
}

class _QuickLocationDurationSheet extends StatefulWidget {
  const _QuickLocationDurationSheet({
    required this.currentAddress,
    required this.addressPresets,
    required this.selectedDays,
  });

  final String currentAddress;
  final List<String> addressPresets;
  final int selectedDays;

  @override
  State<_QuickLocationDurationSheet> createState() =>
      _QuickLocationDurationSheetState();
}

class _QuickLocationDurationSheetState
    extends State<_QuickLocationDurationSheet> {
  static const List<int> _dayOptions = <int>[1, 2, 3, 5, 7];
  static const Color _inputSurface = Color(0xFFF8FAFC);

  late final TextEditingController _searchController;
  late String _draftAddress;
  late int _draftDays;
  String _query = '';
  bool _isNearbyChipActive = false;

  @override
  void initState() {
    super.initState();
    _searchController = TextEditingController();
    _draftAddress = widget.currentAddress;
    _draftDays = widget.selectedDays;
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  String get _trimmedQuery => _query.trim();

  List<(int, String)> _filteredPresets() {
    final results = <(int, String)>[];
    for (var i = 0; i < widget.addressPresets.length; i++) {
      final preset = widget.addressPresets[i];
      if (_trimmedQuery.isEmpty ||
          matchesVietnameseSearchQuery(target: preset, query: _trimmedQuery)) {
        results.add((i, preset));
      }
    }
    return results;
  }

  void _clearSearch() {
    _searchController.clear();
    setState(() {
      _query = '';
    });
  }

  void _selectCurrentForegroundArea() {
    final fallbackAddress = widget.addressPresets.isNotEmpty
        ? widget.addressPresets.first
        : widget.currentAddress;
    _searchController.clear();
    setState(() {
      _query = '';
      _draftAddress = fallbackAddress;
      _isNearbyChipActive = true;
    });
  }

  void _applyQuickSuggestion({
    required String filterKeyword,
    required String matchKeyword,
  }) {
    String? matchedPreset;
    for (final preset in widget.addressPresets) {
      if (matchesVietnameseSearchQuery(target: preset, query: matchKeyword)) {
        matchedPreset = preset;
        break;
      }
    }
    if (matchedPreset == null && filterKeyword != matchKeyword) {
      for (final preset in widget.addressPresets) {
        if (matchesVietnameseSearchQuery(
          target: preset,
          query: filterKeyword,
        )) {
          matchedPreset = preset;
          break;
        }
      }
    }
    _searchController.value = TextEditingValue(
      text: filterKeyword,
      selection: TextSelection.collapsed(offset: filterKeyword.length),
    );
    setState(() {
      _query = filterKeyword;
      _isNearbyChipActive = false;
      if (matchedPreset != null) {
        _draftAddress = matchedPreset;
      }
    });
  }

  void _onSearchSubmitted(String rawValue) {
    final trimmed = rawValue.trim();
    if (trimmed.isEmpty) {
      return;
    }
    final matches = _filteredPresets();
    setState(() {
      _isNearbyChipActive = false;
      _draftAddress = matches.isNotEmpty ? matches.first.$2 : trimmed;
    });
  }

  @override
  Widget build(BuildContext context) {
    final viewInsetsBottom = MediaQuery.viewInsetsOf(context).bottom;
    final screenHeight = MediaQuery.sizeOf(context).height;
    final isKeyboardCompact = viewInsetsBottom > 100;
    final filteredPresets = _filteredPresets();
    final normalizedQuery = normalizeVietnameseSearchText(_trimmedQuery);
    final hasExactPresetMatch =
        normalizedQuery.isNotEmpty &&
        widget.addressPresets.any(
          (preset) => normalizeVietnameseSearchText(preset) == normalizedQuery,
        );
    final showCustomAddressTile =
        _trimmedQuery.isNotEmpty && !hasExactPresetMatch;

    return Padding(
      padding: EdgeInsets.only(bottom: viewInsetsBottom),
      child: SafeArea(
        top: false,
        child: ConstrainedBox(
          constraints: BoxConstraints(maxHeight: screenHeight * 0.86),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              const Padding(
                padding: EdgeInsets.only(top: 10),
                child: _SheetDragHandle(),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 8, 2),
                child: Row(
                  children: <Widget>[
                    const Expanded(
                      child: Text(
                        'Chỉnh sửa địa điểm & thời lượng thuê',
                        key: Key('search_quick_edit_sheet_title'),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 16.5,
                          fontWeight: FontWeight.w800,
                          letterSpacing: -0.2,
                          color: DrivoSearchTokens.deepNavy,
                        ),
                      ),
                    ),
                    IconButton(
                      key: const Key('search_quick_edit_close_btn'),
                      tooltip: 'Đóng',
                      visualDensity: VisualDensity.compact,
                      onPressed: () => Navigator.of(context).pop(),
                      icon: Container(
                        width: 30,
                        height: 30,
                        decoration: const BoxDecoration(
                          color: Color(0xFFF1F5F9),
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(
                          Icons.close_rounded,
                          size: 18,
                          color: DrivoSearchTokens.bodySlate,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              if (!isKeyboardCompact)
                const Padding(
                  padding: EdgeInsets.fromLTRB(16, 0, 16, 8),
                  child: Text(
                    'Tìm nhanh điểm nhận xe & chọn thời lượng khối 24h để cập nhật tổng giá.',
                    style: TextStyle(
                      fontSize: 12.5,
                      color: DrivoSearchTokens.mutedGray,
                    ),
                  ),
                ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 2, 16, 8),
                child: TextField(
                  key: const Key('sheet_location_search_field'),
                  controller: _searchController,
                  textInputAction: TextInputAction.search,
                  onChanged: (value) {
                    setState(() {
                      _query = value;
                      if (value.trim().isNotEmpty) {
                        _isNearbyChipActive = false;
                      }
                    });
                  },
                  onSubmitted: _onSearchSubmitted,
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w500,
                    color: DrivoSearchTokens.deepNavy,
                  ),
                  decoration: InputDecoration(
                    isDense: true,
                    filled: true,
                    fillColor: _inputSurface,
                    hintText: 'Tìm quận, phường, đường, sân bay...',
                    hintStyle: const TextStyle(
                      fontSize: 13.5,
                      color: DrivoSearchTokens.mutedGray,
                    ),
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 12,
                    ),
                    prefixIcon: const Icon(
                      Icons.search_rounded,
                      size: 21,
                      color: DrivoSearchTokens.electricTealDark,
                    ),
                    prefixIconConstraints: const BoxConstraints(
                      minWidth: 42,
                      minHeight: 42,
                    ),
                    suffixIcon: _query.isNotEmpty
                        ? IconButton(
                            key: const Key('sheet_location_search_clear'),
                            tooltip: 'Xóa từ khóa',
                            visualDensity: VisualDensity.compact,
                            onPressed: _clearSearch,
                            icon: const Icon(
                              Icons.close_rounded,
                              size: 18,
                              color: DrivoSearchTokens.mutedGray,
                            ),
                          )
                        : null,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: const BorderSide(
                        color: DrivoSearchTokens.outlineBorder,
                        width: 1.0,
                      ),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: const BorderSide(
                        color: DrivoSearchTokens.outlineBorder,
                        width: 1.0,
                      ),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: const BorderSide(
                        color: DrivoSearchTokens.electricTeal,
                        width: 1.6,
                      ),
                    ),
                  ),
                ),
              ),
              SizedBox(
                height: 36,
                child: ListView(
                  key: const Key('sheet_location_quick_chips'),
                  scrollDirection: Axis.horizontal,
                  clipBehavior: Clip.hardEdge,
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  children: <Widget>[
                    _LocationQuickChip(
                      key: const Key('sheet_quick_chip_nearby'),
                      label: 'Gần vị trí hiện tại',
                      icon: Icons.my_location_rounded,
                      isEmeraldAccent: true,
                      selected: _isNearbyChipActive,
                      onTap: _selectCurrentForegroundArea,
                    ),
                    const SizedBox(width: 8),
                    _LocationQuickChip(
                      key: const Key('sheet_quick_chip_airport'),
                      label: 'Sân bay TSN',
                      icon: Icons.flight_land_rounded,
                      selected: matchesVietnameseSearchQuery(
                        target: _draftAddress,
                        query: 'Sân bay',
                      ),
                      onTap: () => _applyQuickSuggestion(
                        filterKeyword: 'Sân bay',
                        matchKeyword: 'Sân bay Tân Sơn Nhất',
                      ),
                    ),
                    const SizedBox(width: 8),
                    _LocationQuickChip(
                      key: const Key('sheet_quick_chip_thaodien'),
                      label: 'Thảo Điền',
                      icon: Icons.place_outlined,
                      selected: matchesVietnameseSearchQuery(
                        target: _draftAddress,
                        query: 'Thảo Điền',
                      ),
                      onTap: () => _applyQuickSuggestion(
                        filterKeyword: 'Thảo Điền',
                        matchKeyword: 'Thảo Điền',
                      ),
                    ),
                    const SizedBox(width: 8),
                    _LocationQuickChip(
                      key: const Key('sheet_quick_chip_q1'),
                      label: 'Quận 1',
                      icon: Icons.place_outlined,
                      selected: matchesVietnameseSearchQuery(
                        target: _draftAddress,
                        query: 'Quận 1',
                      ),
                      onTap: () => _applyQuickSuggestion(
                        filterKeyword: 'Quận 1',
                        matchKeyword: 'Quận 1',
                      ),
                    ),
                    const SizedBox(width: 8),
                    _LocationQuickChip(
                      key: const Key('sheet_quick_chip_q7'),
                      label: 'Quận 7',
                      icon: Icons.place_outlined,
                      selected: matchesVietnameseSearchQuery(
                        target: _draftAddress,
                        query: 'Quận 7',
                      ),
                      onTap: () => _applyQuickSuggestion(
                        filterKeyword: 'Quận 7',
                        matchKeyword: 'Quận 7',
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 10),
              const Divider(height: 1, color: DrivoSearchTokens.cardBorder),
              Flexible(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: _trimmedQuery.isEmpty
                        ? <Widget>[
                            _buildDurationSection(),
                            const SizedBox(height: 14),
                            _buildAddressResultsSection(
                              filteredPresets: filteredPresets,
                              showCustomAddressTile: showCustomAddressTile,
                            ),
                          ]
                        : <Widget>[
                            _buildAddressResultsSection(
                              filteredPresets: filteredPresets,
                              showCustomAddressTile: showCustomAddressTile,
                            ),
                            const SizedBox(height: 16),
                            _buildDurationSection(),
                          ],
                  ),
                ),
              ),
              const Divider(height: 1, color: DrivoSearchTokens.cardBorder),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 10, 16, 14),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    Container(
                      key: const Key('search_edit_summary_banner'),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 8,
                      ),
                      decoration: BoxDecoration(
                        color: DrivoSearchTokens.activeChipBg.withValues(
                          alpha: 0.65,
                        ),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: DrivoSearchTokens.electricTeal.withValues(
                            alpha: 0.35,
                          ),
                        ),
                      ),
                      child: Row(
                        children: <Widget>[
                          const Icon(
                            Icons.location_on_rounded,
                            size: 16,
                            color: DrivoSearchTokens.electricTealDark,
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              'Nhận tại: $_draftAddress',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w600,
                                color: DrivoSearchTokens.deepNavy,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: DrivoSearchTokens.surfaceWhite,
                              borderRadius: BorderRadius.circular(20),
                              border: Border.all(
                                color: DrivoSearchTokens.electricTeal
                                    .withValues(alpha: 0.45),
                              ),
                            ),
                            child: Text(
                              '$_draftDays ngày • ${_draftDays * 24}h',
                              style: const TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                                color: DrivoSearchTokens.electricTealDark,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 10),
                    FilledButton(
                      key: const Key('search_edit_apply_btn'),
                      onPressed: () {
                        Navigator.of(context).pop(
                          SearchLocationDurationEditResult(
                            pickupAddress: _draftAddress,
                            rentalDays24h: _draftDays,
                          ),
                        );
                      },
                      style: FilledButton.styleFrom(
                        backgroundColor: DrivoSearchTokens.electricTeal,
                        foregroundColor: DrivoSearchTokens.surfaceWhite,
                        minimumSize: const Size(double.infinity, 46),
                        shape: const StadiumBorder(),
                      ),
                      child: const Text(
                        'Cập nhật tìm kiếm',
                        style: TextStyle(
                          fontSize: 14.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildDurationSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        const Text(
          'Thời lượng thuê (Khối 24h)',
          style: TextStyle(
            fontSize: 13.5,
            fontWeight: FontWeight.w700,
            color: DrivoSearchTokens.deepNavy,
          ),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: <Widget>[
            for (final days in _dayOptions)
              ChoiceChip(
                key: Key('search_edit_days_${days}d'),
                label: Text(
                  '$days ngày (${days * 24}h)',
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: _draftDays == days
                        ? FontWeight.w700
                        : FontWeight.w500,
                    color: _draftDays == days
                        ? DrivoSearchTokens.electricTealDark
                        : DrivoSearchTokens.deepNavy,
                  ),
                ),
                selected: _draftDays == days,
                showCheckmark: false,
                backgroundColor: DrivoSearchTokens.surfaceWhite,
                selectedColor: DrivoSearchTokens.activeChipBg,
                visualDensity: VisualDensity.compact,
                side: BorderSide(
                  color: _draftDays == days
                      ? DrivoSearchTokens.electricTeal
                      : DrivoSearchTokens.outlineBorder,
                  width: _draftDays == days ? 1.3 : 1.0,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                onSelected: (_) {
                  setState(() => _draftDays = days);
                },
              ),
          ],
        ),
      ],
    );
  }

  Widget _buildAddressResultsSection({
    required List<(int, String)> filteredPresets,
    required bool showCustomAddressTile,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Row(
          children: <Widget>[
            const Expanded(
              child: Text(
                'Điểm nhận / giao xe tận nơi',
                style: TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w700,
                  color: DrivoSearchTokens.deepNavy,
                ),
              ),
            ),
            if (_trimmedQuery.isNotEmpty)
              Text(
                '${filteredPresets.length} gợi ý',
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: DrivoSearchTokens.electricTealDark,
                ),
              ),
          ],
        ),
        const SizedBox(height: 8),
        if (showCustomAddressTile) ...<Widget>[
          _CustomAddressOptionTile(
            key: const Key('sheet_use_custom_address_tile'),
            query: _trimmedQuery,
            selected: _draftAddress == _trimmedQuery,
            onTap: () {
              setState(() {
                _draftAddress = _trimmedQuery;
                _isNearbyChipActive = false;
              });
            },
          ),
          const SizedBox(height: 8),
        ],
        if (filteredPresets.isEmpty)
          Container(
            key: const Key('sheet_location_empty_state'),
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: _inputSurface,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: DrivoSearchTokens.cardBorder),
            ),
            child: Row(
              children: <Widget>[
                const Icon(
                  Icons.location_searching_rounded,
                  size: 20,
                  color: DrivoSearchTokens.mutedGray,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'Không có địa điểm gợi ý khớp "$_trimmedQuery". Bạn có thể chọn "Sử dụng địa chỉ" ở trên để tìm xe quanh vị trí này.',
                    style: const TextStyle(
                      fontSize: 12.5,
                      height: 1.4,
                      color: DrivoSearchTokens.bodySlate,
                    ),
                  ),
                ),
              ],
            ),
          )
        else
          for (var idx = 0; idx < filteredPresets.length; idx++) ...<Widget>[
            _SearchAddressOptionTile(
              key: Key('search_edit_address_${filteredPresets[idx].$1}'),
              address: filteredPresets[idx].$2,
              selected: filteredPresets[idx].$2 == _draftAddress,
              onTap: () {
                setState(() {
                  _draftAddress = filteredPresets[idx].$2;
                  _isNearbyChipActive = false;
                });
              },
            ),
            if (idx < filteredPresets.length - 1) const SizedBox(height: 8),
          ],
      ],
    );
  }
}

class _LocationQuickChip extends StatelessWidget {
  const _LocationQuickChip({
    required this.label,
    required this.icon,
    required this.selected,
    required this.onTap,
    this.isEmeraldAccent = false,
    super.key,
  });

  final String label;
  final IconData icon;
  final bool selected;
  final bool isEmeraldAccent;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final bgColor = selected
        ? (isEmeraldAccent
              ? DrivoSearchTokens.evBadgeBg
              : DrivoSearchTokens.activeChipBg)
        : (isEmeraldAccent
              ? DrivoSearchTokens.evBadgeBg.withValues(alpha: 0.55)
              : const Color(0xFFF8FAFC));
    final borderColor = selected
        ? (isEmeraldAccent
              ? DrivoSearchTokens.emeraldGreen
              : DrivoSearchTokens.electricTeal)
        : (isEmeraldAccent
              ? DrivoSearchTokens.emeraldGreen.withValues(alpha: 0.45)
              : DrivoSearchTokens.cardBorder);
    final iconColor = isEmeraldAccent
        ? DrivoSearchTokens.emeraldGreen
        : (selected
              ? DrivoSearchTokens.electricTealDark
              : DrivoSearchTokens.bodySlate);
    final textColor = isEmeraldAccent
        ? DrivoSearchTokens.emeraldDark
        : (selected
              ? DrivoSearchTokens.electricTealDark
              : DrivoSearchTokens.deepNavy);

    return Material(
      color: bgColor,
      borderRadius: BorderRadius.circular(20),
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: borderColor, width: selected ? 1.2 : 1.0),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Icon(icon, size: 15, color: iconColor),
              const SizedBox(width: 5),
              Text(
                label,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: selected || isEmeraldAccent
                      ? FontWeight.w700
                      : FontWeight.w600,
                  color: textColor,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _CustomAddressOptionTile extends StatelessWidget {
  const _CustomAddressOptionTile({
    required this.query,
    required this.selected,
    required this.onTap,
    super.key,
  });

  final String query;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: selected
          ? DrivoSearchTokens.activeChipBg
          : const Color(0xFFF8FAFC),
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: DrivoSearchTokens.electricTeal,
              width: selected ? 1.4 : 1.0,
            ),
          ),
          child: Row(
            children: <Widget>[
              Container(
                width: 34,
                height: 34,
                decoration: const BoxDecoration(
                  color: DrivoSearchTokens.surfaceWhite,
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.add_location_alt_outlined,
                  size: 19,
                  color: DrivoSearchTokens.electricTealDark,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      'Sử dụng địa chỉ: "$query"',
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w700,
                        color: DrivoSearchTokens.deepNavy,
                      ),
                    ),
                    const SizedBox(height: 2),
                    const Text(
                      'Địa chỉ tùy chỉnh • Hỗ trợ giao nhận tận nơi',
                      style: TextStyle(
                        fontSize: 11.5,
                        color: DrivoSearchTokens.electricTealDark,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 6),
              Icon(
                selected
                    ? Icons.check_circle_rounded
                    : Icons.arrow_forward_ios_rounded,
                size: selected ? 20 : 14,
                color: DrivoSearchTokens.electricTeal,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SearchAddressOptionTile extends StatelessWidget {
  const _SearchAddressOptionTile({
    required this.address,
    required this.selected,
    required this.onTap,
    super.key,
  });

  final String address;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final isAirport = normalizeVietnameseSearchText(address)
        .contains('san bay');
    return Material(
      color: selected
          ? DrivoSearchTokens.activeChipBg
          : DrivoSearchTokens.surfaceWhite,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: selected
                  ? DrivoSearchTokens.electricTeal
                  : DrivoSearchTokens.cardBorder,
              width: selected ? 1.3 : 1.0,
            ),
          ),
          child: Row(
            children: <Widget>[
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  color: selected
                      ? DrivoSearchTokens.surfaceWhite
                      : const Color(0xFFF1F5F9),
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  isAirport
                      ? Icons.flight_land_rounded
                      : (selected
                            ? Icons.location_on_rounded
                            : Icons.location_on_outlined),
                  size: 18,
                  color: selected
                      ? DrivoSearchTokens.electricTeal
                      : DrivoSearchTokens.bodySlate,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      address,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 13.5,
                        fontWeight: selected
                            ? FontWeight.w700
                            : FontWeight.w500,
                        color: DrivoSearchTokens.deepNavy,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      isAirport
                          ? 'Sân bay • Giao nhận linh hoạt 24/7'
                          : 'Hỗ trợ giao xe tận nơi',
                      style: const TextStyle(
                        fontSize: 11.5,
                        color: DrivoSearchTokens.mutedGray,
                      ),
                    ),
                  ],
                ),
              ),
              if (selected) ...<Widget>[
                const SizedBox(width: 8),
                const Icon(
                  Icons.check_circle_rounded,
                  size: 20,
                  color: DrivoSearchTokens.electricTeal,
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// BottomSheet Bộ lọc nâng cao nhiều lớp (Số chỗ, Hộp số BR-01, Nhiên liệu,
/// Khoảng giá/ngày, Đặt nhanh Instant Book, Giao xe tận nơi).
Future<AdvancedSearchFilter?> showAdvancedSearchFilterSheet(
  BuildContext context, {
  required AdvancedSearchFilter currentFilter,
}) {
  const seatOptions = <(int?, String)>[
    (null, 'Tất cả'),
    (4, '4+ chỗ'),
    (5, '5+ chỗ'),
    (7, '7 chỗ'),
  ];
  const transmissionOptions = <(VehicleTransmission?, String)>[
    (null, 'Tất cả'),
    (VehicleTransmission.at, 'Tự động (AT)'),
    (VehicleTransmission.mt, 'Số sàn (MT)'),
  ];
  const fuelOptions = <(VehicleFuelType?, String)>[
    (null, 'Tất cả'),
    (VehicleFuelType.ev, 'Điện (EV)'),
    (VehicleFuelType.gasoline, 'Xăng'),
    (VehicleFuelType.diesel, 'Dầu'),
    (VehicleFuelType.hybrid, 'Hybrid'),
  ];
  const priceOptions = <(int?, String)>[
    (null, 'Tất cả'),
    (600000, '≤ 600k'),
    (900000, '≤ 900k'),
    (1200000, '≤ 1,2tr'),
    (2000000, '≤ 2tr'),
  ];

  return showModalBottomSheet<AdvancedSearchFilter>(
    context: context,
    useRootNavigator: true,
    isScrollControlled: true,
    backgroundColor: DrivoSearchTokens.surfaceWhite,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
    ),
    builder: (sheetContext) {
      var draft = currentFilter;
      return StatefulBuilder(
        builder: (context, setModalState) {
          return SafeArea(
            top: false,
            child: ConstrainedBox(
              constraints: BoxConstraints(
                maxHeight: MediaQuery.sizeOf(context).height * 0.84,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  const Padding(
                    padding: EdgeInsets.only(top: 12),
                    child: _SheetDragHandle(),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 10, 16, 8),
                    child: Row(
                      children: <Widget>[
                        const Expanded(
                          child: Text(
                            'Bộ lọc nâng cao',
                            key: Key('search_adv_filter_sheet_title'),
                            style: TextStyle(
                              fontSize: 17,
                              fontWeight: FontWeight.w800,
                              color: DrivoSearchTokens.deepNavy,
                            ),
                          ),
                        ),
                        TextButton(
                          key: const Key('search_adv_reset_btn'),
                          onPressed: () {
                            setModalState(
                              () => draft = AdvancedSearchFilter.empty,
                            );
                          },
                          child: const Text('Đặt lại'),
                        ),
                      ],
                    ),
                  ),
                  const Divider(height: 1, color: DrivoSearchTokens.cardBorder),
                  Flexible(
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: <Widget>[
                          const _FilterSectionLabel('Số chỗ ngồi'),
                          const SizedBox(height: 8),
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: <Widget>[
                              for (final opt in seatOptions)
                                ChoiceChip(
                                  key: Key(
                                    'search_adv_seats_${opt.$1 ?? 'all'}',
                                  ),
                                  label: Text(opt.$2),
                                  selected: draft.minSeats == opt.$1,
                                  selectedColor: DrivoSearchTokens.activeChipBg,
                                  side: BorderSide(
                                    color: draft.minSeats == opt.$1
                                        ? DrivoSearchTokens.electricTeal
                                        : DrivoSearchTokens.outlineBorder,
                                  ),
                                  onSelected: (_) {
                                    setModalState(() {
                                      draft = opt.$1 == null
                                          ? draft.copyWith(clearMinSeats: true)
                                          : draft.copyWith(minSeats: opt.$1);
                                    });
                                  },
                                ),
                            ],
                          ),
                          const SizedBox(height: 16),
                          const _FilterSectionLabel(
                            'Hộp số (Tương thích GPLX BR-01)',
                          ),
                          const SizedBox(height: 8),
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: <Widget>[
                              for (final opt in transmissionOptions)
                                ChoiceChip(
                                  key: Key(
                                    'search_adv_trans_${opt.$1?.name ?? 'all'}',
                                  ),
                                  label: Text(opt.$2),
                                  selected: draft.transmission == opt.$1,
                                  selectedColor: DrivoSearchTokens.activeChipBg,
                                  side: BorderSide(
                                    color: draft.transmission == opt.$1
                                        ? DrivoSearchTokens.electricTeal
                                        : DrivoSearchTokens.outlineBorder,
                                  ),
                                  onSelected: (_) {
                                    setModalState(() {
                                      draft = opt.$1 == null
                                          ? draft.copyWith(
                                              clearTransmission: true,
                                            )
                                          : draft.copyWith(
                                              transmission: opt.$1,
                                            );
                                    });
                                  },
                                ),
                            ],
                          ),
                          const SizedBox(height: 16),
                          const _FilterSectionLabel('Nhiên liệu'),
                          const SizedBox(height: 8),
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: <Widget>[
                              for (final opt in fuelOptions)
                                ChoiceChip(
                                  key: Key(
                                    'search_adv_fuel_${opt.$1?.name ?? 'all'}',
                                  ),
                                  label: Text(opt.$2),
                                  selected: draft.fuelType == opt.$1,
                                  selectedColor: DrivoSearchTokens.activeChipBg,
                                  side: BorderSide(
                                    color: draft.fuelType == opt.$1
                                        ? DrivoSearchTokens.electricTeal
                                        : DrivoSearchTokens.outlineBorder,
                                  ),
                                  onSelected: (_) {
                                    setModalState(() {
                                      draft = opt.$1 == null
                                          ? draft.copyWith(clearFuelType: true)
                                          : draft.copyWith(fuelType: opt.$1);
                                    });
                                  },
                                ),
                            ],
                          ),
                          const SizedBox(height: 16),
                          const _FilterSectionLabel('Khoảng giá tối đa / ngày'),
                          const SizedBox(height: 8),
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: <Widget>[
                              for (final opt in priceOptions)
                                ChoiceChip(
                                  key: Key(
                                    'search_adv_price_${opt.$1 ?? 'all'}',
                                  ),
                                  label: Text(opt.$2),
                                  selected:
                                      draft.maxDailyPrice?.amount == opt.$1,
                                  selectedColor: DrivoSearchTokens.activeChipBg,
                                  side: BorderSide(
                                    color: draft.maxDailyPrice?.amount == opt.$1
                                        ? DrivoSearchTokens.electricTeal
                                        : DrivoSearchTokens.outlineBorder,
                                  ),
                                  onSelected: (_) {
                                    setModalState(() {
                                      draft = opt.$1 == null
                                          ? draft.copyWith(
                                              clearMaxDailyPrice: true,
                                            )
                                          : draft.copyWith(
                                              maxDailyPrice: Money.vnd(opt.$1!),
                                            );
                                    });
                                  },
                                ),
                            ],
                          ),
                          const SizedBox(height: 14),
                          SwitchListTile(
                            key: const Key('search_adv_instant_book_switch'),
                            contentPadding: EdgeInsets.zero,
                            title: const Text(
                              'Đặt nhanh (Instant Book ⚡)',
                              style: TextStyle(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w600,
                                color: DrivoSearchTokens.deepNavy,
                              ),
                            ),
                            subtitle: const Text(
                              'Chỉ hiển thị xe đạt chuẩn sức khỏe lịch (BR-12)',
                              style: TextStyle(
                                fontSize: 11.5,
                                color: DrivoSearchTokens.mutedGray,
                              ),
                            ),
                            value: draft.instantBookOnly,
                            activeThumbColor: DrivoSearchTokens.surfaceWhite,
                            activeTrackColor: DrivoSearchTokens.electricTeal,
                            onChanged: (value) {
                              setModalState(
                                () => draft = draft.copyWith(
                                  instantBookOnly: value,
                                ),
                              );
                            },
                          ),
                          SwitchListTile(
                            key: const Key('search_adv_delivery_switch'),
                            contentPadding: EdgeInsets.zero,
                            title: const Text(
                              'Giao xe tận nơi',
                              style: TextStyle(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w600,
                                color: DrivoSearchTokens.deepNavy,
                              ),
                            ),
                            subtitle: const Text(
                              'Ưu tiên chủ xe hỗ trợ giao nhận linh hoạt tận nơi',
                              style: TextStyle(
                                fontSize: 11.5,
                                color: DrivoSearchTokens.mutedGray,
                              ),
                            ),
                            value: draft.deliveryOnly,
                            activeThumbColor: DrivoSearchTokens.surfaceWhite,
                            activeTrackColor: DrivoSearchTokens.electricTeal,
                            onChanged: (value) {
                              setModalState(
                                () =>
                                    draft = draft.copyWith(deliveryOnly: value),
                              );
                            },
                          ),
                        ],
                      ),
                    ),
                  ),
                  const Divider(height: 1, color: DrivoSearchTokens.cardBorder),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
                    child: SizedBox(
                      width: double.infinity,
                      height: 46,
                      child: FilledButton(
                        key: const Key('search_adv_apply_btn'),
                        onPressed: () => Navigator.of(sheetContext).pop(draft),
                        style: FilledButton.styleFrom(
                          backgroundColor: DrivoSearchTokens.electricTeal,
                          foregroundColor: DrivoSearchTokens.surfaceWhite,
                          shape: const StadiumBorder(),
                        ),
                        child: const Text(
                          'Áp dụng bộ lọc',
                          style: TextStyle(fontWeight: FontWeight.w700),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      );
    },
  );
}

class _FilterSectionLabel extends StatelessWidget {
  const _FilterSectionLabel(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      style: const TextStyle(
        fontSize: 13.5,
        fontWeight: FontWeight.w700,
        color: DrivoSearchTokens.deepNavy,
      ),
    );
  }
}

class _SheetDragHandle extends StatelessWidget {
  const _SheetDragHandle();

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Container(
        width: 40,
        height: 4,
        decoration: BoxDecoration(
          color: DrivoSearchTokens.outlineBorder,
          borderRadius: BorderRadius.circular(2),
        ),
      ),
    );
  }
}
