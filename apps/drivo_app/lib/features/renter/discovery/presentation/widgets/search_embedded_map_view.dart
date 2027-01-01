import 'package:drivo_design_system/drivo_design_system.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../../app/env/app_env.dart';
import '../../../../../core/network/api_client_provider.dart';
import '../../../../dev_poc_lab/poc2_map/map_adapter.dart';
import '../../domain/discovery_entities.dart';
import 'drivo_osm_map_view.dart';

/// Khung Bản đồ tích hợp ngay trong `VehicleSearchListScreen` (`/r/search`)
/// khi người dùng chuyển sang chế độ `Bản đồ`:
/// - Tái sử dụng [DrivoMapAdapter] / [VietmapSpatialClusterEngine],
/// - Đồng bộ trực tiếp danh sách xe theo bộ lọc & sắp xếp đang bật,
/// - Hiển thị vòng làm mờ vị trí P2P (BR-09) + pin giá VNĐ + thẻ xem nhanh ở đáy.
class SearchEmbeddedMapView extends ConsumerStatefulWidget {
  const SearchEmbeddedMapView({
    required this.vehicles,
    required this.blurRadiusMeters,
    required this.onTapVehicle,
    required this.onClearFilters,
    super.key,
  });

  final List<VehicleSearchCardItem> vehicles;
  final int blurRadiusMeters;
  final ValueChanged<VehicleSearchCardItem> onTapVehicle;
  final VoidCallback onClearFilters;

  @override
  ConsumerState<SearchEmbeddedMapView> createState() =>
      _SearchEmbeddedMapViewState();
}

class _SearchEmbeddedMapViewState extends ConsumerState<SearchEmbeddedMapView> {
  late final ValueNotifier<MapCameraViewport> _viewportNotifier;
  late final DrivoMapAdapter _mapAdapter;
  int _selectedIndex = 0;

  @override
  void initState() {
    super.initState();
    final initialCenter = widget.vehicles.isNotEmpty
        ? GeoPoint(
            widget.vehicles.first.latitude,
            widget.vehicles.first.longitude,
          )
        : const GeoPoint(10.7872, 106.7498);
    _viewportNotifier = ValueNotifier<MapCameraViewport>(
      MapCameraViewport(
        center: initialCenter,
        zoom: 12.8,
        bounds: MapCameraViewport.boundsFromCenter(initialCenter, 12.8),
      ),
    );
    final env = ref.read(appEnvProvider);
    final mapToken = ref.read(mapVendorTokenProvider);
    _mapAdapter = VietmapSpatialClusterEngine(
      styleUrl: env.mapStyleUrl,
      vendorToken: mapToken,
    );
  }

  @override
  void didUpdateWidget(covariant SearchEmbeddedMapView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (_selectedIndex >= widget.vehicles.length) {
      _selectedIndex = 0;
    }
  }

  @override
  void dispose() {
    _viewportNotifier.dispose();
    super.dispose();
  }

  List<MapVehiclePin> _toMapPins() {
    return widget.vehicles
        .map(
          (v) => MapVehiclePin(
            id: v.id,
            title: v.displayTitle,
            district: v.district,
            latitude: v.latitude,
            longitude: v.longitude,
            dailyAllInVnd: v.dailyAllInPrice.amount,
            isP2p: v.isP2pBlurred,
            transmission: v.transmission.name.toUpperCase(),
            fuelType: v.fuelType.name.toUpperCase(),
            instantBook: v.canInstantBook,
          ),
        )
        .toList(growable: false);
  }

  void _zoomBy(double delta) {
    _viewportNotifier.value = _viewportNotifier.value.copyWith(
      zoom: _viewportNotifier.value.zoom + delta,
    );
  }

