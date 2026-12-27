import 'package:drivo_core/drivo_core.dart';

/// Cấu hình tính phí chênh lệch pin EV (`BR-13`) đọc động từ `SystemConfig`.
final class EvSettlementPolicyConfig {
  const EvSettlementPolicyConfig({
    required this.socTolerancePercent,
    required this.kwhUnitPriceVnd,
  });

  /// Dung sai chênh lệch %SoC không tính phí (đọc từ `ev.soc_tolerance_percent`).
  final double socTolerancePercent;

  /// Đơn giá điện quy đổi mỗi kWh tính bằng đồng VNĐ (đọc từ `ev.kwh_unit_price_vnd`).
  final Money kwhUnitPriceVnd;
}

/// Thông số đầu vào để đối soát pin xe điện EV khi Check-out (`BR-13`).
final class EvBatterySettlementInput {
  const EvBatterySettlementInput({
    required this.bookingId,
    required this.vehicleName,
    required this.isVinFastWhitePlate,
    required this.batteryCapacityKwh,
    required this.socInPercent,
    required this.socOutPercent,
    required this.policy,
    this.dashboardInPhotoRef,
    this.dashboardOutPhotoRef,
  });

  final String bookingId;
  final String vehicleName;
  final bool isVinFastWhitePlate;
  final double batteryCapacityKwh;
  final double socInPercent;
  final double socOutPercent;
  final EvSettlementPolicyConfig policy;
  final String? dashboardInPhotoRef;
  final String? dashboardOutPhotoRef;
}

/// Kết quả đối soát chênh lệch pin EV theo công thức `BR-13`.
final class EvBatterySettlementResult {
  const EvBatterySettlementResult({
    required this.socInPercent,
    required this.socOutPercent,
    required this.rawDeltaSocPercent,
    required this.chargeableDeltaSocPercent,
    required this.withinTolerance,
    required this.energyDeficitKwh,
    required this.evBatteryFee,
    required this.tolerancePercentApplied,
    required this.kwhUnitPriceApplied,
  });

  final double socInPercent;
  final double socOutPercent;

  /// `SoC_In - SoC_Out` (dương nếu trả thiếu pin, âm nếu trả dư pin).
  final double rawDeltaSocPercent;

  /// Mức `%SoC` bị tính phí sau khi áp dung sai và `max(0, SoC_In - SoC_Out)`.
  final double chargeableDeltaSocPercent;

  /// `true` nếu `|SoC_In - SoC_Out| <= tolerance`.
  final bool withinTolerance;

  /// Số kWh thiếu quy đổi từ phần trăm pin.
  final double energyDeficitKwh;

  /// Phụ phí pin EV làm tròn sang số nguyên VNĐ (`Money`).
  final Money evBatteryFee;

  final double tolerancePercentApplied;
  final Money kwhUnitPriceApplied;
}

/// Thông báo pháp lý về chính sách sạc V-Green cho xe điện VinFast biển trắng (`BR-13`).
///
/// Quy tắc bất biến: KHÔNG bao giờ gắn huy hiệu miễn phí sạc V-Green mặc định trên thẻ xe.
final class EvVGreenComplianceNotice {
  const EvVGreenComplianceNotice({
    required this.titleVi,
    required this.summaryVi,
    required this.bulletPointsVi,
    required this.requiresOwnerAcknowledgement,
  });

  /// Bất biến `BR-13`: Không hiển thị huy hiệu miễn phí sạc V-Green trên danh sách/chi tiết xe.
  static const bool allowVGreenFreeChargingBadge = false;

  final String titleVi;
  final String summaryVi;
  final List<String> bulletPointsVi;
  final bool requiresOwnerAcknowledgement;
}

/// Chuẩn cổng sạc hỗ trợ cho bộ tiêu chí xe điện EV nâng cao (WS 6 — BR-13).
enum EvChargingPortType {
  type2Ac('TYPE2_AC', 'AC Type 2 (Sạc thường 7–11 kW)'),
  ccs2DcFast('CCS2_DC', 'DC CCS2 (Sạc nhanh 60–150 kW)'),
  acAndDcCombo('AC_DC_COMBO', 'Tổ hợp AC Type 2 + DC CCS2');

