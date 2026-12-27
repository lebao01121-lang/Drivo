import 'dart:typed_data';

import '../../../../core/ocr/dashboard_ocr_engine.dart';
import '../../domain/entities/handover_entities.dart';

/// Dịch vụ OCR táp-lô trên thiết bị cho luồng Bàn giao Check-in/Check-out (WS 6).
///
/// Chuyển đổi kết quả từ `DashboardOcrEngine` (ML Kit Text Recognition adapter / bộ đọc cục bộ)
/// sang thực thể miền `DashboardOcrSuggestion` gồm `%SoC`, `Range (km)`, `ODO (km)` và mức nhiên liệu.
final class DashboardOcrService {
  const DashboardOcrService({DashboardOcrEngine? engine})
    : _engine = engine ?? const OnDeviceDashboardOcrEngine();

  final DashboardOcrEngine _engine;

  Future<DashboardOcrSuggestion> scanDashboard({
    Uint8List? imageBytes,
    String? recognizedTextHint,
    required bool isElectricVehicle,
  }) async {
    final DashboardOcrReading reading;
    if (recognizedTextHint != null && recognizedTextHint.trim().isNotEmpty) {
      reading = await _engine.recognizeFromText(recognizedTextHint);
    } else {
      reading = await _engine.recognizeFromImageBytes(
        imageBytes ?? Uint8List(0),
        fallbackOcrTextHint: recognizedTextHint,
        isElectricVehicle: isElectricVehicle,
      );
    }

    return DashboardOcrSuggestion(
      suggestedOdoKm: reading.suggestedOdoKm,
      suggestedEvSocPercent: reading.suggestedEvSocPercent,
      suggestedRangeKm: reading.suggestedRangeKm,
      suggestedFuelPercent: reading.suggestedFuelPercent,
      rawRecognizedText: reading.rawRecognizedText,
      confidence: reading.confidence,
      engineName: reading.engineName,
      userConfirmed: false,
    );
  }
}