  DrivoCarIllustrationKind _carKind(VehicleIllustrationKey key) =>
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
    if (widget.vehicles.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              const Icon(
                Icons.map_outlined,
                size: 40,
                color: DrivoSearchTokens.mutedGray,
              ),
              const SizedBox(height: 10),
              const Text(
                'Không có xe trống trên bản đồ theo bộ lọc hiện tại',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  color: DrivoSearchTokens.deepNavy,
                ),
              ),
              const SizedBox(height: 12),
              FilledButton(
                key: const Key('search_map_clear_filters_btn'),
                onPressed: widget.onClearFilters,
                style: FilledButton.styleFrom(
                  backgroundColor: DrivoSearchTokens.electricTeal,
                  foregroundColor: DrivoSearchTokens.surfaceWhite,
                  shape: const StadiumBorder(),
                ),
                child: const Text('Xóa bộ lọc'),
              ),
            ],
          ),
        ),
      );
    }

    final pins = _toMapPins();
    final safeIdx = _selectedIndex % widget.vehicles.length;
    final selected = widget.vehicles[safeIdx];

    return Column(
      key: const Key('search_embedded_map_view'),
      children: <Widget>[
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
                      SizedBox(
                        key: const Key('search_embedded_map_canvas'),
                        width: mapSize.width,
                        height: mapSize.height,
                        child: ValueListenableBuilder<MapCameraViewport>(
                          valueListenable: _viewportNotifier,
                          builder: (context, viewport, _) {
                            final nodes = _mapAdapter.clusterForViewport(
                              vehicles: pins,
                              viewport: viewport,
                            );
                            return DrivoOsmMapView(
                              viewportNotifier: _viewportNotifier,
                              nodes: nodes,
                              blurRadiusMeters: widget.blurRadiusMeters,
                              selectedVehicleId: selected.id,
                              onTapVehicle: (vehicleId) {
                                final matchedIdx = widget.vehicles.indexWhere(
                                  (v) => v.id == vehicleId,
                                );
                                if (matchedIdx >= 0) {
                                  setState(() {
                                    _selectedIndex = matchedIdx;
                                  });
                                }
                              },
                              onClusterZoom: (lat, lng, zoom) {
                                _viewportNotifier.value = _viewportNotifier
                                    .value
                                    .copyWith(
                                      center: GeoPoint(lat, lng),
                                      zoom: zoom,
                                    );
                              },
                            );
                          },
                        ),
                      ),
                      Positioned(
                        top: 10,
                        left: 10,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 5,
                          ),
                          decoration: BoxDecoration(
                            color: const Color(0xD90F2336),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Text(
                            'Làm mờ P2P ${widget.blurRadiusMeters}m · ${widget.vehicles.length} xe',
                            style: const TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                              color: DrivoSearchTokens.surfaceWhite,
                            ),
                          ),
                        ),
                      ),
                      Positioned(
                        top: 10,
                        right: 10,
                        child: Column(
                          children: <Widget>[
                            _MapControlIconBtn(
                              icon: Icons.add_rounded,
                              onPressed: () => _zoomBy(1.0),
                            ),
                            const SizedBox(height: 6),
                            _MapControlIconBtn(
                              icon: Icons.remove_rounded,
                              onPressed: () => _zoomBy(-1.0),
                            ),
                          ],
                        ),
                      ),
                    ],
                  );
                },
              ),
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 14),
          child: Material(
            color: DrivoSearchTokens.surfaceWhite,
            borderRadius: BorderRadius.circular(14),
            child: InkWell(
              key: const Key('search_map_preview_card'),
              borderRadius: BorderRadius.circular(14),
              onTap: () => widget.onTapVehicle(selected),
              child: Ink(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: DrivoSearchTokens.surfaceWhite,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: DrivoSearchTokens.cardBorder),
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
                    DrivoVehicleGalleryArtwork(
                      carKind: _carKind(selected.illustrationKey),
                      angle: DrivoVehicleGalleryAngle.frontThreeQuarter,
                      imageUrl: selected.imageUrl,
                      width: 104,
                      height: 68,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: <Widget>[
                          Text(
                            selected.displayTitle,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w800,
                              color: DrivoSearchTokens.deepNavy,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            '${selected.locationPillLabel} · ★ ${selected.rating.toStringAsFixed(1)}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 11.5,
                              color: DrivoSearchTokens.bodySlate,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text.rich(
                            TextSpan(
                              children: <InlineSpan>[
                                TextSpan(
                                  text: selected.dailyAllInPrice.format(),
                                  style: const TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w800,
                                    color: DrivoSearchTokens.electricTeal,
                                  ),
                                ),
                                const TextSpan(
                                  text: ' / ngày',
                                  style: TextStyle(
                                    fontSize: 11,
                                    color: DrivoSearchTokens.bodySlate,
                                  ),
                                ),
                              ],
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          Text(
                            selected.tripTotalCaptionVi,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 10.8,
                              color: DrivoSearchTokens.mutedGray,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 4),
                    const Icon(
                      Icons.chevron_right_rounded,
                      color: DrivoSearchTokens.bodySlate,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _MapControlIconBtn extends StatelessWidget {
  const _MapControlIconBtn({required this.icon, required this.onPressed});

  final IconData icon;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: DrivoSearchTokens.surfaceWhite.withValues(alpha: 0.94),
      shape: const CircleBorder(),
      elevation: 2,
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: onPressed,
        child: Padding(
          padding: const EdgeInsets.all(7),
          child: Icon(icon, size: 19, color: DrivoSearchTokens.deepNavy),
        ),
      ),
    );
  }
}
