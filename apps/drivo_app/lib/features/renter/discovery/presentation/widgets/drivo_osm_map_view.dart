import 'dart:async';

import 'package:drivo_design_system/drivo_design_system.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../dev_poc_lab/poc2_map/map_adapter.dart';

/// Bản đồ OpenStreetMap thực tế dùng chung cho màn Bản đồ xe tự lái (`/r/map`)
/// và chế độ xem bản đồ trong Tìm kiếm (`/r/search`).
///
/// - Sử dụng tile OpenStreetMap miễn phí, không cần API key (`tile.openstreetmap.org`).
/// - Giữ nguyên vòng tròn làm mờ vị trí P2P (`blurRadiusMeters`, mặc định 750m) trước khi cọc.
/// - Ghim cụm xe hoặc giá thuê từng xe trực tiếp trên bản đồ; chạm cụm để phóng to, chạm ghim để chọn xe.
class DrivoOsmMapView extends StatefulWidget {
  const DrivoOsmMapView({
    required this.viewportNotifier,
    required this.nodes,
    required this.blurRadiusMeters,
    required this.selectedVehicleId,
    required this.onTapVehicle,
    required this.onClusterZoom,
    this.showAttribution = true,
    super.key,
  });

  final ValueNotifier<MapCameraViewport> viewportNotifier;
  final List<MapClusterNode> nodes;
  final int blurRadiusMeters;
  final String? selectedVehicleId;
  final ValueChanged<String> onTapVehicle;
  final void Function(double lat, double lng, double zoom) onClusterZoom;
  final bool showAttribution;

  @override
  State<DrivoOsmMapView> createState() => _DrivoOsmMapViewState();
}

class _DrivoOsmMapViewState extends State<DrivoOsmMapView> {
  final MapController _mapController = MapController();
  bool _isSyncingFromMap = false;

  @override
  void initState() {
    super.initState();
    widget.viewportNotifier.addListener(_onExternalViewportChanged);
  }

