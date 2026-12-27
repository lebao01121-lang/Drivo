import 'dart:math' as math;

import 'package:drivo_core/drivo_core.dart';
import 'package:drivo_design_system/drivo_design_system.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../../app/env/app_env.dart';
import '../../../../../core/network/api_client_provider.dart';
import '../../../../dev_poc_lab/poc2_map/map_adapter.dart';
import '../../domain/discovery_entities.dart';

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
  double _zoomAtScaleStart = 12.8;
  Offset _lastFocalPoint = Offset.zero;
  List<MapClusterNode> _lastNodes = const <MapClusterNode>[];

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

  Offset _project(double lat, double lng, MapCameraViewport vp, Size size) {
    final b = vp.bounds;
    final nx = (lng - b.minLng) / (b.maxLng - b.minLng);
    final ny = (b.maxLat - lat) / (b.maxLat - b.minLat);
    return Offset(nx * size.width, ny * size.height);
  }

  void _handleMapTap(Offset tapPosition, Size size) {
    if (widget.vehicles.isEmpty) {
      return;
    }
    final viewport = _viewportNotifier.value;
    MapClusterNode? closest;
    double bestDistSq = 38 * 38;

    for (final node in _lastNodes) {
      final pos = _project(node.latitude, node.longitude, viewport, size);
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
      _viewportNotifier.value = viewport.copyWith(
        center: GeoPoint(closest.latitude, closest.longitude),
        zoom: math.min(viewport.zoom + 1.5, 15.4),
      );
      return;
    }

    final matchedIndex = widget.vehicles.indexWhere(
      (v) => v.id == closest!.singleVehicle?.id,
    );
    setState(() {
      _selectedIndex = matchedIndex >= 0
          ? matchedIndex
          : (_selectedIndex + 1) % widget.vehicles.length;
    });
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
                      GestureDetector(
                        key: const Key('search_embedded_map_canvas'),
                        onScaleStart: (details) {
                          _zoomAtScaleStart = _viewportNotifier.value.zoom;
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
                          final nextCenter = GeoPoint(
                            current.center.latitude + delta.dy * latPerPx,
                            current.center.longitude - delta.dx * lngPerPx,
                          );
                          _viewportNotifier.value = current.copyWith(
                            center: nextCenter,
                            zoom: nextZoom,
                          );
                        },
                        onTapUp: (details) =>
                            _handleMapTap(details.localPosition, mapSize),
                        child: RepaintBoundary(
                          child: ValueListenableBuilder<MapCameraViewport>(
                            valueListenable: _viewportNotifier,
                            builder: (context, viewport, _) {
                              final nodes = _mapAdapter.clusterForViewport(
                                vehicles: pins,
                                viewport: viewport,
                              );
                              _lastNodes = nodes;
                              return CustomPaint(
                                size: mapSize,
                                painter: _SearchEmbeddedMapPainter(
                                  viewport: viewport,
                                  nodes: nodes,
                                  selectedVehicleId: selected.id,
                                  selectedPoint: GeoPoint(
                                    selected.latitude,
                                    selected.longitude,
                                  ),
                                  showP2pBlur: selected.isP2pBlurred,
                                  blurRadiusMeters: widget.blurRadiusMeters,
                                ),
                              );
                            },
                          ),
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

final class _SearchEmbeddedMapPainter extends CustomPainter {
  const _SearchEmbeddedMapPainter({
    required this.viewport,
    required this.nodes,
    required this.selectedVehicleId,
    required this.selectedPoint,
    required this.showP2pBlur,
    required this.blurRadiusMeters,
  });

  final MapCameraViewport viewport;
  final List<MapClusterNode> nodes;
  final String selectedVehicleId;
  final GeoPoint selectedPoint;
  final bool showP2pBlur;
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

    if (showP2pBlur) {
      final centerPx = _project(selectedPoint, size);
      const metersPerLatDegree = 111320.0;
      final latDelta = blurRadiusMeters / metersPerLatDegree;
      final pxRadius =
          (latDelta / (viewport.bounds.maxLat - viewport.bounds.minLat)) *
          size.height;
      final maxSafeRadius = math.max(18.0, size.shortestSide * 0.35);
      final clampedRadius = pxRadius.clamp(18.0, maxSafeRadius);
      canvas.drawCircle(
        centerPx,
        clampedRadius,
        Paint()..color = DrivoSearchTokens.electricTeal.withValues(alpha: 0.16),
      );
      canvas.drawCircle(
        centerPx,
        clampedRadius,
        Paint()
          ..color = DrivoSearchTokens.electricTeal.withValues(alpha: 0.7)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.6,
      );
    }

    for (final node in nodes) {
      final pos = _project(GeoPoint(node.latitude, node.longitude), size);
      if (pos.dx < -40 ||
          pos.dx > size.width + 40 ||
          pos.dy < -24 ||
          pos.dy > size.height + 24) {
        continue;
      }

      if (node.isCluster) {
        final radius = (15.0 + math.log(node.count + 1) * 2.6).clamp(
          15.0,
          24.0,
        );
        canvas.drawCircle(
          pos,
          radius,
          Paint()..color = DrivoSearchTokens.electricTeal,
        );
        canvas.drawCircle(
          pos,
          radius,
          Paint()
            ..color = DrivoSearchTokens.surfaceWhite
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2,
        );
        final tp = TextPainter(
          text: TextSpan(
            text: '${node.count}',
            style: const TextStyle(
              color: DrivoSearchTokens.surfaceWhite,
              fontSize: 11,
              fontWeight: FontWeight.w700,
            ),
          ),
          textDirection: TextDirection.ltr,
        )..layout();
        tp.paint(canvas, pos - Offset(tp.width / 2, tp.height / 2));
        tp.dispose();
      } else {
        final isSelected = node.singleVehicle?.id == selectedVehicleId;
        final label = Money.vnd(node.minPriceVnd).formatCompact();
        final rect = RRect.fromRectAndRadius(
          Rect.fromCenter(center: pos, width: 52, height: 24),
          const Radius.circular(12),
        );
        canvas.drawRRect(
          rect,
          Paint()
            ..color = isSelected
                ? DrivoSearchTokens.electricTeal
                : DrivoSearchTokens.surfaceWhite,
        );
        canvas.drawRRect(
          rect,
          Paint()
            ..color = isSelected
                ? DrivoSearchTokens.deepNavy
                : DrivoSearchTokens.electricTeal
            ..style = PaintingStyle.stroke
            ..strokeWidth = isSelected ? 1.6 : 1.3,
        );
        final tp = TextPainter(
          text: TextSpan(
            text: label,
            style: TextStyle(
              color: isSelected
                  ? DrivoSearchTokens.surfaceWhite
                  : DrivoSearchTokens.deepNavy,
              fontSize: 10.8,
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
  bool shouldRepaint(covariant _SearchEmbeddedMapPainter oldDelegate) {
    return oldDelegate.viewport != viewport ||
        oldDelegate.selectedVehicleId != selectedVehicleId ||
        oldDelegate.showP2pBlur != showP2pBlur ||
        oldDelegate.blurRadiusMeters != blurRadiusMeters ||
        oldDelegate.nodes.length != nodes.length;
  }
}
