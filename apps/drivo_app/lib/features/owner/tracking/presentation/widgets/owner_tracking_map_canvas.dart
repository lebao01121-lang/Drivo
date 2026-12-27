import 'package:drivo_design_system/drivo_design_system.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../dev_poc_lab/poc2_map/map_adapter.dart';
import '../../domain/tracking_entities.dart';

/// Bản đồ An ninh GPS tích hợp [DrivoMapAdapter] (tương thích Vietmap / MapLibre Style).
///
/// Khi cảnh báo `< L3`, hiển thị vòng tròn vùng riêng tư (làm mờ định kỳ 15–30 phút).
/// Khi cảnh báo `≥ L3`, hiển thị điểm định vị WebSocket thời gian thực nổi bật.
class OwnerTrackingMapCanvas extends StatefulWidget {
  const OwnerTrackingMapCanvas({required this.snapshot, super.key});

  final VehicleTrackingSnapshot snapshot;

  @override
  State<OwnerTrackingMapCanvas> createState() => _OwnerTrackingMapCanvasState();
}

class _OwnerTrackingMapCanvasState extends State<OwnerTrackingMapCanvas> {
  static const DrivoMapAdapter _mapAdapter = VietmapSpatialClusterEngine(
    styleUrl: 'https://maps.vietmap.vn/api/maps/light/styles.json',
  );

  double _zoom = 13.4;