  @override
  void didUpdateWidget(covariant DrivoOsmMapView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.viewportNotifier != widget.viewportNotifier) {
      oldWidget.viewportNotifier.removeListener(_onExternalViewportChanged);
      widget.viewportNotifier.addListener(_onExternalViewportChanged);
    }
  }

  @override
  void dispose() {
    widget.viewportNotifier.removeListener(_onExternalViewportChanged);
    _mapController.dispose();
    super.dispose();
  }

  void _onExternalViewportChanged() {
    if (_isSyncingFromMap || !mounted) {
      return;
    }
    final vp = widget.viewportNotifier.value;
    try {
      _mapController.move(
        LatLng(vp.center.latitude, vp.center.longitude),
        vp.zoom.clamp(10.0, 17.5),
      );
    } catch (_) {
      // MapController có thể chưa gắn ở khung hình đầu tiên.
    }
  }

  String _formatShortPrice(int vnd) {
    final k = (vnd / 1000).round();
    if (k >= 1000) {
      final m = vnd / 1000000;
      return '${m.toStringAsFixed(m.truncateToDouble() == m ? 0 : 1)}tr';
    }
    return '${k}k';
  }

  @override
  Widget build(BuildContext context) {
    final initialVp = widget.viewportNotifier.value;
    final blurCircles = <CircleMarker>[];
    final markers = <Marker>[];

    for (final node in widget.nodes) {
      final point = LatLng(node.latitude, node.longitude);
      if (node.isCluster) {
        markers.add(
          Marker(
            point: point,
            width: 44,
            height: 44,
            child: GestureDetector(
              onTap: () {
                final nextZoom = (widget.viewportNotifier.value.zoom + 1.6)
                    .clamp(11.0, 16.5);
                widget.onClusterZoom(node.latitude, node.longitude, nextZoom);
                unawaited(
                  Future<void>.microtask(() {
                    try {
                      _mapController.move(point, nextZoom);
                    } catch (_) {}
                  }),
                );
              },
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: DrivoHomeTokens.electricTealDark,
                  shape: BoxShape.circle,
                  border: Border.all(color: Colors.white, width: 2.5),
                  boxShadow: const <BoxShadow>[
                    BoxShadow(
                      color: Color(0x330F2336),
                      blurRadius: 8,
                      offset: Offset(0, 3),
                    ),
                  ],
                ),
                child: Center(
                  child: Text(
                    '${node.count}',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 13,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
        continue;
      }

      final vehicle = node.singleVehicle;
      if (vehicle == null) {
        continue;
      }
      final isSelected = vehicle.id == widget.selectedVehicleId;

      if (vehicle.isP2p && widget.blurRadiusMeters > 0) {
        blurCircles.add(
          CircleMarker(
            point: point,
            radius: widget.blurRadiusMeters.toDouble(),
            useRadiusInMeter: true,
            color: DrivoHomeTokens.electricTeal.withValues(
              alpha: isSelected ? 0.22 : 0.12,
            ),
            borderColor: DrivoHomeTokens.electricTealDark.withValues(
              alpha: isSelected ? 0.72 : 0.38,
            ),
            borderStrokeWidth: isSelected ? 2.0 : 1.2,
          ),
        );
      }

      markers.add(
        Marker(
          point: point,
          width: 84,
          height: 36,
          child: GestureDetector(
            onTap: () => widget.onTapVehicle(vehicle.id),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 140),
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
              decoration: BoxDecoration(
                color: isSelected
                    ? DrivoHomeTokens.deepNavy
                    : DrivoHomeTokens.surfaceWhite,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(
                  color: isSelected
                      ? DrivoHomeTokens.electricTeal
                      : DrivoHomeTokens.electricTealDark.withValues(alpha: 0.7),
                  width: isSelected ? 2.0 : 1.2,
                ),
                boxShadow: const <BoxShadow>[
                  BoxShadow(
                    color: Color(0x260F2336),
                    blurRadius: 6,
                    offset: Offset(0, 2),
                  ),
                ],
              ),
              child: Center(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    _formatShortPrice(vehicle.dailyAllInVnd),
                    maxLines: 1,
                    softWrap: false,
                    style: TextStyle(
                      fontSize: 12,
                      height: 1.1,
                      fontWeight: FontWeight.w800,
                      decoration: TextDecoration.none,
                      color: isSelected
                          ? Colors.white
                          : DrivoHomeTokens.deepNavy,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
    }

    return Stack(
      children: <Widget>[
        FlutterMap(
          mapController: _mapController,
          options: MapOptions(
            initialCenter: LatLng(
              initialVp.center.latitude,
              initialVp.center.longitude,
            ),
            initialZoom: initialVp.zoom.clamp(10.0, 17.0),
            minZoom: 10.0,
            maxZoom: 18.0,
            onPositionChanged: (camera, hasGesture) {
              if (!hasGesture) {
                return;
              }
              _isSyncingFromMap = true;
              final center = camera.center;
              widget.viewportNotifier.value = widget.viewportNotifier.value
                  .copyWith(
                    center: GeoPoint(center.latitude, center.longitude),
                    zoom: camera.zoom,
                  );
              _isSyncingFromMap = false;
            },
          ),
          children: <Widget>[
            TileLayer(
              urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
              userAgentPackageName: 'vn.drivo.app',
              maxZoom: 19,
            ),
            if (blurCircles.isNotEmpty) CircleLayer(circles: blurCircles),
            if (markers.isNotEmpty) MarkerLayer(markers: markers),
          ],
        ),
        if (widget.showAttribution)
          const Positioned(
            left: 10,
            bottom: 10,
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: Color(0xCCFFFFFF),
                borderRadius: BorderRadius.all(Radius.circular(8)),
              ),
              child: Padding(
                padding: EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                child: Text(
                  '© OpenStreetMap',
                  style: TextStyle(
                    fontSize: 10,
                    height: 1.2,
                    fontWeight: FontWeight.w600,
                    decoration: TextDecoration.none,
                    color: DrivoHomeTokens.bodySlate,
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}
