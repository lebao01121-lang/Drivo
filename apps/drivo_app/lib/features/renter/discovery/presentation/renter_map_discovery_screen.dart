import 'dart:async';
import 'dart:math' as math;

import 'package:drivo_core/drivo_core.dart';
import 'package:drivo_design_system/drivo_design_system.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../app/env/app_env.dart';
import '../../../../core/config/system_config_provider.dart';
import '../../../../core/network/api_client_provider.dart';
import '../../../dev_poc_lab/poc2_map/map_adapter.dart';
import '../application/renter_home_notifier.dart';
import '../application/vehicle_search_list_notifier.dart';
import '../domain/discovery_entities.dart';

/// Màn hình Bản đồ khám phá xe Material 3 (`/r/map` — Tab 2 của Shell 5 tab):
/// Tái sử dụng trực tiếp [DrivoMapAdapter] / [VietmapSpatialClusterEngine] với:
/// - Thanh tìm kiếm tương tác DRIVO ghim trên cùng lọc tức thời không phân biệt dấu,
/// - Gom cụm không gian pin giá VNĐ theo mức zoom & đồng bộ ghim theo kết quả lọc,
/// - Vòng làm mờ vị trí P2P (BR-09) theo bán kính động `SystemConfig`,
/// - Bộ lọc nhanh EV / Miễn cọc / quận trung tâm & thẻ xem nhanh xe tối ưu 0 overflow ở 360dp+.
class RenterMapDiscoveryScreen extends ConsumerStatefulWidget {
  const RenterMapDiscoveryScreen({super.key});

  @override
  ConsumerState<RenterMapDiscoveryScreen> createState() =>
      _RenterMapDiscoveryScreenState();
}

