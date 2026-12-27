import 'dart:async';
import 'dart:math' as math;

import 'package:drivo_api_client/drivo_api_client.dart';
import 'package:drivo_core/drivo_core.dart';
import 'package:drivo_design_system/drivo_design_system.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/env/app_env.dart';
import '../../../core/config/system_config_provider.dart';
import '../../../core/network/api_client_provider.dart';
import 'live_fps_hud.dart';
import 'map_adapter.dart';
import 'price_pin_bitmap_cache.dart';
import 'viewport_search_debouncer.dart';

/// PoC 2 — Bản đồ 2.000 pin giá All-in TP.HCM >= 55 FPS (Symbol Layer bitmap cache +
/// GeoJSON Spatial Clustering + làm mờ P2P + debounce 350ms + CancelToken).
class Poc2MapTab extends ConsumerStatefulWidget {
  const Poc2MapTab({super.key});

  @override
  ConsumerState<Poc2MapTab> createState() => _Poc2MapTabState();
}

class _Poc2MapTabState extends ConsumerState<Poc2MapTab> {
  late final PricePinBitmapCache _pinCache;
  late final ValueNotifier<MapCameraViewport> _viewportNotifier;
  late final ViewportSearchDebouncer _debouncer;
  late VietmapSpatialClusterEngine _mapAdapter;
  late List<MapVehiclePin> _vehicles;

  MapVehiclePin? _selectedVehicle;
  bool _showAllP2pBlurZones = true;
  bool _cacheReady = false;
  double _zoomAtScaleStart = 12.2;
  Offset _lastFocalPoint = Offset.zero;
  List<MapClusterNode> _lastNodes = const <MapClusterNode>[];

  @override
  void initState() {
    super.initState();
    _pinCache = PricePinBitmapCache();
    _viewportNotifier = ValueNotifier<MapCameraViewport>(
      MapCameraViewport.hcmcDefault(),
    );

    final env = ref.read(appEnvProvider);
    final mapToken = ref.read(mapVendorTokenProvider);
    final config = ref.read(systemConfigProvider);

    _mapAdapter = VietmapSpatialClusterEngine(
      styleUrl: env.mapStyleUrl,
      vendorToken: mapToken,
    );
    _vehicles = VietmapSpatialClusterEngine.generateHcmcVehicles(
      renterServiceFeeRate: config.renterServiceFeeRate,
    );
    _selectedVehicle = _vehicles.firstWhere((v) => v.isP2p);

    _debouncer = ViewportSearchDebouncer(
      executor: _executeViewportSearch,
      onStateChanged: () {
        if (mounted) {
          setState(() {});
        }
      },
    );

    unawaited(_prewarmPinBitmaps());
    _debouncer.onCameraIdle(_viewportNotifier.value);
  }

  Future<void> _prewarmPinBitmaps() async {
    final labels = _vehicles.map((v) => v.compactPriceLabel).toSet();
    await _pinCache.prewarmLabels(
      labels: labels,
      normalBg: const Color(0xFFFFFFFF),
      normalText: const Color(0xFF0F172A),
      normalBorder: const Color(0xFF0E7C66),
      selectedBg: const Color(0xFF0E7C66),
      selectedText: const Color(0xFFFFFFFF),
      selectedBorder: const Color(0xFF064E3B),
    );
    if (mounted) {
      setState(() {
        _cacheReady = true;
      });
    }
  }

  Future<int> _executeViewportSearch(
    MapCameraViewport viewport,
    CancelToken cancelToken,
  ) async {
    final api = ref.read(drivoApiClientProvider);
    final radiusMeters = _estimateViewportRadiusMeters(viewport);
    final response = await api.searchVehicles(
      lat: viewport.center.latitude,
      lng: viewport.center.longitude,
      radiusMeters: radiusMeters,
      cancelToken: cancelToken,
    );
    return response.when(
      success: (data) => data.total > 0 ? data.total : _vehicles.length,
      failure: (_) {
        // Khi backend chưa chạy cục bộ, vẫn trả về số xe trong vùng khung nhìn cục bộ.
        return _mapAdapter
            .clusterForViewport(vehicles: _vehicles, viewport: viewport)
            .fold<int>(0, (sum, node) => sum + node.count);
      },
    );
  }

  int _estimateViewportRadiusMeters(MapCameraViewport viewport) {
    final latSpanMeters =
        (viewport.bounds.maxLat - viewport.bounds.minLat) * 111320.0;
    return (latSpanMeters / 2).round().clamp(1000, 35000);
  }

  void _zoomBy(double delta) {
    final next = _viewportNotifier.value.copyWith(
      zoom: _viewportNotifier.value.zoom + delta,
    );
    _viewportNotifier.value = next;
    _debouncer.onCameraIdle(next);
  }