  const EvChargingPortType(this.apiValue, this.labelVi);

  final String apiValue;
  final String labelVi;
}

/// Thông số kỹ thuật nâng cao của xe điện EV hiển thị cho khách thuê & chủ xe (WS 6).
///
/// Bất biến `BR-13`: Không bao giờ tự động gắn huy hiệu miễn phí sạc V-Green.
final class EvAdvancedSpec {
  const EvAdvancedSpec({
    required this.vehicleName,
    required this.wltpRangeKm,
    required this.chargingPortType,
    required this.batteryCapacityKwh,
    required this.fastCharge10To80Minutes,
    required this.ownerChargingPolicyVi,
    required this.isVinFastWhitePlate,
  });

  /// Bất biến pháp lý `BR-13`: Cấm gắn huy hiệu miễn phí sạc V-Green mặc định.
  static const bool allowVGreenFreeChargingBadge = false;

  final String vehicleName;
  final int wltpRangeKm;
  final EvChargingPortType chargingPortType;
  final double batteryCapacityKwh;
  final int fastCharge10To80Minutes;
  final String ownerChargingPolicyVi;
  final bool isVinFastWhitePlate;

  EvAdvancedSpec copyWith({
    String? vehicleName,
    int? wltpRangeKm,
    EvChargingPortType? chargingPortType,
    double? batteryCapacityKwh,
    int? fastCharge10To80Minutes,
    String? ownerChargingPolicyVi,
    bool? isVinFastWhitePlate,
  }) {
    return EvAdvancedSpec(
      vehicleName: vehicleName ?? this.vehicleName,
      wltpRangeKm: wltpRangeKm ?? this.wltpRangeKm,
      chargingPortType: chargingPortType ?? this.chargingPortType,
      batteryCapacityKwh: batteryCapacityKwh ?? this.batteryCapacityKwh,
      fastCharge10To80Minutes:
          fastCharge10To80Minutes ?? this.fastCharge10To80Minutes,
      ownerChargingPolicyVi:
          ownerChargingPolicyVi ?? this.ownerChargingPolicyVi,
      isVinFastWhitePlate: isVinFastWhitePlate ?? this.isVinFastWhitePlate,
    );
  }
}

/// Nguồn dữ liệu Telemetry EV V2.0 (WS 5): OAuth2 OEM trực tiếp hoặc tự động fallback sang OCR táp-lô + ΔSoC.
enum EvTelemetryDataSource {
  oemOAuthLive('OEM_OAUTH_LIVE', 'OEM OAuth2 Trực tiếp', 'Live OEM OAuth2'),
  mlKitOcrFallback(
    'OCR_FALLBACK',
    'Dự phòng ML Kit OCR + ΔSoC',
    'ML Kit OCR + ΔSoC Fallback',
  );

  const EvTelemetryDataSource(this.apiValue, this.labelVi, this.labelEn);
  final String apiValue;
  final String labelVi;
  final String labelEn;
}

/// Ảnh chụp Telemetry EV OEM trực tiếp qua OAuth2 của Chủ xe (WS 5 — V2.0).
/// Bất biến: KHÔNG bao giờ bật huy hiệu sạc miễn phí V-Green.
final class EvOemTelemetrySnapshot {
  const EvOemTelemetrySnapshot({
    required this.vehicleId,
    required this.oemProvider,
    required this.source,
    required this.ownerOAuthConsentGranted,
    required this.socPercent,
    required this.estimatedRangeKm,
    required this.chargingStatus,
    required this.vinfastWhitePlateComplianceNote,
    required this.syncedAtUtc,
  });

  /// Bất biến pháp lý BR-13: Cấm gắn huy hiệu ưu đãi sạc miễn phí mặc định.
  static const bool allowFreeChargingPromoBadge = false;

  final String vehicleId;
  final String oemProvider;
  final EvTelemetryDataSource source;
  final bool ownerOAuthConsentGranted;
  final double socPercent;
  final int estimatedRangeKm;
  final String chargingStatus;
  final String vinfastWhitePlateComplianceNote;
  final DateTime syncedAtUtc;