  @override
  Widget build(BuildContext context) {
    final point = widget.snapshot.telemetry;
    final isRealtime =
        widget.snapshot.refreshDecision.mode ==
        TrackingRefreshMode.realtimeWebSocket;

    final viewport = MapCameraViewport(
      center: GeoPoint(point.latitude, point.longitude),
      zoom: _zoom,
      bounds: MapCameraViewport.boundsFromCenter(
        GeoPoint(point.latitude, point.longitude),
        _zoom,
      ),
    );

    final pin = MapVehiclePin(
      id: widget.snapshot.vehicleId,
      title: widget.snapshot.vehicleTitle,
      district: point.zoneLabel,
      latitude: point.latitude,
      longitude: point.longitude,
      dailyAllInVnd: 0,
      isP2p: !isRealtime,
      transmission: 'AT',
      fuelType: 'GPS',
      instantBook: false,
    );

    final nodes = _mapAdapter.clusterForViewport(
      vehicles: <MapVehiclePin>[pin],
      viewport: viewport,
    );

    final accentColor = isRealtime
        ? DrivoOwnerTokens.dangerRed
        : DrivoOwnerTokens.electricTeal;
    final zoneFill = isRealtime
        ? DrivoOwnerTokens.dangerRed.withValues(alpha: 0.16)
        : DrivoOwnerTokens.electricTeal.withValues(alpha: 0.16);

    return DecoratedBox(
      decoration: BoxDecoration(
        color: DrivoOwnerTokens.surfaceWhite,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: DrivoOwnerTokens.cardBorder),
        boxShadow: const <BoxShadow>[
          BoxShadow(
            color: Color(0x0D0F2336),
            blurRadius: 12,
            offset: Offset(0, 4),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
              color: DrivoOwnerTokens.deepNavy,
              child: Wrap(
                spacing: 8,
                runSpacing: 4,
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: <Widget>[
                  Text(
                    '${_mapAdapter.adapterName} · Zoom ${_zoom.toStringAsFixed(1)}',
                    style: const TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                      color: DrivoOwnerTokens.surfaceWhite,
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      color: DrivoOwnerTokens.electricTeal.withValues(
                        alpha: 0.22,
                      ),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      'Nodes: ${nodes.length}',
                      style: const TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: DrivoOwnerTokens.iceTintBg,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            SizedBox(
              height: 204,
              width: double.infinity,
              child: Stack(
                children: <Widget>[
                  Positioned.fill(
                    child: DecoratedBox(
                      decoration: const BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: <Color>[Color(0xFFF3FAFC), Color(0xFFF8FAFC)],
                        ),
                      ),
                      child: RepaintBoundary(
                        child: CustomPaint(
                          painter: _TrackingMapPainter(
                            gridColor: DrivoOwnerTokens.cardBorder.withValues(
                              alpha: 0.75,
                            ),
                            zoneColor: zoneFill,
                            borderColor: accentColor,
                            isRealtime: isRealtime,
                          ),
                        ),
                      ),
                    ),
                  ),
                  Center(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 52),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: <Widget>[
                          Container(
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              color: isRealtime
                                  ? DrivoOwnerTokens.dangerRed
                                  : DrivoOwnerTokens.deepNavy,
                              shape: BoxShape.circle,
                              boxShadow: <BoxShadow>[
                                BoxShadow(
                                  color: accentColor.withValues(alpha: 0.35),
                                  blurRadius: 10,
                                  spreadRadius: 2,
                                ),
                              ],
                            ),
                            child: Icon(
                              isRealtime
                                  ? Icons.warning_amber_rounded
                                  : Icons.directions_car_filled_outlined,
                              color: DrivoOwnerTokens.surfaceWhite,
                              size: 22,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 5,
                            ),
                            decoration: BoxDecoration(
                              color: DrivoOwnerTokens.surfaceWhite.withValues(
                                alpha: 0.95,
                              ),
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(
                                color: accentColor,
                                width: 1.2,
                              ),
                            ),
                            child: Text(
                              isRealtime
                                  ? '${widget.snapshot.licensePlate} · ${point.latitude.toStringAsFixed(4)}, ${point.longitude.toStringAsFixed(4)}'
                                  : '${widget.snapshot.licensePlate} · Vùng P2P (~${point.latitude.toStringAsFixed(2)}, ${point.longitude.toStringAsFixed(2)})',
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w800,
                                color: DrivoOwnerTokens.deepNavy,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  Positioned(
                    right: 10,
                    bottom: 10,
                    child: Column(
                      children: <Widget>[
                        IconButton.filledTonal(
                          key: const Key('tracking_map_zoom_in_btn'),
                          style: IconButton.styleFrom(
                            backgroundColor: DrivoOwnerTokens.surfaceWhite,
                            foregroundColor: DrivoOwnerTokens.deepNavy,
                            side: const BorderSide(
                              color: DrivoOwnerTokens.cardBorder,
                            ),
                          ),
                          onPressed: () {
                            setState(() {
                              _zoom = (_zoom + 0.8).clamp(10.5, 16.5);
                            });
                          },
                          icon: const Icon(Icons.add, size: 18),
                        ),
                        const SizedBox(height: 4),
                        IconButton.filledTonal(
                          key: const Key('tracking_map_zoom_out_btn'),
                          style: IconButton.styleFrom(
                            backgroundColor: DrivoOwnerTokens.surfaceWhite,
                            foregroundColor: DrivoOwnerTokens.deepNavy,
                            side: const BorderSide(
                              color: DrivoOwnerTokens.cardBorder,
                            ),
                          ),
                          onPressed: () {
                            setState(() {
                              _zoom = (_zoom - 0.8).clamp(10.5, 16.5);
                            });
                          },
                          icon: const Icon(Icons.remove, size: 18),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _TrackingMapPainter extends CustomPainter {
  const _TrackingMapPainter({
    required this.gridColor,
    required this.zoneColor,
    required this.borderColor,
    required this.isRealtime,
  });

  final Color gridColor;
  final Color zoneColor;
  final Color borderColor;
  final bool isRealtime;

  @override
  void paint(Canvas canvas, Size size) {
    final gridPaint = Paint()
      ..color = gridColor
      ..strokeWidth = 1;

    const step = 28.0;
    for (var x = 0.0; x < size.width; x += step) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), gridPaint);
    }
    for (var y = 0.0; y < size.height; y += step) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), gridPaint);
    }

    final center = Offset(size.width / 2, size.height / 2);
    final radius = isRealtime ? 38.0 : 66.0;
    canvas.drawCircle(
      center,
      radius,
      Paint()
        ..color = zoneColor
        ..style = PaintingStyle.fill,
    );
    canvas.drawCircle(
      center,
      radius,
      Paint()
        ..color = borderColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = isRealtime ? 2.4 : 1.6,
    );
  }

  @override
  bool shouldRepaint(covariant _TrackingMapPainter oldDelegate) {
    return oldDelegate.isRealtime != isRealtime ||
        oldDelegate.borderColor != borderColor;
  }
}
