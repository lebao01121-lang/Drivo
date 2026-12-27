import 'package:drivo_core/drivo_core.dart';

import 'pricing_entities.dart';

/// Hợp đồng lưu trữ & đồng bộ bảng giá preset và phụ phí trong trần BR-03.
abstract interface class OwnerPricingRepository {
  Future<Result<List<VehiclePricingProfile>>> fetchAllVehiclePricing();

  Future<Result<VehiclePresetPricing>> savePresetPricing(
    VehiclePresetPricing pricing, {
    required String idempotencyKey,
  });

  Future<Result<VehicleSurchargeSettings>> saveSurchargeSettings(
    VehicleSurchargeSettings settings, {
    required String idempotencyKey,
  });

  /// Tải danh sách Gợi ý giá động V2.0 theo thành phố / khu vực / lễ / tỷ lệ lấp đầy (WS 5).
  Future<Result<List<DynamicPricingSuggestion>>>
  fetchDynamicPricingSuggestions();

  /// Áp dụng 1 chạm Gợi ý giá động đã kẹp chặt trong `[min_floor, max_ceiling]`.
  Future<Result<DynamicPricingSuggestion>> applyDynamicPricingSuggestion({
    required DynamicPricingSuggestion suggestion,
    required String idempotencyKey,
  });

  /// Cập nhật khung `[min_floor, max_ceiling]` & công tắc tự động điều chỉnh.
  Future<Result<DynamicPricingSuggestion>> updateDynamicPricingBounds({
    required String vehicleId,
    required DynamicPricingBounds bounds,
    required String idempotencyKey,
  });
}