  bool get isOemLive => source == EvTelemetryDataSource.oemOAuthLive;
}

/// Bản ghi hóa đơn trạm sạc đối tác đồng bộ tự động (WS 5 — V2.0).
final class EvPartnerChargingInvoice {
  const EvPartnerChargingInvoice({
    required this.chargingInvoiceId,
    required this.vehicleId,
    required this.partnerStationNetwork,
    required this.kwhDelivered,
    required this.unitPriceVnd,
    required this.totalVnd,
    required this.complianceNote,
  });

  final String chargingInvoiceId;
  final String vehicleId;
  final String partnerStationNetwork;
  final double kwhDelivered;
  final Money unitPriceVnd;
  final Money totalVnd;
  final String complianceNote;
}

/// Nghiệp vụ thuần Dart kết nối `EvOemProviderAdapter` OAuth2 và tự động fallback sang OCR + ΔSoC khi OEM không khả dụng.
final class ResolveEvOemOrOcrFallbackUseCase {
  const ResolveEvOemOrOcrFallbackUseCase();

  Result<void> validateOwnerOAuthConsent({
    required String oemProvider,
    required bool ownerConsentGranted,
  }) {
    if (oemProvider.trim().isEmpty) {
      return const FailureResult<void>(
        ValidationFailure(
          message: 'Vui lòng chọn nhà cung cấp OEM xe điện trước khi kết nối OAuth2.',
          code: 'EV_OEM_PROVIDER_REQUIRED',
        ),
      );
    }
    if (!ownerConsentGranted) {
      return const FailureResult<void>(
        ValidationFailure(
          message: 'Chủ xe bắt buộc cấp quyền OAuth2 rõ ràng để đồng bộ %SoC & trạng thái sạc từ OEM.',
          code: 'EV_OEM_OWNER_CONSENT_REQUIRED',
        ),
      );
    }
    return const Success<void>(null);
  }

  EvOemTelemetrySnapshot buildFallbackToOcrSnapshot({
    required String vehicleId,
    required String oemProvider,
    required double ocrSocPercent,
    required int ocrEstimatedRangeKm,
    required DateTime nowUtc,
  }) {
    return EvOemTelemetrySnapshot(
      vehicleId: vehicleId,
      oemProvider: oemProvider,
      source: EvTelemetryDataSource.mlKitOcrFallback,
      ownerOAuthConsentGranted: false,
      socPercent: ocrSocPercent.clamp(0.0, 100.0),
      estimatedRangeKm: ocrEstimatedRangeKm < 0 ? 0 : ocrEstimatedRangeKm,
      chargingStatus: 'IDLE_OCR_FALLBACK',
      vinfastWhitePlateComplianceNote: 'Xe điện biển trắng tự thanh toán phí sạc thực tế tại trạm công cộng và đối soát ΔSoC minh bạch.',
      syncedAtUtc: nowUtc,
    );
  }

  Result<EvPartnerChargingInvoice> buildPartnerChargingInvoice({
    required String invoiceId,
    required String vehicleId,
    required String partnerStationNetwork,
    required double kwhDelivered,
    required Money unitPriceVnd,
  }) {
    if (kwhDelivered <= 0) {
      return const FailureResult<EvPartnerChargingInvoice>(
        ValidationFailure(
          message: 'Sản lượng điện sạc (kWh) phải lớn hơn 0.',
          code: 'EV_CHARGING_INVALID_KWH',
        ),
      );
    }
    final totalInt = (kwhDelivered * unitPriceVnd.amount).round();
    return Success<EvPartnerChargingInvoice>(
      EvPartnerChargingInvoice(
        chargingInvoiceId: invoiceId,
        vehicleId: vehicleId,
        partnerStationNetwork: partnerStationNetwork.trim().isEmpty
            ? 'EV_PARTNER_DC'
            : partnerStationNetwork.trim(),
        kwhDelivered: kwhDelivered,
        unitPriceVnd: unitPriceVnd,
        totalVnd: Money.vnd(totalInt),
        complianceNote: 'Hóa đơn sạc thực tế từ trạm đối tác — tuân thủ chính sách BR-13 (không gắn nhãn sạc miễn phí mặc định).',
      ),
    );
  }
}