class _RenterMapDiscoveryScreenState
    extends ConsumerState<RenterMapDiscoveryScreen> {
  late final ValueNotifier<MapCameraViewport> _viewportNotifier;
  late final DrivoMapAdapter _mapAdapter;
  late final TextEditingController _searchController;
  late final FocusNode _searchFocusNode;
  late List<MapVehiclePin> _clusterPins;
  String _searchQuery = '';
  bool _showP2pBlurZone = true;
  bool _evOnly = false;
  bool _zeroDepositOnly = false;
  int _selectedCardIndex = 0;
  double _zoomAtScaleStart = 12.6;
  Offset _lastFocalPoint = Offset.zero;
  List<MapClusterNode> _lastNodes = const <MapClusterNode>[];

  @override
  void initState() {
    super.initState();
    _viewportNotifier = ValueNotifier<MapCameraViewport>(
      MapCameraViewport.hcmcDefault(zoom: 12.6),
    );
    _searchController = TextEditingController();
    _searchFocusNode = FocusNode();
    final env = ref.read(appEnvProvider);
    final mapToken = ref.read(mapVendorTokenProvider);
    final config = ref.read(systemConfigProvider);

    _mapAdapter = VietmapSpatialClusterEngine(
      styleUrl: env.mapStyleUrl,
      vendorToken: mapToken,
    );
    _clusterPins = VietmapSpatialClusterEngine.generateHcmcVehicles(
      count: 240,
      renterServiceFeeRate: config.renterServiceFeeRate,
    );
  }

  @override
  void dispose() {
    _searchController.dispose();
    _searchFocusNode.dispose();
    _viewportNotifier.dispose();
    super.dispose();
  }

  bool get _hasActiveFilter =>
      _searchQuery.trim().isNotEmpty || _evOnly || _zeroDepositOnly;

  void _zoomBy(double delta) {
    _viewportNotifier.value = _viewportNotifier.value.copyWith(
      zoom: _viewportNotifier.value.zoom + delta,
    );
  }

  void _panToDistrict(double lat, double lng, {double zoom = 14.4}) {
    _viewportNotifier.value = _viewportNotifier.value.copyWith(
      center: GeoPoint(lat, lng),
      zoom: zoom,
    );
  }

  void _syncCameraToVehicles(
    List<VehicleSearchCardItem> vehicles, {
    required bool restoreDefaultWhenUnfiltered,
  }) {
    if (vehicles.isEmpty) {
      return;
    }
    if (restoreDefaultWhenUnfiltered && !_hasActiveFilter) {
      _viewportNotifier.value = MapCameraViewport.hcmcDefault(zoom: 12.6);
      return;
    }
    if (vehicles.length == 1) {
      final only = vehicles.first;
      _panToDistrict(only.latitude, only.longitude, zoom: 14.5);
      return;
    }
    var minLat = vehicles.first.latitude;
    var maxLat = vehicles.first.latitude;
    var minLng = vehicles.first.longitude;
    var maxLng = vehicles.first.longitude;
    for (final v in vehicles) {
      if (v.latitude < minLat) minLat = v.latitude;
      if (v.latitude > maxLat) maxLat = v.latitude;
      if (v.longitude < minLng) minLng = v.longitude;
      if (v.longitude > maxLng) maxLng = v.longitude;
    }
    final center = GeoPoint((minLat + maxLat) / 2, (minLng + maxLng) / 2);
    final requiredLatSpan = math.max((maxLat - minLat) * 1.8, 0.008);
    final requiredLngSpan = math.max((maxLng - minLng) * 1.8, 0.008) / 1.15;
    final neededLatSpan = math.max(requiredLatSpan, requiredLngSpan);
    final targetZoom = (math.log((360.0 * 0.55) / neededLatSpan) / math.ln2)
        .clamp(10.8, 14.5);
    _panToDistrict(center.latitude, center.longitude, zoom: targetZoom);
  }

  void _onSearchChanged(
    String value,
    List<VehicleSearchCardItem> baseVehicles,
  ) {
    final nextQuery = value;
    final nextFiltered = _filterVehicles(
      vehicles: baseVehicles,
      query: nextQuery,
      evOnly: _evOnly,
      zeroDepositOnly: _zeroDepositOnly,
    );
    setState(() {
      _searchQuery = nextQuery;
      _selectedCardIndex = 0;
    });
    if (nextQuery.trim().isEmpty && !_evOnly && !_zeroDepositOnly) {
      _viewportNotifier.value = MapCameraViewport.hcmcDefault(zoom: 12.6);
    } else {
      _syncCameraToVehicles(nextFiltered, restoreDefaultWhenUnfiltered: false);
    }
  }

  void _clearSearch(List<VehicleSearchCardItem> baseVehicles) {
    _searchController.clear();
    final remaining = _filterVehicles(
      vehicles: baseVehicles,
      query: '',
      evOnly: _evOnly,
      zeroDepositOnly: _zeroDepositOnly,
    );
    setState(() {
      _searchQuery = '';
      _selectedCardIndex = 0;
    });
    if (!_evOnly && !_zeroDepositOnly) {
      _viewportNotifier.value = MapCameraViewport.hcmcDefault(zoom: 12.6);
    } else {
      _syncCameraToVehicles(remaining, restoreDefaultWhenUnfiltered: false);
    }
  }

  void _clearFromEmptyState(List<VehicleSearchCardItem> baseVehicles) {
    _searchController.clear();
    final remainingWithChips = _filterVehicles(
      vehicles: baseVehicles,
      query: '',
      evOnly: _evOnly,
      zeroDepositOnly: _zeroDepositOnly,
    );
    final shouldResetChips = remainingWithChips.isEmpty;
    setState(() {
      _searchQuery = '';
      _selectedCardIndex = 0;
      if (shouldResetChips) {
        _evOnly = false;
        _zeroDepositOnly = false;
      }
    });
    if (shouldResetChips || (!_evOnly && !_zeroDepositOnly)) {
      _viewportNotifier.value = MapCameraViewport.hcmcDefault(zoom: 12.6);
    } else {
      _syncCameraToVehicles(
        remainingWithChips,
        restoreDefaultWhenUnfiltered: false,
      );
    }
  }

  void _toggleEvFilter(bool enabled, List<VehicleSearchCardItem> baseVehicles) {
    final nextFiltered = _filterVehicles(
      vehicles: baseVehicles,
      query: _searchQuery,
      evOnly: enabled,
      zeroDepositOnly: _zeroDepositOnly,
    );
    setState(() {
      _evOnly = enabled;
      _selectedCardIndex = 0;
    });
    if (!enabled && !_zeroDepositOnly && _searchQuery.trim().isEmpty) {
      _viewportNotifier.value = MapCameraViewport.hcmcDefault(zoom: 12.6);
    } else {
      _syncCameraToVehicles(nextFiltered, restoreDefaultWhenUnfiltered: false);
    }
  }

  void _toggleZeroDepositFilter(
    bool enabled,
    List<VehicleSearchCardItem> baseVehicles,
  ) {
    final nextFiltered = _filterVehicles(
      vehicles: baseVehicles,
      query: _searchQuery,
      evOnly: _evOnly,
      zeroDepositOnly: enabled,
    );
    setState(() {
      _zeroDepositOnly = enabled;
      _selectedCardIndex = 0;
    });
    if (!enabled && !_evOnly && _searchQuery.trim().isEmpty) {
      _viewportNotifier.value = MapCameraViewport.hcmcDefault(zoom: 12.6);
    } else {
      _syncCameraToVehicles(nextFiltered, restoreDefaultWhenUnfiltered: false);
    }
  }

  List<VehicleSearchCardItem> _filterVehicles({
    required List<VehicleSearchCardItem> vehicles,
    required String query,
    required bool evOnly,
    required bool zeroDepositOnly,
  }) {
    final normalizedQuery = _normalizeVietnamese(query);
    final tokens = _tokenizeSearchQuery(normalizedQuery);

    return vehicles
        .where((vehicle) {
          if (evOnly && vehicle.fuelType != VehicleFuelType.ev) {
            return false;
          }
          if (zeroDepositOnly && !vehicle.isZeroDepositEligible) {
            return false;
          }
          if (tokens.isEmpty) {
            return true;
          }
          final corpus = _buildSearchCorpus(vehicle);
          for (final token in tokens) {
            if (!_tokenMatchesCorpus(token, corpus)) {
              return false;
            }
          }
          return true;
        })
        .toList(growable: false);
  }

  MapVehiclePin _toMapPin(VehicleSearchCardItem vehicle) {
    return MapVehiclePin(
      id: vehicle.id,
      title: vehicle.displayTitle,
      district: vehicle.district,
      latitude: vehicle.latitude,
      longitude: vehicle.longitude,
      dailyAllInVnd: vehicle.dailyAllInPrice.amount,
      isP2p: vehicle.isP2pBlurred,
      transmission: vehicle.transmission.name.toUpperCase(),
      fuelType: vehicle.fuelType.name.toUpperCase(),
      instantBook: vehicle.canInstantBook,
    );
  }

  void _handleMapTap(
    Offset tapPosition,
    Size size,
    List<VehicleSearchCardItem> vehicles,
  ) {
    final viewport = _viewportNotifier.value;
    MapClusterNode? closest;
    double bestDistSq = 36 * 36;

    for (final node in _lastNodes) {
      final pos = _projectToCanvas(
        node.latitude,
        node.longitude,
        viewport,
        size,
      );
      final dx = pos.dx - tapPosition.dx;
      final dy = pos.dy - tapPosition.dy;
      final distSq = dx * dx + dy * dy;
      if (distSq < bestDistSq) {
        bestDistSq = distSq;
        closest = node;
      }
    }

    if (closest == null) {
      return;
    }

    if (closest.isCluster) {
      _panToDistrict(
        closest.latitude,
        closest.longitude,
        zoom: math.min(viewport.zoom + 1.5, 15.2),
      );
      return;
    }

    if (vehicles.isNotEmpty) {
      final matchedIdx = vehicles.indexWhere(
        (v) => v.id == closest!.singleVehicle?.id,
      );
      setState(() {
        _selectedCardIndex = matchedIdx >= 0
            ? matchedIdx
            : (_selectedCardIndex + 1) % vehicles.length;
      });
    }
  }

  Offset _projectToCanvas(
    double lat,
    double lng,
    MapCameraViewport viewport,
    Size size,
  ) {
    final bounds = viewport.bounds;
    final nx = (lng - bounds.minLng) / (bounds.maxLng - bounds.minLng);
    final ny = (bounds.maxLat - lat) / (bounds.maxLat - bounds.minLat);
    return Offset(nx * size.width, ny * size.height);
  }

  DrivoCarIllustrationKind _mapIllustration(VehicleIllustrationKey key) =>
      switch (key) {
        VehicleIllustrationKey.vf6BlueSuv =>
          DrivoCarIllustrationKind.vf6BlueSuv,
        VehicleIllustrationKey.vf3YellowMiniSuv =>
          DrivoCarIllustrationKind.vf3YellowMiniSuv,
        VehicleIllustrationKey.cx5WhiteCrossover =>
          DrivoCarIllustrationKind.cx5WhiteCrossover,
      };

  @override
  Widget build(BuildContext context) {
    final homeState = ref.watch(renterHomeNotifierProvider);
    final searchState = ref.watch(vehicleSearchListNotifierProvider);
    final config = ref.watch(systemConfigProvider);
    final criteria = homeState.criteria;
    final blurRadiusMeters = config.p2pPrivacyBlurRadiusMeters > 0
        ? config.p2pPrivacyBlurRadiusMeters
        : 500;
    final targetCity = criteria.cityCode.trim().toUpperCase();
    final cityVehicles = searchState.allVehicles
        .where(
          (v) => targetCity.isEmpty || v.cityCode.toUpperCase() == targetCity,
        )
        .toList(growable: false);
    final baseVehicles = cityVehicles.isNotEmpty
        ? cityVehicles
        : searchState.allVehicles;
    final filteredVehicles = _filterVehicles(
      vehicles: baseVehicles,
      query: _searchQuery,
      evOnly: _evOnly,
      zeroDepositOnly: _zeroDepositOnly,
    );
    final safeSelectedIndex = filteredVehicles.isNotEmpty
        ? _selectedCardIndex % filteredVehicles.length
        : 0;
    final selectedVehicle = filteredVehicles.isNotEmpty
        ? filteredVehicles[safeSelectedIndex]
        : null;

    final catalogPins = filteredVehicles.map(_toMapPin).toList(growable: false);
    final visiblePins = _hasActiveFilter
        ? catalogPins
        : (targetCity == 'SGN' || targetCity.isEmpty
              ? <MapVehiclePin>[...catalogPins, ..._clusterPins]
              : catalogPins);
    final selectedPoint = selectedVehicle != null
        ? GeoPoint(selectedVehicle.latitude, selectedVehicle.longitude)
        : const GeoPoint(10.7872, 106.7498);

    return Material(
      color: DrivoHomeTokens.surfaceWhite,
      child: SafeArea(
        bottom: false,
        child: Column(
          children: <Widget>[
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 6),
              child: Row(
                children: <Widget>[
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          'Bản đồ xe tự lái · ${criteria.cityName}',
                          key: const Key('renter_map_title'),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w800,
                            color: DrivoHomeTokens.deepNavy,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '${criteria.rentalDays24h} ngày · Làm mờ P2P ${blurRadiusMeters}m trước cọc',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 12,
                            color: DrivoHomeTokens.mutedGray,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  OutlinedButton.icon(
                    key: const Key('renter_map_back_home_btn'),
                    onPressed: () => context.go('/r/explore'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: DrivoHomeTokens.deepNavy,
                      side: const BorderSide(color: DrivoHomeTokens.chipBorder),
                      shape: const StadiumBorder(),
                      visualDensity: VisualDensity.compact,
                      padding: const EdgeInsets.symmetric(horizontal: 10),
                    ),
                    icon: const Icon(Icons.view_list_rounded, size: 16),
                    label: const Text('Danh sách'),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 2, 16, 8),
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: const Color(0xFFFFFFFF),
                  borderRadius: BorderRadius.circular(16),
                  boxShadow: const <BoxShadow>[
                    BoxShadow(
                      color: Color(0x140F2336),
                      blurRadius: 12,
                      offset: Offset(0, 4),
                    ),
                  ],
                ),
                child: TextField(
                  key: const Key('map_discovery_search_field'),
                  controller: _searchController,
                  focusNode: _searchFocusNode,
                  textInputAction: TextInputAction.search,
                  onChanged: (value) => _onSearchChanged(value, baseVehicles),
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w500,
                    color: DrivoHomeTokens.deepNavy,
                  ),
                  decoration: InputDecoration(
                    filled: true,
                    fillColor: const Color(0xFFFFFFFF),
                    isDense: true,
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 11,
                    ),
                    hintText: 'Tìm xe, khu vực, Quận 2, VinFast...',
                    hintStyle: const TextStyle(
                      fontSize: 13.5,
                      color: DrivoHomeTokens.mutedGray,
                      fontWeight: FontWeight.w400,
                    ),
                    prefixIcon: const Icon(
                      Icons.search_rounded,
                      size: 20,
                      color: Color(0xFF008BA3),
                    ),
                    prefixIconConstraints: const BoxConstraints(
                      minWidth: 42,
                      minHeight: 42,
                    ),
                    suffixIcon: _searchQuery.isNotEmpty
                        ? IconButton(
                            key: const Key('map_discovery_search_clear'),
                            tooltip: 'Xóa từ khóa',
                            padding: EdgeInsets.zero,
                            visualDensity: VisualDensity.compact,
                            icon: const Icon(
                              Icons.close_rounded,
                              size: 18,
                              color: DrivoHomeTokens.bodySlate,
                            ),
                            onPressed: () => _clearSearch(baseVehicles),
                          )
                        : null,
                    suffixIconConstraints: const BoxConstraints(
                      minWidth: 40,
                      minHeight: 40,
                    ),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(16),
                      borderSide: const BorderSide(
                        color: Color(0xFFE2E8F0),
                        width: 1.0,
                      ),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(16),
                      borderSide: const BorderSide(
                        color: Color(0xFFE2E8F0),
                        width: 1.0,
                      ),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(16),
                      borderSide: const BorderSide(
                        color: Color(0xFF00A9C6),
                        width: 1.6,
                      ),
                    ),
                  ),
                ),
              ),
            ),
            SizedBox(
              height: 36,
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Row(
                  children: <Widget>[
                    FilterChip(
                      key: const Key('renter_map_p2p_blur_chip'),
                      visualDensity: VisualDensity.compact,
                      materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      labelPadding: const EdgeInsets.symmetric(horizontal: 4),
                      labelStyle: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                      selectedColor: DrivoHomeTokens.activeChipFill,
                      side: BorderSide(
                        color: _showP2pBlurZone
                            ? DrivoHomeTokens.electricTeal
                            : DrivoHomeTokens.chipBorder,
                      ),
                      label: Text('Mờ P2P ${blurRadiusMeters}m'),
                      selected: _showP2pBlurZone,
                      onSelected: (value) {
                        setState(() {
                          _showP2pBlurZone = value;
                        });
                      },
                    ),
                    const SizedBox(width: 6),
                    FilterChip(
                      key: const Key('renter_map_ev_filter_chip'),
                      visualDensity: VisualDensity.compact,
                      materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      labelPadding: const EdgeInsets.symmetric(horizontal: 4),
                      labelStyle: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                      selectedColor: DrivoHomeTokens.activeChipFill,
                      side: BorderSide(
                        color: _evOnly
                            ? DrivoHomeTokens.electricTeal
                            : DrivoHomeTokens.chipBorder,
                      ),
                      label: const Text('Xe điện EV ⚡'),
                      selected: _evOnly,
                      onSelected: (value) =>
                          _toggleEvFilter(value, baseVehicles),
                    ),
                    const SizedBox(width: 6),
                    FilterChip(
                      key: const Key('renter_map_zero_deposit_chip'),
                      visualDensity: VisualDensity.compact,
                      materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      labelPadding: const EdgeInsets.symmetric(horizontal: 4),
                      labelStyle: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                      selectedColor: DrivoHomeTokens.activeChipFill,
                      side: BorderSide(
                        color: _zeroDepositOnly
                            ? DrivoHomeTokens.electricTeal
                            : DrivoHomeTokens.chipBorder,
                      ),
                      label: const Text('Miễn cọc'),
                      selected: _zeroDepositOnly,
                      onSelected: (value) =>
                          _toggleZeroDepositFilter(value, baseVehicles),
                    ),
                    for (final preset
                        in const <(String, double, double, double)>[
                          ('Quận 2 / Thủ Đức', 10.7872, 106.7498, 14.2),
                          ('Quận 1', 10.7757, 106.7004, 14.5),
                          ('Quận 7', 10.7340, 106.7218, 14.3),
                          ('Toàn TP.HCM', 10.7769, 106.7009, 12.2),
                        ]) ...<Widget>[
                      const SizedBox(width: 6),
                      ActionChip(
                        visualDensity: VisualDensity.compact,
                        materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        side: const BorderSide(
                          color: DrivoHomeTokens.chipBorder,
                        ),
                        label: Text(preset.$1),
                        onPressed: () => _panToDistrict(
                          preset.$2,
                          preset.$3,
                          zoom: preset.$4,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
            const SizedBox(height: 8),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(16),
                  child: LayoutBuilder(
                    builder: (context, constraints) {
                      final mapSize = Size(
                        constraints.maxWidth,
                        constraints.maxHeight,
                      );
                      return Stack(
                        children: <Widget>[
                          Semantics(
                            container: true,
                            label:
                                'Bản đồ hiển thị ${visiblePins.length} vị trí xe',
                            child: GestureDetector(
                              key: const Key('renter_map_canvas'),
                              onScaleStart: (details) {
                                _zoomAtScaleStart =
                                    _viewportNotifier.value.zoom;
                                _lastFocalPoint = details.localFocalPoint;
                              },
                              onScaleUpdate: (details) {
                                final current = _viewportNotifier.value;
                                final delta =
                                    details.localFocalPoint - _lastFocalPoint;
                                _lastFocalPoint = details.localFocalPoint;
                                final bounds = current.bounds;
                                final lngPerPx =
                                    (bounds.maxLng - bounds.minLng) /
                                    math.max(1.0, mapSize.width);
                                final latPerPx =
                                    (bounds.maxLat - bounds.minLat) /
                                    math.max(1.0, mapSize.height);
                                final nextZoom =
                                    (_zoomAtScaleStart +
                                            math.log(details.scale) / math.ln2)
                                        .clamp(10.5, 16.5);
                                final rawLat =
                                    current.center.latitude +
                                    delta.dy * latPerPx;
                                final rawLng =
                                    current.center.longitude -
                                    delta.dx * lngPerPx;
                                final nextCenter =
                                    targetCity == 'SGN' || targetCity.isEmpty
                                    ? GeoPoint(
                                        rawLat.clamp(10.55, 11.02),
                                        rawLng.clamp(106.45, 106.95),
                                      )
                                    : GeoPoint(rawLat, rawLng);
                                _viewportNotifier.value = current.copyWith(
                                  center: nextCenter,
                                  zoom: nextZoom,
                                );
                              },
                              onTapUp: (details) => _handleMapTap(
                                details.localPosition,
                                mapSize,
                                filteredVehicles,
                              ),
                              child: RepaintBoundary(
                                child:
                                    ValueListenableBuilder<MapCameraViewport>(
                                      valueListenable: _viewportNotifier,
                                      builder: (context, viewport, _) {
                                        final nodes = _mapAdapter
                                            .clusterForViewport(
                                              vehicles: visiblePins,
                                              viewport: viewport,
                                            );
                                        _lastNodes = nodes;
                                        final nodesSignature = nodes
                                            .map((n) => '${n.id}:${n.count}')
                                            .join('|');
                                        return CustomPaint(
                                          size: mapSize,
                                          painter: _RenterDiscoveryMapPainter(
                                            viewport: viewport,
                                            nodes: nodes,
                                            nodesSignature: nodesSignature,
                                            selectedVehicleId:
                                                selectedVehicle?.id,
                                            selectedPoint: selectedPoint,
                                            showP2pBlurZone:
                                                _showP2pBlurZone &&
                                                selectedVehicle != null &&
                                                selectedVehicle.isP2pBlurred,
                                            blurRadiusMeters: blurRadiusMeters,
                                          ),
                                        );
                                      },
                                    ),
                              ),
                            ),
                          ),
                          Positioned(
                            top: 10,
                            right: 10,
                            child: Column(
                              children: <Widget>[
                                _MapCircleControl(
                                  key: const Key('renter_map_zoom_in'),
                                  icon: Icons.add_rounded,
                                  onPressed: () => _zoomBy(1.0),
                                ),
                                const SizedBox(height: 6),
                                _MapCircleControl(
                                  key: const Key('renter_map_zoom_out'),
                                  icon: Icons.remove_rounded,
                                  onPressed: () => _zoomBy(-1.0),
                                ),
                              ],
                            ),
                          ),
                          Positioned(
                            top: 10,
                            left: 10,
                            right: 56,
                            child: Align(
                              alignment: Alignment.topLeft,
                              child: _hasActiveFilter
                                  ? Container(
                                      key: const Key(
                                        'map_discovery_result_count_pill',
                                      ),
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 11,
                                        vertical: 6,
                                      ),
                                      decoration: BoxDecoration(
                                        color: DrivoHomeTokens.surfaceWhite
                                            .withValues(alpha: 0.96),
                                        borderRadius: BorderRadius.circular(14),
                                        border: Border.all(
                                          color: filteredVehicles.isEmpty
                                              ? const Color(0xFFE2E8F0)
                                              : DrivoHomeTokens.electricTeal,
                                          width: 1.2,
                                        ),
                                        boxShadow: const <BoxShadow>[
                                          BoxShadow(
                                            color: Color(0x180F2336),
                                            blurRadius: 8,
                                            offset: Offset(0, 3),
                                          ),
                                        ],
                                      ),
                                      child: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: <Widget>[
                                          Icon(
                                            filteredVehicles.isEmpty
                                                ? Icons.search_off_rounded
                                                : Icons.location_on_rounded,
                                            size: 14,
                                            color: filteredVehicles.isEmpty
                                                ? DrivoHomeTokens.mutedGray
                                                : DrivoHomeTokens
                                                      .electricTealDark,
                                          ),
                                          const SizedBox(width: 5),
                                          Flexible(
                                            child: Text(
                                              'Tìm thấy ${filteredVehicles.length} xe trên bản đồ',
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: const TextStyle(
                                                fontSize: 11.5,
                                                fontWeight: FontWeight.w700,
                                                color: DrivoHomeTokens.deepNavy,
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                    )
                                  : Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 10,
                                        vertical: 5,
                                      ),
                                      decoration: BoxDecoration(
                                        color: const Color(0xD90F2336),
                                        borderRadius: BorderRadius.circular(12),
                                      ),
                                      child: Text(
                                        '${_mapAdapter.adapterName} · ${visiblePins.length} xe',
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          fontSize: 11,
                                          fontWeight: FontWeight.w600,
                                          color: DrivoHomeTokens.surfaceWhite,
                                        ),
                                      ),
                                    ),
                            ),
                          ),
                        ],
                      );
                    },
                  ),
                ),
              ),
            ),
            AnimatedSwitcher(
              duration: const Duration(milliseconds: 200),
              switchInCurve: Curves.easeOutCubic,
              switchOutCurve: Curves.easeInCubic,
              child: selectedVehicle != null
                  ? Padding(
                      key: ValueKey<String>(
                        'preview_${selectedVehicle.id}_${filteredVehicles.length}',
                      ),
                      padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
                      child: Material(
                        color: DrivoHomeTokens.surfaceWhite,
                        borderRadius: BorderRadius.circular(14),
                        child: InkWell(
                          key: const Key('renter_map_selected_vehicle_card'),
                          borderRadius: BorderRadius.circular(14),
                          onTap: () => unawaited(
                            context.push('/r/vehicles/${selectedVehicle.id}'),
                          ),
                          child: Ink(
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              color: DrivoHomeTokens.surfaceWhite,
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(
                                color: DrivoHomeTokens.cardBorder,
                              ),
                              boxShadow: const <BoxShadow>[
                                BoxShadow(
                                  color: Color(0x0D0F2336),
                                  blurRadius: 10,
                                  offset: Offset(0, 4),
                                ),
                              ],
                            ),
                            child: Row(
                              children: <Widget>[
                                DrivoVehicleIllustration(
                                  kind: _mapIllustration(
                                    selectedVehicle.illustrationKey,
                                  ),
                                  imageUrl: selectedVehicle.imageUrl,
                                  width: 96,
                                  height: 66,
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    mainAxisSize: MainAxisSize.min,
                                    children: <Widget>[
                                      Row(
                                        children: <Widget>[
                                          Expanded(
                                            child: Text(
                                              '${selectedVehicle.name} (${selectedVehicle.modelYear})',
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: const TextStyle(
                                                fontSize: 13.5,
                                                fontWeight: FontWeight.w700,
                                                color: DrivoHomeTokens.deepNavy,
                                              ),
                                            ),
                                          ),
                                          if (filteredVehicles.length > 1)
                                            Container(
                                              margin: const EdgeInsets.only(
                                                left: 6,
                                              ),
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                    horizontal: 6,
                                                    vertical: 1.5,
                                                  ),
                                              decoration: BoxDecoration(
                                                color: DrivoHomeTokens
                                                    .activeChipFill,
                                                borderRadius:
                                                    BorderRadius.circular(8),
                                              ),
                                              child: Text(
                                                '${safeSelectedIndex + 1}/${filteredVehicles.length}',
                                                style: const TextStyle(
                                                  fontSize: 10,
                                                  fontWeight: FontWeight.w700,
                                                  color: DrivoHomeTokens
                                                      .electricTealDark,
                                                ),
                                              ),
                                            ),
                                        ],
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        '${selectedVehicle.district} · ${selectedVehicle.seats} chỗ · ★ ${selectedVehicle.rating.toStringAsFixed(1)}',
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          fontSize: 11.5,
                                          color: DrivoHomeTokens.mutedGray,
                                        ),
                                      ),
                                      const SizedBox(height: 4),
                                      Row(
                                        children: <Widget>[
                                          Flexible(
                                            child: Text.rich(
                                              TextSpan(
                                                children: <InlineSpan>[
                                                  TextSpan(
                                                    text: selectedVehicle
                                                        .dailyAllInPrice
                                                        .format(),
                                                    style: const TextStyle(
                                                      fontSize: 14,
                                                      fontWeight:
                                                          FontWeight.w800,
                                                      color: DrivoHomeTokens
                                                          .electricTealDark,
                                                    ),
                                                  ),
                                                  const TextSpan(
                                                    text: ' / ngày',
                                                    style: TextStyle(
                                                      fontSize: 11.5,
                                                      color: DrivoHomeTokens
                                                          .mutedGray,
                                                    ),
                                                  ),
                                                ],
                                              ),
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                            ),
                                          ),
                                          const SizedBox(width: 6),
                                          _MapFuelTag(
                                            fuelType: selectedVehicle.fuelType,
                                          ),
                                        ],
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(width: 6),
                                const Icon(
                                  Icons.chevron_right_rounded,
                                  color: DrivoHomeTokens.bodySlate,
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    )
                  : Padding(
                      key: const ValueKey<String>('map_empty_state'),
                      padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
                      child: Container(
                        key: const Key('map_discovery_empty_state_card'),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 12,
                        ),
                        decoration: BoxDecoration(
                          color: DrivoHomeTokens.surfaceWhite,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: const Color(0xFFE2E8F0)),
                          boxShadow: const <BoxShadow>[
                            BoxShadow(
                              color: Color(0x0D0F2336),
                              blurRadius: 10,
                              offset: Offset(0, 4),
                            ),
                          ],
                        ),
                        child: Row(
                          children: <Widget>[
                            Container(
                              width: 38,
                              height: 38,
                              decoration: const BoxDecoration(
                                color: DrivoHomeTokens.activeChipFill,
                                shape: BoxShape.circle,
                              ),
                              child: const Icon(
                                Icons.search_off_rounded,
                                size: 20,
                                color: DrivoHomeTokens.electricTealDark,
                              ),
                            ),
                            const SizedBox(width: 10),
                            const Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                mainAxisSize: MainAxisSize.min,
                                children: <Widget>[
                                  Text(
                                    'Không tìm thấy xe phù hợp',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 13.5,
                                      fontWeight: FontWeight.w700,
                                      color: DrivoHomeTokens.deepNavy,
                                    ),
                                  ),
                                  SizedBox(height: 2),
                                  Text(
                                    'Thử Quận 2, VinFast, 7 chỗ hoặc xe điện',
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 11.5,
                                      color: DrivoHomeTokens.mutedGray,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 8),
                            FilledButton(
                              key: const Key('map_discovery_empty_clear_btn'),
                              onPressed: () =>
                                  _clearFromEmptyState(baseVehicles),
                              style: FilledButton.styleFrom(
                                backgroundColor: DrivoHomeTokens.electricTeal,
                                foregroundColor: DrivoHomeTokens.surfaceWhite,
                                shape: const StadiumBorder(),
                                visualDensity: VisualDensity.compact,
                                minimumSize: Size.zero,
                                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 9,
                                ),
                              ),
                              child: const Text(
                                'Xóa từ khóa',
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

class _MapFuelTag extends StatelessWidget {
  const _MapFuelTag({required this.fuelType});

  final VehicleFuelType fuelType;

  @override
  Widget build(BuildContext context) {
    final (label, bg, fg) = switch (fuelType) {
      VehicleFuelType.ev => (
        'EV',
        DrivoHomeTokens.evTagBg,
        DrivoHomeTokens.evTagText,
      ),
      VehicleFuelType.gasoline => (
        'Xăng',
        DrivoHomeTokens.gasTagBg,
        DrivoHomeTokens.gasTagText,
      ),
      VehicleFuelType.diesel => (
        'Dầu',
        DrivoHomeTokens.gasTagBg,
        DrivoHomeTokens.gasTagText,
      ),
      VehicleFuelType.hybrid => (
        'Hybrid',
        DrivoHomeTokens.evTagBg,
        DrivoHomeTokens.evTagText,
      ),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        label,
        style: TextStyle(fontSize: 10, fontWeight: FontWeight.w700, color: fg),
      ),
    );
  }
}

class _MapCircleControl extends StatelessWidget {
  const _MapCircleControl({
    required this.icon,
    required this.onPressed,
    super.key,
  });

  final IconData icon;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: DrivoHomeTokens.surfaceWhite.withValues(alpha: 0.94),
      shape: const CircleBorder(),
      elevation: 2,
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: onPressed,
        child: Padding(
          padding: const EdgeInsets.all(8),
          child: Icon(icon, size: 20, color: DrivoHomeTokens.deepNavy),
        ),
      ),
    );
  }
}

final class _RenterDiscoveryMapPainter extends CustomPainter {
  const _RenterDiscoveryMapPainter({
    required this.viewport,
    required this.nodes,
    required this.nodesSignature,
    required this.selectedVehicleId,
    required this.selectedPoint,
    required this.showP2pBlurZone,
    required this.blurRadiusMeters,
  });

  final MapCameraViewport viewport;
  final List<MapClusterNode> nodes;
  final String nodesSignature;
  final String? selectedVehicleId;
  final GeoPoint selectedPoint;
  final bool showP2pBlurZone;
  final int blurRadiusMeters;

  static const List<GeoPoint> _saigonRiver = <GeoPoint>[
    GeoPoint(10.865, 106.710),
    GeoPoint(10.835, 106.720),
    GeoPoint(10.812, 106.729),
    GeoPoint(10.792, 106.719),
    GeoPoint(10.774, 106.707),
    GeoPoint(10.754, 106.717),
    GeoPoint(10.730, 106.742),
    GeoPoint(10.700, 106.752),
  ];

  @override
  void paint(Canvas canvas, Size size) {
    if (size.width <= 0 || size.height <= 0) {
      return;
    }

    canvas.drawRect(
      Offset.zero & size,
      Paint()..color = const Color(0xFFEDF6F8),
    );

    final gridPaint = Paint()
      ..color = const Color(0xFFCBD5E1).withValues(alpha: 0.45)
      ..strokeWidth = 1;
    const step = 44.0;
    for (var x = 0.0; x < size.width; x += step) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), gridPaint);
    }
    for (var y = 0.0; y < size.height; y += step) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), gridPaint);
    }

    final riverPath = Path();
    for (var i = 0; i < _saigonRiver.length; i++) {
      final pt = _project(_saigonRiver[i], size);
      if (i == 0) {
        riverPath.moveTo(pt.dx, pt.dy);
      } else {
        riverPath.lineTo(pt.dx, pt.dy);
      }
    }
    canvas.drawPath(
      riverPath,
      Paint()
        ..color = const Color(0xFF7DD3FC).withValues(alpha: 0.72)
        ..style = PaintingStyle.stroke
        ..strokeWidth = (viewport.zoom - 9.0).clamp(3.0, 14.0)
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );

    if (showP2pBlurZone) {
      final centerPx = _project(selectedPoint, size);
      const metersPerLatDegree = 111320.0;
      final latDelta = blurRadiusMeters / metersPerLatDegree;
      final pxRadius =
          (latDelta / (viewport.bounds.maxLat - viewport.bounds.minLat)) *
          size.height;
      final maxSafeRadius = math.max(18.0, size.shortestSide * 0.38);
      final clampedRadius = pxRadius.clamp(18.0, maxSafeRadius);
      canvas.drawCircle(
        centerPx,
        clampedRadius,
        Paint()..color = DrivoHomeTokens.electricTeal.withValues(alpha: 0.16),
      );
      canvas.drawCircle(
        centerPx,
        clampedRadius,
        Paint()
          ..color = DrivoHomeTokens.electricTeal.withValues(alpha: 0.7)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.6,
      );
    }

    final clusterFill = Paint()..color = DrivoHomeTokens.electricTeal;
    final clusterBorder = Paint()
      ..color = DrivoHomeTokens.surfaceWhite
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2;

    for (final node in nodes) {
      final pos = _project(GeoPoint(node.latitude, node.longitude), size);
      if (pos.dx < -36 ||
          pos.dx > size.width + 36 ||
          pos.dy < -24 ||
          pos.dy > size.height + 24) {
        continue;
      }
      if (node.isCluster) {
        final radius = (14.0 + math.log(node.count + 1) * 2.8).clamp(
          15.0,
          24.0,
        );
        canvas.drawCircle(pos, radius, clusterFill);
        canvas.drawCircle(pos, radius, clusterBorder);
        final tp = TextPainter(
          text: TextSpan(
            text: '${node.count}',
            style: const TextStyle(
              color: DrivoHomeTokens.surfaceWhite,
              fontSize: 11,
              fontWeight: FontWeight.w700,
            ),
          ),
          textDirection: TextDirection.ltr,
        )..layout();
        tp.paint(canvas, pos - Offset(tp.width / 2, tp.height / 2));
        tp.dispose();
      } else {
        final isSelected =
            selectedVehicleId != null &&
            node.singleVehicle?.id == selectedVehicleId;
        final label = Money.vnd(node.minPriceVnd).formatCompact();
        final rect = RRect.fromRectAndRadius(
          Rect.fromCenter(center: pos, width: 52, height: 24),
          const Radius.circular(12),
        );
        canvas.drawRRect(
          rect,
          Paint()
            ..color = isSelected
                ? DrivoHomeTokens.electricTeal
                : DrivoHomeTokens.surfaceWhite,
        );
        canvas.drawRRect(
          rect,
          Paint()
            ..color = isSelected
                ? DrivoHomeTokens.deepNavy
                : DrivoHomeTokens.electricTeal
            ..style = PaintingStyle.stroke
            ..strokeWidth = isSelected ? 1.6 : 1.3,
        );
        final tp = TextPainter(
          text: TextSpan(
            text: label,
            style: TextStyle(
              color: isSelected
                  ? DrivoHomeTokens.surfaceWhite
                  : DrivoHomeTokens.deepNavy,
              fontSize: 10.5,
              fontWeight: FontWeight.w700,
            ),
          ),
          textDirection: TextDirection.ltr,
        )..layout();
        tp.paint(canvas, pos - Offset(tp.width / 2, tp.height / 2));
        tp.dispose();
      }
    }
  }

  Offset _project(GeoPoint pt, Size size) {
    final bounds = viewport.bounds;
    final nx = (pt.longitude - bounds.minLng) / (bounds.maxLng - bounds.minLng);
    final ny = (bounds.maxLat - pt.latitude) / (bounds.maxLat - bounds.minLat);
    return Offset(nx * size.width, ny * size.height);
  }

  @override
  bool shouldRepaint(covariant _RenterDiscoveryMapPainter oldDelegate) {
    return oldDelegate.viewport != viewport ||
        oldDelegate.showP2pBlurZone != showP2pBlurZone ||
        oldDelegate.blurRadiusMeters != blurRadiusMeters ||
        oldDelegate.selectedVehicleId != selectedVehicleId ||
        oldDelegate.selectedPoint != selectedPoint ||
        oldDelegate.nodesSignature != nodesSignature;
  }
}

/// Chuẩn hóa chuỗi tiếng Việt về chữ thường không dấu (hỗ trợ cả NFC và NFD).
String _normalizeVietnamese(String input) {
  final lower = input.toLowerCase().trim();
  if (lower.isEmpty) {
    return '';
  }
  const replacements = <String, String>{
    'à': 'a',
    'á': 'a',
    'ả': 'a',
    'ã': 'a',
    'ạ': 'a',
    'ă': 'a',
    'ằ': 'a',
    'ắ': 'a',
    'ẳ': 'a',
    'ẵ': 'a',
    'ặ': 'a',
    'â': 'a',
    'ầ': 'a',
    'ấ': 'a',
    'ẩ': 'a',
    'ẫ': 'a',
    'ậ': 'a',
    'è': 'e',
    'é': 'e',
    'ẻ': 'e',
    'ẽ': 'e',
    'ẹ': 'e',
    'ê': 'e',
    'ề': 'e',
    'ế': 'e',
    'ể': 'e',
    'ễ': 'e',
    'ệ': 'e',
    'ì': 'i',
    'í': 'i',
    'ỉ': 'i',
    'ĩ': 'i',
    'ị': 'i',
    'ò': 'o',
    'ó': 'o',
    'ỏ': 'o',
    'õ': 'o',
    'ọ': 'o',
    'ô': 'o',
    'ồ': 'o',
    'ố': 'o',
    'ổ': 'o',
    'ỗ': 'o',
    'ộ': 'o',
    'ơ': 'o',
    'ờ': 'o',
    'ớ': 'o',
    'ở': 'o',
    'ỡ': 'o',
    'ợ': 'o',
    'ù': 'u',
    'ú': 'u',
    'ủ': 'u',
    'ũ': 'u',
    'ụ': 'u',
    'ư': 'u',
    'ừ': 'u',
    'ứ': 'u',
    'ử': 'u',
    'ữ': 'u',
    'ự': 'u',
    'ỳ': 'y',
    'ý': 'y',
    'ỷ': 'y',
    'ỹ': 'y',
    'ỵ': 'y',
    'đ': 'd',
  };
  final buffer = StringBuffer();
  for (var i = 0; i < lower.length; i++) {
    final ch = lower[i];
    final code = ch.codeUnitAt(0);
    if (code >= 0x0300 && code <= 0x036F) {
      continue;
    }
    buffer.write(replacements[ch] ?? ch);
  }
  return buffer.toString().replaceAll(RegExp(r'\s+'), ' ').trim();
}

({String text, String compact}) _buildSearchCorpus(
  VehicleSearchCardItem vehicle,
) {
  final fuelKeywords = switch (vehicle.fuelType) {
    VehicleFuelType.ev => 'ev xe dien dien electric pin',
    VehicleFuelType.gasoline => 'xang gasoline petrol',
    VehicleFuelType.diesel => 'dau diesel',
    VehicleFuelType.hybrid => 'hybrid xang dien',
  };
  final transmissionKeywords = switch (vehicle.transmission) {
    VehicleTransmission.at => 'at tu dong automatic',
    VehicleTransmission.mt => 'mt so san manual',
  };
  final cityKeywords = switch (vehicle.cityCode.toUpperCase()) {
    'SGN' => 'tphcm tp hcm ho chi minh sai gon sgn',
    'HAN' => 'ha noi hanoi han',
    'DAD' => 'da nang danang dad',
    _ => vehicle.cityCode.toLowerCase(),
  };
  final normalizedDistrict = _normalizeVietnamese(vehicle.district);
  final districtShort = normalizedDistrict.replaceAllMapped(
    RegExp(r'\bquan (\d+)\b'),
    (m) => 'q${m.group(1)}',
  );
  final raw = <String>[
    vehicle.name,
    '${vehicle.modelYear}',
    vehicle.district,
    districtShort,
    cityKeywords,
    '${vehicle.seats} cho',
    '${vehicle.seats} seats',
    fuelKeywords,
    transmissionKeywords,
    if (vehicle.isZeroDepositEligible) 'zero coc mien coc khong coc',
    if (vehicle.supportsDelivery) 'giao tan noi giao xe',
    vehicle.specHighlightVi,
    ...vehicle.featureTags,
  ].join(' ');

  final normalized = _normalizeVietnamese(
    raw.replaceAll(RegExp(r'[,.;•·/]+'), ' '),
  );
  final compact = normalized.replaceAll(RegExp(r'[\s\-]+'), '');
  return (text: normalized, compact: compact);
}

List<String> _tokenizeSearchQuery(String normalizedQuery) {
  final cleaned = normalizedQuery
      .replaceAll(RegExp(r'[,.;•·/]+'), ' ')
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();
  if (cleaned.isEmpty) {
    return const <String>[];
  }
  final words = cleaned.split(' ');
  final tokens = <String>[];
  var i = 0;
  while (i < words.length) {
    final current = words[i];
    final next = i + 1 < words.length ? words[i + 1] : null;
    if ((current == 'quan' || current == 'vf' || current == 'cx') &&
        next != null &&
        RegExp(r'^\d+$').hasMatch(next)) {
      tokens.add('$current $next');
      i += 2;
      continue;
    }
    if (RegExp(r'^\d+$').hasMatch(current) &&
        (next == 'cho' || next == 'seats')) {
      tokens.add('$current $next');
      i += 2;
      continue;
    }
    if ((current == 'xe' && next == 'dien') ||
        (current == 'so' && next == 'san') ||
        (current == 'tu' && next == 'dong') ||
        (current == 'zero' && next == 'coc') ||
        (current == 'mien' && next == 'coc')) {
      tokens.add('$current $next');
      i += 2;
      continue;
    }
    tokens.add(current);
    i++;
  }
  return tokens;
}

bool _tokenMatchesCorpus(String token, ({String text, String compact}) corpus) {
  final hasDigit = RegExp(r'\d').hasMatch(token);
  if (hasDigit) {
    final exactPattern = RegExp('(?<![a-z0-9])${RegExp.escape(token)}(?!\\d)');
    if (exactPattern.hasMatch(corpus.text)) {
      return true;
    }
    final compactToken = token.replaceAll(RegExp(r'[\s\-]+'), '');
    if (!RegExp(r'[a-z]').hasMatch(compactToken)) {
      return false;
    }
    final compactPattern = RegExp('${RegExp.escape(compactToken)}(?!\\d)');
    return compactPattern.hasMatch(corpus.compact);
  }
  if (corpus.text.contains(token)) {
    return true;
  }
  final compactToken = token.replaceAll(RegExp(r'[\s\-]+'), '');
  return compactToken.length >= 2 && corpus.compact.contains(compactToken);
}
