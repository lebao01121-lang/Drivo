import 'package:drivo_design_system/drivo_design_system.dart';
import 'package:material_ui/material_ui.dart';

import '../../domain/discovery_entities.dart';

/// BottomSheet chọn khu vực phục vụ (TP. Hồ Chí Minh hoạt động chính, Hà Nội lộ trình V1.5).
Future<DiscoveryAreaOption?> showAreaSelectorSheet(
  BuildContext context, {
  required List<DiscoveryAreaOption> areas,
  required String selectedCityCode,
}) {
  return showModalBottomSheet<DiscoveryAreaOption>(
    context: context,
    useRootNavigator: true,
    isScrollControlled: true,
    backgroundColor: DrivoHomeTokens.surfaceWhite,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
    ),
    builder: (sheetContext) {
      final maxSheetHeight = MediaQuery.sizeOf(sheetContext).height * 0.82;
      return SafeArea(
        top: false,
        child: ConstrainedBox(
          constraints: BoxConstraints(maxHeight: maxSheetHeight),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                const _SheetHandle(),
                const SizedBox(height: 10),
                const Text(
                  'Chọn khu vực nhận xe',
                  key: Key('area_selector_sheet_title'),
                  style: TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                    color: DrivoHomeTokens.deepNavy,
                  ),
                ),
                const SizedBox(height: 4),
                const Text(
                  'DRIVO tập trung mật độ xe tự lái & xe điện cao nhất tại TP. Hồ Chí Minh.',
                  style: TextStyle(
                    fontSize: 12.5,
                    color: DrivoHomeTokens.mutedGray,
                  ),
                ),
                const SizedBox(height: 12),
                Flexible(
                  child: SingleChildScrollView(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: <Widget>[
                        for (final area in areas)
                          ListTile(
                            key: Key(
                              'area_option_${area.cityCode.toLowerCase()}',
                            ),
                            contentPadding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 2,
                            ),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                            leading: Icon(
                              Icons.location_city_rounded,
                              color: area.cityCode == selectedCityCode
                                  ? DrivoHomeTokens.electricTeal
                                  : DrivoHomeTokens.bodySlate,
                            ),
                            title: Row(
                              children: <Widget>[
                                Flexible(
                                  child: Text(
                                    area.displayName,
                                    style: const TextStyle(
                                      fontSize: 14,
                                      fontWeight: FontWeight.w700,
                                      color: DrivoHomeTokens.deepNavy,
                                    ),
                                  ),
                                ),
                                if (area.isRoadmapV15) ...<Widget>[
                                  const SizedBox(width: 8),
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 7,
                                      vertical: 2,
                                    ),
                                    decoration: BoxDecoration(
                                      color: DrivoHomeTokens.goldTagBg,
                                      borderRadius: BorderRadius.circular(8),
                                    ),
                                    child: const Text(
                                      'Lộ trình V1.5',
                                      style: TextStyle(
                                        fontSize: 10,
                                        fontWeight: FontWeight.w700,
                                        color: DrivoHomeTokens.goldTagText,
                                      ),
                                    ),
                                  ),
                                ],
                              ],
                            ),
                            subtitle: area.statusNoteVi == null
                                ? null
                                : Text(
                                    area.statusNoteVi!,
                                    style: const TextStyle(
                                      fontSize: 12,
                                      color: DrivoHomeTokens.mutedGray,
                                    ),
                                  ),
                            trailing: area.cityCode == selectedCityCode
                                ? const Icon(
                                    Icons.check_circle_rounded,
                                    color: DrivoHomeTokens.electricTeal,
                                  )
                                : null,
                            onTap: () => Navigator.of(sheetContext).pop(area),
                          ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    },
  );
}

/// BottomSheet chọn địa điểm nhận xe hoặc hỗ trợ giao xe tận nơi có thanh tìm kiếm trực tiếp.
Future<String?> showPickupLocationSheet(
  BuildContext context, {
  required String currentAddress,
  required List<String> presets,
}) {
  return showModalBottomSheet<String>(
    context: context,
    useRootNavigator: true,
    isScrollControlled: true,
    backgroundColor: DrivoHomeTokens.surfaceWhite,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
    ),
    builder: (sheetContext) {
      return _PickupLocationSheet(
        currentAddress: currentAddress,
        presets: presets,
      );
    },
  );
}