  void _panToDistrict(double lat, double lng, {double zoom = 14.5}) {
    final next = _viewportNotifier.value.copyWith(
      center: GeoPoint(lat, lng),
      zoom: zoom,
    );
    _viewportNotifier.value = next;
    _debouncer.onCameraIdle(next);
  }

  void _handleMapTap(Offset tapPosition, Size size) {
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
        zoom: math.min(viewport.zoom + 1.6, 15.2),
      );
      return;
    }

    if (closest.singleVehicle != null) {
      setState(() {
        _selectedVehicle = closest!.singleVehicle;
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

  @override
  void dispose() {
    _debouncer.dispose();
    _viewportNotifier.dispose();
    _pinCache.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final config = ref.watch(systemConfigProvider);
    final blurRadiusMeters = config.p2pPrivacyBlurRadiusMeters > 0
        ? config.p2pPrivacyBlurRadiusMeters
        : 500;
    final tripDays = config.standardTripDays > 0 ? config.standardTripDays : 3;

    return Column(
      children: <Widget>[
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 10, 12, 6),
          child: Row(
            children: <Widget>[
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      'PoC 2 · ${_vehicles.length} Pin giá All-in TP.HCM',
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Text(
                      '${_mapAdapter.adapterName} · Bitmap cache: ${_pinCache.cachedCount} mẫu',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              FilterChip(
                label: Text('Mờ P2P ${blurRadiusMeters}m'),
                selected: _showAllP2pBlurZones,
                onSelected: (value) {
                  setState(() {
                    _showAllP2pBlurZones = value;
                  });
                },
              ),
            ],
          ),
        ),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: Row(
            children: <Widget>[
              for (final preset in const <(String, double, double, double)>[
                ('Toàn TP.HCM', 10.7769, 106.7009, 11.8),
                ('Quận 1 (Pin lẻ)', 10.7757, 106.7004, 14.8),
                ('Quận 7', 10.7340, 106.7218, 14.6),
                ('Thủ Đức', 10.8494, 106.7537, 14.5),
                ('Tân Bình', 10.8015, 106.6526, 14.6),
              ])
                Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: ActionChip(
                    label: Text(preset.$1),
                    onPressed: () =>
                        _panToDistrict(preset.$2, preset.$3, zoom: preset.$4),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 6),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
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
                        key: const Key('poc2_map_canvas'),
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
                                  .clamp(10.2, 16.8);

                          final nextCenter = GeoPoint(
                            (current.center.latitude + delta.dy * latPerPx)
                                .clamp(10.55, 11.02),
                            (current.center.longitude - delta.dx * lngPerPx)
                                .clamp(106.45, 106.95),
                          );

                          _viewportNotifier.value = current.copyWith(
                            center: nextCenter,
                            zoom: nextZoom,
                          );
                        },
                        onScaleEnd: (_) {
                          _debouncer.onCameraIdle(_viewportNotifier.value);
                        },
                        onTapUp: (details) {
                          _handleMapTap(details.localPosition, mapSize);
                        },
                        onDoubleTap: () => _zoomBy(1.2),
                        child: RepaintBoundary(
                          child: ValueListenableBuilder<MapCameraViewport>(
                            valueListenable: _viewportNotifier,
                            builder: (context, viewport, _) {
                              final nodes = _mapAdapter.clusterForViewport(
                                vehicles: _vehicles,
                                viewport: viewport,
                              );
                              _lastNodes = nodes;
                              return CustomPaint(
                                size: mapSize,
                                painter: _HcmcSymbolLayerPainter(
                                  viewport: viewport,
                                  nodes: nodes,
                                  pinCache: _pinCache,
                                  selectedVehicle: _selectedVehicle,
                                  showP2pBlurZones: _showAllP2pBlurZones,
                                  p2pBlurRadiusMeters: blurRadiusMeters,
                                  cacheReady: _cacheReady,
                                  onBitmapReady: () {
                                    if (mounted) {
                                      setState(() {});
                                    }
                                  },
                                ),
                              );
                            },
                          ),
                        ),
                      ),
                      const Positioned(
                        top: 10,
                        left: 10,
                        child: LiveFpsHud(targetFps: 55),
                      ),
                      Positioned(
                        top: 10,
                        right: 10,
                        child: Column(
                          children: <Widget>[
                            _MapZoomButton(
                              key: const Key('poc2_zoom_in'),
                              icon: Icons.add,
                              onPressed: () => _zoomBy(1.0),
                            ),
                            const SizedBox(height: 6),
                            _MapZoomButton(
                              key: const Key('poc2_zoom_out'),
                              icon: Icons.remove,
                              onPressed: () => _zoomBy(-1.0),
                            ),
                          ],
                        ),
                      ),
                      Positioned(
                        bottom: 10,
                        left: 10,
                        right: 10,
                        child: _DebounceTelemetryBar(
                          debouncer: _debouncer,
                          viewportNotifier: _viewportNotifier,
                        ),
                      ),
                    ],
                  );
                },
              ),
            ),
          ),
        ),
        if (_selectedVehicle != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
            child: Card(
              margin: EdgeInsets.zero,
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Row(
                  children: <Widget>[
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Text(
                            '${_selectedVehicle!.title} · ${_selectedVehicle!.district}',
                            style: theme.textTheme.titleSmall?.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            _selectedVehicle!.isP2p
                                ? 'Xe P2P · Làm mờ vùng bán kính ${blurRadiusMeters}m trước khi đặt cọc'
                                : 'Bãi xe đối tác · Instant Book',
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    DrivoPriceBadge(
                      dailyAllInPrice: Money.vnd(
                        _selectedVehicle!.dailyAllInVnd,
                      ),
                      tripTotalPrice: Money.vnd(
                        _selectedVehicle!.dailyAllInVnd * tripDays,
                      ),
                      days: tripDays,
                    ),
                  ],
                ),
              ),
            ),
          ),
      ],
    );
  }
}

