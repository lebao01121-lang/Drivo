import 'package:drivo_core/drivo_core.dart';

import '../entities/ev_settlement_entities.dart';

/// Bộ tính phí chênh lệch pin xe điện EV (`BR-13`, Sprint 8).
///
/// Công thức chuẩn:
/// `(|SoC_In - SoC_Out| <= tolerance) ? 0 : max(0, SoC_In - SoC_Out) * batteryCapacityKwh * kwhUnitPrice`
/// Trong đó `SoC` nằm trong `[0, 100]` và tỷ lệ phần trăm được chia cho 100 khi nhân với `batteryCapacityKwh`.
final class EvSocSettlementCalculator {
  const EvSocSettlementCalculator();

  Result<EvBatterySettlementResult> calculate(EvBatterySettlementInput input) {
    if (input.batteryCapacityKwh <= 0) {
      return const FailureResult<EvBatterySettlementResult>(
        ValidationFailure(
          message: 'Dung lượng pin tiêu chuẩn (kWh) phải lớn hơn 0.',
          code: 'EV_INVALID_CAPACITY',
        ),
      );
    }
    if (input.socInPercent < 0 ||
        input.socInPercent > 100 ||
        input.socOutPercent < 0 ||
        input.socOutPercent > 100) {
      return const FailureResult<EvBatterySettlementResult>(
        ValidationFailure(
          message: 'Chỉ số %SoC pin phải nằm trong khoảng 0 đến 100.',
          code: 'EV_INVALID_SOC_RANGE',
        ),
      );
    }
    if (input.policy.socTolerancePercent < 0) {
      return const FailureResult<EvBatterySettlementResult>(
        ValidationFailure(
          message: 'Ngưỡng dung sai %SoC từ cấu hình không hợp lệ.',
          code: 'EV_INVALID_TOLERANCE',
        ),
      );
    }
    if (input.policy.kwhUnitPriceVnd.isNegative) {
      return const FailureResult<EvBatterySettlementResult>(
        ValidationFailure(
          message: 'Đơn giá điện kWh từ cấu hình không được âm.',
          code: 'EV_INVALID_KWH_PRICE',
        ),
      );
    }

    final rawDelta = input.socInPercent - input.socOutPercent;
    final absDelta = rawDelta.abs();
    final withinTolerance = absDelta <= input.policy.socTolerancePercent;

    if (withinTolerance || rawDelta <= 0) {
      return Success<EvBatterySettlementResult>(
        EvBatterySettlementResult(
          socInPercent: input.socInPercent,
          socOutPercent: input.socOutPercent,
          rawDeltaSocPercent: rawDelta,
          chargeableDeltaSocPercent: 0,
          withinTolerance: withinTolerance,
          energyDeficitKwh: 0,
          evBatteryFee: Money.zero,
          tolerancePercentApplied: input.policy.socTolerancePercent,
          kwhUnitPriceApplied: input.policy.kwhUnitPriceVnd,
        ),
      );
    }

    final deficitRatio = rawDelta / 100.0;
    final deficitKwh = deficitRatio * input.batteryCapacityKwh;
    final feeVnd = (deficitKwh * input.policy.kwhUnitPriceVnd.amount).round();

    return Success<EvBatterySettlementResult>(
      EvBatterySettlementResult(
        socInPercent: input.socInPercent,
        socOutPercent: input.socOutPercent,
        rawDeltaSocPercent: rawDelta,
        chargeableDeltaSocPercent: rawDelta,
        withinTolerance: false,
        energyDeficitKwh: deficitKwh,
        evBatteryFee: Money.vnd(feeVnd),
        tolerancePercentApplied: input.policy.socTolerancePercent,
        kwhUnitPriceApplied: input.policy.kwhUnitPriceVnd,
      ),
    );
  }

  /// Tạo thông báo pháp lý chuẩn về trạm sạc V-Green cho xe VinFast biển trắng (`BR-13`).
  EvVGreenComplianceNotice buildVGreenNotice({
    required bool isVinFastWhitePlate,
  }) {
    return EvVGreenComplianceNotice(
      titleVi: 'Lưu ý pháp lý về chính sách sạc V-Green (Xe điện EV)',
      summaryVi: isVinFastWhitePlate
          ? 'Drivo không gắn huy hiệu miễn phí sạc tại trạm V-Green mặc định. Chủ xe và Khách thuê cần tuân thủ điều kiện biển trắng không kinh doanh vận tải của hãng.'
          : 'Chi phí sạc pin EV trong chuyến đi do Khách thuê chủ động thanh toán theo thực tế và đối soát chênh lệch %SoC lúc trả xe.',
      bulletPointsVi: const <String>[
        'Chính sách ưu đãi sạc V-Green với xe mua từ 10/02/2026 giới hạn tối đa 10 lượt/tháng và phụ thuộc điều kiện hợp đồng của từng xe.',
        'Các dòng VF 3, VF 7, VF 8, VF 9, MPV 7 mang biển trắng cần tuân thủ cam kết sử dụng cá nhân theo điều khoản hãng.',
        'Đối soát pin thực hiện bằng ảnh chụp đồng hồ táp-lô %SoC tại Check-in và Check-out theo đơn giá cấu hình động của hệ thống.',
      ],
      requiresOwnerAcknowledgement: isVinFastWhitePlate,
    );
  }

  /// Kiểm định thông số EV nâng cao (WS 6 — BR-13): đảm bảo tầm hoạt động, dung lượng pin hợp lệ
  /// và không chứa cam kết quảng bá miễn phí sạc V-Green trái quy chế.
  Result<void> validateAdvancedSpec(EvAdvancedSpec spec) {
    if (spec.wltpRangeKm <= 0) {
      return const FailureResult<void>(
        ValidationFailure(
          message: 'Tầm hoạt động WLTP (km) của xe điện phải lớn hơn 0.',
          code: 'EV_INVALID_RANGE_KM',
        ),
      );
    }
    if (spec.batteryCapacityKwh <= 0) {
      return const FailureResult<void>(
        ValidationFailure(
          message: 'Dung lượng pin tiêu chuẩn (kWh) phải lớn hơn 0.',
          code: 'EV_INVALID_SPEC_CAPACITY',
        ),
      );
    }
    final normalizedPolicy = spec.ownerChargingPolicyVi.toLowerCase();
    if (normalizedPolicy.contains('miễn phí') &&
        normalizedPolicy.contains('v-green')) {
      return const FailureResult<void>(
        ValidationFailure(
          message: 'Theo BR-13, không được quảng bá nhãn miễn phí sạc V-Green trên hồ sơ xe điện.',
          code: 'EV_FORBIDDEN_VGREEN_FREE_CLAIM',
        ),
      );
    }
    return const Success<void>(null);
  }
}