class _PickupLocationSheet extends StatefulWidget {
  const _PickupLocationSheet({
    required this.currentAddress,
    required this.presets,
  });

  final String currentAddress;
  final List<String> presets;

  @override
  State<_PickupLocationSheet> createState() => _PickupLocationSheetState();
}

class _PickupLocationSheetState extends State<_PickupLocationSheet> {
  static const Color _inputSurface = Color(0xFFF8FAFC);

  late final TextEditingController _searchController;
  late String _draftAddress;
  String _query = '';
  bool _isNearbyChipActive = false;

  @override
  void initState() {
    super.initState();
    _searchController = TextEditingController();
    _draftAddress = widget.currentAddress;
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  String get _trimmedQuery => _query.trim();

  List<(int, String)> _filteredPresets() {
    final results = <(int, String)>[];
    for (var i = 0; i < widget.presets.length; i++) {
      final preset = widget.presets[i];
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
    final nearestPreset = widget.presets.isNotEmpty
        ? widget.presets.first
        : widget.currentAddress;
    _searchController.clear();
    setState(() {
      _query = '';
      _draftAddress = nearestPreset;
      _isNearbyChipActive = true;
    });
  }

  void _applyQuickSuggestion({
    required String filterKeyword,
    required String matchKeyword,
  }) {
    String? matchedPreset;
    for (final preset in widget.presets) {
      if (matchesVietnameseSearchQuery(target: preset, query: matchKeyword)) {
        matchedPreset = preset;
        break;
      }
    }
    if (matchedPreset == null && filterKeyword != matchKeyword) {
      for (final preset in widget.presets) {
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

  void _submitCurrentSelection() {
    final matches = _filteredPresets();
    final target = _trimmedQuery.isNotEmpty && matches.isEmpty
        ? _trimmedQuery
        : _draftAddress;
    Navigator.of(context).pop(target);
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
        widget.presets.any(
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
                child: _SheetHandle(),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 8, 2),
                child: Row(
                  children: <Widget>[
                    const Expanded(
                      child: Text(
                        'Chọn điểm nhận / giao xe tận nơi',
                        key: Key('pickup_location_sheet_title'),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 16.5,
                          fontWeight: FontWeight.w800,
                          letterSpacing: -0.2,
                          color: DrivoHomeTokens.deepNavy,
                        ),
                      ),
                    ),
                    IconButton(
                      key: const Key('pickup_location_close_btn'),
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
                          color: DrivoHomeTokens.bodySlate,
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
                    'Vị trí chính xác xe P2P được bảo mật bán kính làm mờ trước khi đặt cọc.',
                    style: TextStyle(
                      fontSize: 12.5,
                      color: DrivoHomeTokens.mutedGray,
                    ),
                  ),
                ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 2, 16, 8),
                child: TextField(
                  key: const Key('home_pickup_search_field'),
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
                  onSubmitted: (rawValue) {
                    final trimmed = rawValue.trim();
                    if (trimmed.isEmpty) {
                      return;
                    }
                    final matches = _filteredPresets();
                    Navigator.of(context)
                        .pop(matches.isNotEmpty ? matches.first.$2 : trimmed);
                  },
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w500,
                    color: DrivoHomeTokens.deepNavy,
                  ),
                  decoration: InputDecoration(
                    isDense: true,
                    filled: true,
                    fillColor: _inputSurface,
                    hintText: 'Tìm quận, phường, đường, sân bay...',
                    hintStyle: const TextStyle(
                      fontSize: 13.5,
                      color: DrivoHomeTokens.mutedGray,
                    ),
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 12,
                    ),
                    prefixIcon: const Icon(
                      Icons.search_rounded,
                      size: 21,
                      color: DrivoHomeTokens.electricTealDark,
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
                              color: DrivoHomeTokens.mutedGray,
                            ),
                          )
                        : null,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: const BorderSide(
                        color: DrivoHomeTokens.chipBorder,
                        width: 1.0,
                      ),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: const BorderSide(
                        color: DrivoHomeTokens.chipBorder,
                        width: 1.0,
                      ),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: const BorderSide(
                        color: DrivoHomeTokens.electricTeal,
                        width: 1.6,
                      ),
                    ),
                  ),
                ),
              ),
              SizedBox(
                height: 36,
                child: ListView(
                  key: const Key('home_pickup_quick_chips'),
                  scrollDirection: Axis.horizontal,
                  clipBehavior: Clip.hardEdge,
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  children: <Widget>[
                    _HomeLocationQuickChip(
                      key: const Key('home_quick_chip_nearby'),
                      label: 'Gần vị trí hiện tại',
                      icon: Icons.my_location_rounded,
                      isEmeraldAccent: true,
                      selected: _isNearbyChipActive,
                      onTap: _selectCurrentForegroundArea,
                    ),
                    const SizedBox(width: 8),
                    _HomeLocationQuickChip(
                      key: const Key('home_quick_chip_airport'),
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
                    _HomeLocationQuickChip(
                      key: const Key('home_quick_chip_thaodien'),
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
                    _HomeLocationQuickChip(
                      key: const Key('home_quick_chip_q1'),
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
                    _HomeLocationQuickChip(
                      key: const Key('home_quick_chip_q7'),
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
              const Divider(height: 1, color: DrivoHomeTokens.cardBorder),
              Flexible(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
                  child: Column(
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
                                color: DrivoHomeTokens.deepNavy,
                              ),
                            ),
                          ),
                          if (_trimmedQuery.isNotEmpty)
                            Text(
                              '${filteredPresets.length} gợi ý',
                              style: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: DrivoHomeTokens.electricTealDark,
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      if (showCustomAddressTile) ...<Widget>[
                        _HomeCustomAddressTile(
                          key: const Key('sheet_use_custom_address_tile'),
                          query: _trimmedQuery,
                          onTap: () => Navigator.of(context).pop(_trimmedQuery),
                        ),
                        const SizedBox(height: 8),
                      ],
                      if (filteredPresets.isEmpty)
                        Container(
                          key: const Key('home_pickup_empty_state'),
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            color: _inputSurface,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: DrivoHomeTokens.cardBorder,
                            ),
                          ),
                          child: Row(
                            children: <Widget>[
                              const Icon(
                                Icons.location_searching_rounded,
                                size: 20,
                                color: DrivoHomeTokens.mutedGray,
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Text(
                                  'Không có điểm gợi ý khớp "$_trimmedQuery". Bạn có thể chọn "Sử dụng địa chỉ" ở trên để giao nhận xe tại vị trí này.',
                                  style: const TextStyle(
                                    fontSize: 12.5,
                                    height: 1.4,
                                    color: DrivoHomeTokens.bodySlate,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        )
                      else
                        for (
                          var idx = 0;
                          idx < filteredPresets.length;
                          idx++
                        ) ...<Widget>[
                          _HomePickupAddressTile(
                            key: Key(
                              'pickup_preset_${filteredPresets[idx].$1}',
                            ),
                            address: filteredPresets[idx].$2,
                            selected: filteredPresets[idx].$2 == _draftAddress,
                            onTap: () =>
                                Navigator.of(context)
                                    .pop(filteredPresets[idx].$2),
                          ),
                          if (idx < filteredPresets.length - 1)
                            const SizedBox(height: 8),
                        ],
                    ],
                  ),
                ),
              ),
              const Divider(height: 1, color: DrivoHomeTokens.cardBorder),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 10, 16, 14),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    Container(
                      key: const Key('home_pickup_summary_banner'),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 8,
                      ),
                      decoration: BoxDecoration(
                        color: DrivoHomeTokens.activeChipFill.withValues(
                          alpha: 0.65,
                        ),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: DrivoHomeTokens.electricTeal.withValues(
                            alpha: 0.35,
                          ),
                        ),
                      ),
                      child: Row(
                        children: <Widget>[
                          const Icon(
                            Icons.location_on_rounded,
                            size: 16,
                            color: DrivoHomeTokens.electricTealDark,
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              'Nhận tại: ${_trimmedQuery.isNotEmpty && filteredPresets.isEmpty ? _trimmedQuery : _draftAddress}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w600,
                                color: DrivoHomeTokens.deepNavy,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 10),
                    FilledButton(
                      key: const Key('home_pickup_apply_btn'),
                      onPressed: _submitCurrentSelection,
                      style: FilledButton.styleFrom(
                        backgroundColor: DrivoHomeTokens.electricTeal,
                        foregroundColor: DrivoHomeTokens.surfaceWhite,
                        minimumSize: const Size(double.infinity, 46),
                        shape: const StadiumBorder(),
                      ),
                      child: const Text(
                        'Xác nhận địa điểm',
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
}

class _HomeLocationQuickChip extends StatelessWidget {
  const _HomeLocationQuickChip({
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
              ? DrivoHomeTokens.evTagBg
              : DrivoHomeTokens.activeChipFill)
        : (isEmeraldAccent
              ? DrivoHomeTokens.evTagBg.withValues(alpha: 0.55)
              : const Color(0xFFF8FAFC));
    final borderColor = selected
        ? (isEmeraldAccent
              ? DrivoHomeTokens.emeraldGreen
              : DrivoHomeTokens.electricTeal)
        : (isEmeraldAccent
              ? DrivoHomeTokens.emeraldGreen.withValues(alpha: 0.45)
              : DrivoHomeTokens.cardBorder);
    final iconColor = isEmeraldAccent
        ? DrivoHomeTokens.emeraldGreen
        : (selected
              ? DrivoHomeTokens.electricTealDark
              : DrivoHomeTokens.bodySlate);
    final textColor = isEmeraldAccent
        ? DrivoHomeTokens.emeraldDark
        : (selected
              ? DrivoHomeTokens.electricTealDark
              : DrivoHomeTokens.deepNavy);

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

class _HomeCustomAddressTile extends StatelessWidget {
  const _HomeCustomAddressTile({
    required this.query,
    required this.onTap,
    super.key,
  });

  final String query;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: const Color(0xFFF8FAFC),
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: DrivoHomeTokens.electricTeal, width: 1.0),
          ),
          child: Row(
            children: <Widget>[
              Container(
                width: 34,
                height: 34,
                decoration: const BoxDecoration(
                  color: DrivoHomeTokens.surfaceWhite,
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.add_location_alt_outlined,
                  size: 19,
                  color: DrivoHomeTokens.electricTealDark,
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
                        color: DrivoHomeTokens.deepNavy,
                      ),
                    ),
                    const SizedBox(height: 2),
                    const Text(
                      'Địa chỉ tùy chỉnh • Hỗ trợ giao nhận tận nơi',
                      style: TextStyle(
                        fontSize: 11.5,
                        color: DrivoHomeTokens.electricTealDark,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 6),
              const Icon(
                Icons.arrow_forward_ios_rounded,
                size: 14,
                color: DrivoHomeTokens.electricTeal,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _HomePickupAddressTile extends StatelessWidget {
  const _HomePickupAddressTile({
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
          ? DrivoHomeTokens.activeChipFill
          : DrivoHomeTokens.surfaceWhite,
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
                  ? DrivoHomeTokens.electricTeal
                  : DrivoHomeTokens.cardBorder,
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
                      ? DrivoHomeTokens.surfaceWhite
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
                      ? DrivoHomeTokens.electricTeal
                      : DrivoHomeTokens.bodySlate,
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
                        color: DrivoHomeTokens.deepNavy,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      isAirport
                          ? 'Sân bay • Giao nhận linh hoạt 24/7'
                          : 'Hỗ trợ giao xe tận nơi',
                      style: const TextStyle(
                        fontSize: 11.5,
                        color: DrivoHomeTokens.mutedGray,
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
                  color: DrivoHomeTokens.electricTeal,
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// BottomSheet chọn số ngày thuê theo bội số khối 24h (1 / 2 / 3 / 5 / 7 ngày).
Future<int?> showDuration24hPickerSheet(
  BuildContext context, {
  required int selectedDays,
}) {
  const dayOptions = <int>[1, 2, 3, 5, 7];
  return showModalBottomSheet<int>(
    context: context,
    useRootNavigator: true,
    backgroundColor: DrivoHomeTokens.surfaceWhite,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
    ),
    builder: (sheetContext) {
      return SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              const _SheetHandle(),
              const SizedBox(height: 10),
              const Text(
                'Chọn thời gian thuê (Khối 24h)',
                key: Key('duration_picker_sheet_title'),
                style: TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w800,
                  color: DrivoHomeTokens.deepNavy,
                ),
              ),
              const SizedBox(height: 4),
              const Text(
                'Đơn giá DRIVO tính minh bạch theo từng khối 24 giờ, hỗ trợ nhận sớm và trả linh hoạt.',
                style: TextStyle(
                  fontSize: 12.5,
                  color: DrivoHomeTokens.mutedGray,
                ),
              ),
              const SizedBox(height: 14),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: <Widget>[
                  for (final days in dayOptions)
                    ChoiceChip(
                      key: Key('duration_option_${days}d'),
                      label: Text('$days ngày (${days * 24}h)'),
                      selected: selectedDays == days,
                      selectedColor: DrivoHomeTokens.activeChipFill,
                      side: BorderSide(
                        color: selectedDays == days
                            ? DrivoHomeTokens.electricTeal
                            : DrivoHomeTokens.chipBorder,
                      ),
                      onSelected: (_) => Navigator.of(sheetContext).pop(days),
                    ),
                ],
              ),
            ],
          ),
        ),
      );
    },
  );
}

/// BottomSheet giải thích lộ trình đối tác vận tải biển vàng cho `Có tài xế` & `Tiện chuyến`.
Future<void> showTransportRoadmapSheet(
  BuildContext context, {
  required ServiceMode mode,
  VoidCallback? onExplorePartnerService,
}) {
  final isChauffeur = mode == ServiceMode.chauffeur;
  final title = isChauffeur
      ? 'Có tài xế — Đối tác vận tải biển vàng'
      : 'Tiện chuyến — Thuê nguyên xe chiều rỗng';
  final description = isChauffeur
      ? 'Dịch vụ thuê xe có tài xế đang mở rộng cùng đối tác kinh doanh vận tải biển vàng có phù hiệu hợp chuẩn Nghị định 158/2024 và danh sách hành khách bắt buộc.'
      : 'Dịch vụ tiện chuyến nguyên xe (không ghép khách lẻ) kết nối các chuyến xe biển vàng quay đầu của đối tác vận tải được cấp phép.';

  return showModalBottomSheet<void>(
    context: context,
    useRootNavigator: true,
    backgroundColor: DrivoHomeTokens.surfaceWhite,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
    ),
    builder: (sheetContext) {
      return SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              const _SheetHandle(),
              const SizedBox(height: 12),
              Row(
                children: <Widget>[
                  Container(
                    width: 40,
                    height: 40,
                    decoration: const BoxDecoration(
                      color: DrivoHomeTokens.activeChipFill,
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      isChauffeur
                          ? Icons.person_pin_rounded
                          : Icons.commute_rounded,
                      color: DrivoHomeTokens.deepNavy,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      title,
                      key: const Key('transport_roadmap_sheet_title'),
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                        color: DrivoHomeTokens.deepNavy,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Text(
                description,
                style: const TextStyle(
                  fontSize: 13,
                  height: 1.45,
                  color: DrivoHomeTokens.bodySlate,
                ),
              ),
              const SizedBox(height: 16),
              Row(
                children: <Widget>[
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () => Navigator.of(sheetContext).pop(),
                      style: OutlinedButton.styleFrom(
                        shape: const StadiumBorder(),
                        side: const BorderSide(
                          color: DrivoHomeTokens.chipBorder,
                        ),
                      ),
                      child: const Text('Đóng'),
                    ),
                  ),
                  if (onExplorePartnerService != null) ...<Widget>[
                    const SizedBox(width: 10),
                    Expanded(
                      child: FilledButton(
                        key: const Key('transport_roadmap_open_btn'),
                        onPressed: () {
                          Navigator.of(sheetContext).pop();
                          onExplorePartnerService();
                        },
                        style: FilledButton.styleFrom(
                          backgroundColor: DrivoHomeTokens.electricTeal,
                          foregroundColor: DrivoHomeTokens.surfaceWhite,
                          shape: const StadiumBorder(),
                        ),
                        child: const Text('Xem tuyến đối tác'),
                      ),
                    ),
                  ],
                ],
              ),
            ],
          ),
        ),
      );
    },
  );
}

/// BottomSheet tư vấn thuê xe dài hạn theo tháng (`Thuê tháng`).
Future<void> showMonthlyRentalConsultationSheet(
  BuildContext context, {
  required String cityName,
}) {
  return showModalBottomSheet<void>(
    context: context,
    useRootNavigator: true,
    backgroundColor: DrivoHomeTokens.surfaceWhite,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
    ),
    builder: (sheetContext) {
      return SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              const _SheetHandle(),
              const SizedBox(height: 12),
              const Text(
                'Tư vấn Thuê xe theo tháng',
                key: Key('monthly_rental_sheet_title'),
                style: TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w800,
                  color: DrivoHomeTokens.deepNavy,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                'Gói thuê dài hạn 30 ngày tại $cityName bao gồm bảo dưỡng định kỳ, bảo hiểm vật chất MIC theo hợp đồng điện tử và hỗ trợ xuất hóa đơn VAT cho cá nhân/doanh nghiệp.',
                style: const TextStyle(
                  fontSize: 13,
                  height: 1.45,
                  color: DrivoHomeTokens.bodySlate,
                ),
              ),
              const SizedBox(height: 16),
              FilledButton(
                key: const Key('monthly_rental_confirm_btn'),
                onPressed: () => Navigator.of(sheetContext).pop(),
                style: FilledButton.styleFrom(
                  backgroundColor: DrivoHomeTokens.electricTeal,
                  foregroundColor: DrivoHomeTokens.surfaceWhite,
                  minimumSize: const Size(0, 46),
                  shape: const StadiumBorder(),
                ),
                child: const Text('Đăng ký nhận tư vấn gói tháng'),
              ),
            ],
          ),
        ),
      );
    },
  );
}

/// BottomSheet trung tâm thông báo ngắn gọn khi bấm chuông góc phải Header.
Future<void> showHomeNotificationsSheet(BuildContext context) {
  return showModalBottomSheet<void>(
    context: context,
    useRootNavigator: true,
    backgroundColor: DrivoHomeTokens.surfaceWhite,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
    ),
    builder: (sheetContext) {
      return SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              const _SheetHandle(),
              const SizedBox(height: 10),
              const Text(
                'Thông báo DRIVO',
                key: Key('home_notifications_sheet_title'),
                style: TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w800,
                  color: DrivoHomeTokens.deepNavy,
                ),
              ),
              const SizedBox(height: 10),
              const ListTile(
                contentPadding: EdgeInsets.zero,
                leading: CircleAvatar(
                  backgroundColor: DrivoHomeTokens.evTagBg,
                  child: Icon(
                    Icons.verified_user_rounded,
                    color: DrivoHomeTokens.emeraldDark,
                    size: 20,
                  ),
                ),
                title: Text(
                  'Đặc quyền DRIVO Zero Cọc đã sẵn sàng',
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700,
                    color: DrivoHomeTokens.deepNavy,
                  ),
                ),
                subtitle: Text(
                  'Hồ sơ tín nhiệm eKYC đạt 98/100 — bạn đủ điều kiện miễn thế chấp tiền mặt cho các xe hỗ trợ.',
                  style: TextStyle(
                    fontSize: 12,
                    color: DrivoHomeTokens.mutedGray,
                  ),
                ),
              ),
              const SizedBox(height: 8),
              OutlinedButton(
                onPressed: () => Navigator.of(sheetContext).pop(),
                style: OutlinedButton.styleFrom(shape: const StadiumBorder()),
                child: const Text('Đã hiểu'),
              ),
            ],
          ),
        ),
      );
    },
  );
}

class _SheetHandle extends StatelessWidget {
  const _SheetHandle();

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Container(
        width: 40,
        height: 4,
        decoration: BoxDecoration(
          color: DrivoHomeTokens.chipBorder,
          borderRadius: BorderRadius.circular(2),
        ),
      ),
    );
  }
}