class _MapZoomButton extends StatelessWidget {
  const _MapZoomButton({
    required this.icon,
    required this.onPressed,
    super.key,
  });

  final IconData icon;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white.withValues(alpha: 0.92),
      shape: const CircleBorder(),
      elevation: 2,
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: onPressed,
        child: Padding(
          padding: const EdgeInsets.all(8),
          child: Icon(icon, size: 20, color: const Color(0xFF0F172A)),
        ),
      ),
    );
  }
}

class _DebounceTelemetryBar extends StatelessWidget {
  const _DebounceTelemetryBar({
    required this.debouncer,
    required this.viewportNotifier,
  });

  final ViewportSearchDebouncer debouncer;
  final ValueNotifier<MapCameraViewport> viewportNotifier;

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<MapCameraViewport>(
      valueListenable: viewportNotifier,
      builder: (context, viewport, _) {
        return Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          decoration: BoxDecoration(
            color: const Color(0xD90F172A),
            borderRadius: BorderRadius.circular(10),
          ),
          child: DefaultTextStyle(
            style: const TextStyle(color: Colors.white, fontSize: 11),
            child: Row(
              children: <Widget>[
                Expanded(
                  child: Text(
                    'Zoom ${viewport.zoom.toStringAsFixed(1)} · '
                    'Debounce 350ms · Gửi: ${debouncer.dispatchedRequests} · '
                    'Hủy (CancelToken): ${debouncer.cancelledRequests}',
                  ),
                ),
                if (debouncer.isLoading)
                  const SizedBox(
                    width: 12,
                    height: 12,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: Colors.white,
                    ),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }
}

final class _HcmcSymbolLayerPainter extends CustomPainter {
  _HcmcSymbolLayerPainter({
    required this.viewport,
    required this.nodes,
    required this.pinCache,
    required this.selectedVehicle,
    required this.showP2pBlurZones,
    required this.p2pBlurRadiusMeters,
    required this.cacheReady,
    required this.onBitmapReady,
  });

  final MapCameraViewport viewport;
  final List<MapClusterNode> nodes;
  final PricePinBitmapCache pinCache;
  final MapVehiclePin? selectedVehicle;
  final bool showP2pBlurZones;
  final int p2pBlurRadiusMeters;
  final bool cacheReady;
  final VoidCallback onBitmapReady;

  static const List<GeoPoint> _saigonRiverPolyline = <GeoPoint>[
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
    // 1. Nền bản đồ vector sáng dễ đọc
    canvas.drawRect(
      Offset.zero & size,
      Paint()..color = const Color(0xFFEFF4F1),
    );

    // 2. Lưới đường phố nền nhẹ
    final gridPaint = Paint()
      ..color = const Color(0xFFCBD5E1).withValues(alpha: 0.45)
      ..strokeWidth = 1;
    const step = 48.0;
    for (var x = 0.0; x < size.width; x += step) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), gridPaint);
    }
    for (var y = 0.0; y < size.height; y += step) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), gridPaint);
    }

    // 3. Sông Sài Gòn
    final riverPath = Path();
    for (var i = 0; i < _saigonRiverPolyline.length; i++) {
      final pt = _project(_saigonRiverPolyline[i], size);
      if (i == 0) {
        riverPath.moveTo(pt.dx, pt.dy);
      } else {
        riverPath.lineTo(pt.dx, pt.dy);
      }
    }
    canvas.drawPath(
      riverPath,
      Paint()
        ..color = const Color(0xFF93C5FD).withValues(alpha: 0.65)
        ..style = PaintingStyle.stroke
        ..strokeWidth = (viewport.zoom - 9.0).clamp(3.0, 16.0)
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );

    // 4. Nhãn khu vực TP.HCM
    for (final district in VietmapSpatialClusterEngine.districts) {
      final pos = _project(GeoPoint(district.lat, district.lng), size);
      if (pos.dx < -40 ||
          pos.dx > size.width + 40 ||
          pos.dy < -20 ||
          pos.dy > size.height + 20) {
        continue;
      }
      final tp = TextPainter(
        text: TextSpan(
          text: district.name,
          style: TextStyle(
            color: const Color(0xFF475569).withValues(alpha: 0.72),
            fontSize: 10,
            fontWeight: FontWeight.w600,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(canvas, pos - Offset(tp.width / 2, tp.height / 2));
      tp.dispose();
    }

    // 5. Vòng làm mờ vị trí P2P (bán kính theo cấu hình động, VD 500m)
    if (showP2pBlurZones && selectedVehicle != null && selectedVehicle!.isP2p) {
      final centerPx = _project(
        GeoPoint(selectedVehicle!.latitude, selectedVehicle!.longitude),
        size,
      );
      const metersPerLatDegree = 111320.0;
      final latDelta = p2pBlurRadiusMeters / metersPerLatDegree;
      final pxRadius =
          (latDelta / (viewport.bounds.maxLat - viewport.bounds.minLat)) *
          size.height;
      final clampedRadius = pxRadius.clamp(18.0, size.shortestSide * 0.42);

      canvas.drawCircle(
        centerPx,
        clampedRadius,
        Paint()..color = const Color(0xFF0E7C66).withValues(alpha: 0.16),
      );
      canvas.drawCircle(
        centerPx,
        clampedRadius,
        Paint()
          ..color = const Color(0xFF0E7C66).withValues(alpha: 0.65)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.6,
      );
    }

    // 6. Vẽ cụm (cluster) hoặc bitmap Symbol Layer từ cache
    final clusterFill = Paint()..color = const Color(0xFF0E7C66);
    final clusterStroke = Paint()
      ..color = Colors.white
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
        final radius = (15.0 + math.log(node.count + 1) * 3.2).clamp(
          16.0,
          28.0,
        );
        canvas.drawCircle(pos, radius, clusterFill);
        canvas.drawCircle(pos, radius, clusterStroke);

        final tp = TextPainter(
          text: TextSpan(
            text: '${node.count}',
            style: const TextStyle(
              color: Colors.white,
              fontSize: 11,
              fontWeight: FontWeight.w700,
            ),
          ),
          textDirection: TextDirection.ltr,
        )..layout();
        tp.paint(canvas, pos - Offset(tp.width / 2, tp.height / 2));
        tp.dispose();
      } else {
        final vehicle = node.singleVehicle;
        final isSelected =
            vehicle != null &&
            selectedVehicle != null &&
            vehicle.id == selectedVehicle!.id;
        final label = Money.vnd(node.minPriceVnd).formatCompact();
        final cachedImage = pinCache.getOrSchedule(
          label: label,
          selected: isSelected,
          backgroundColor: isSelected
              ? const Color(0xFF0E7C66)
              : const Color(0xFFFFFFFF),
          textColor: isSelected
              ? const Color(0xFFFFFFFF)
              : const Color(0xFF0F172A),
          borderColor: isSelected
              ? const Color(0xFF064E3B)
              : const Color(0xFF0E7C66),
          onReady: onBitmapReady,
        );

        if (cachedImage != null) {
          final logicalWidth = cachedImage.width / 2.0;
          final logicalHeight = cachedImage.height / 2.0;
          final dst = Rect.fromCenter(
            center: pos,
            width: logicalWidth,
            height: logicalHeight,
          );
          canvas.drawImageRect(
            cachedImage,
            Rect.fromLTWH(
              0,
              0,
              cachedImage.width.toDouble(),
              cachedImage.height.toDouble(),
            ),
            dst,
            Paint()..filterQuality = FilterQuality.medium,
          );
        } else {
          canvas.drawRRect(
            RRect.fromRectAndRadius(
              Rect.fromCenter(center: pos, width: 46, height: 22),
              const Radius.circular(11),
            ),
            Paint()
              ..color = isSelected ? const Color(0xFF0E7C66) : Colors.white,
          );
        }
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
  bool shouldRepaint(covariant _HcmcSymbolLayerPainter oldDelegate) {
    return oldDelegate.viewport != viewport ||
        oldDelegate.selectedVehicle?.id != selectedVehicle?.id ||
        oldDelegate.showP2pBlurZones != showP2pBlurZones ||
        oldDelegate.p2pBlurRadiusMeters != p2pBlurRadiusMeters ||
        oldDelegate.cacheReady != cacheReady ||
        oldDelegate.nodes.length != nodes.length;
  }
}
