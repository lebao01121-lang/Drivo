import 'package:drivo_core/drivo_core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import '../../../../core/config/feature_flags_provider.dart';
import '../../../../core/config/system_config_provider.dart';
import '../../fleet/application/fleet_controller.dart';
import '../../fleet/domain/fleet_role.dart';
import '../data/pricing_repository_impl.dart';
import '../domain/pricing_entities.dart';
import '../domain/pricing_usecases.dart';

/// Trạng thái bảng giá preset (ngày thường/cuối tuần/Lễ Tết trong trần `SystemConfig`),
/// phụ phí BR-03 và Gợi ý giá động V2.0 (WS 5 — gated by `flag_v20_dynamic_pricing_suggest`).
final class OwnerPricingState {
  const OwnerPricingState({
    required this.policy,
    required this.activeRole,
    required this.profiles,
    this.dynamicSuggestions = const <DynamicPricingSuggestion>[],
    this.dynamicPricingEnabled = true,
    this.selectedVehicleId,
    this.isLoading = false,
    this.isSaving = false,
    this.errorMessage,
    this.feedbackMessage,
  });

  final PricingPolicyConfig policy;
  final FleetMemberRole activeRole;
  final List<VehiclePricingProfile> profiles;
  final List<DynamicPricingSuggestion> dynamicSuggestions;
  final bool dynamicPricingEnabled;
  final String? selectedVehicleId;
  final bool isLoading;
  final bool isSaving;
  final String? errorMessage;
  final String? feedbackMessage;

  bool get canManagePricing => const FleetPermissionPolicy().canPerform(
    activeRole,
    OwnerModuleCapability.managePricing,
  );

  VehiclePricingProfile? get selectedProfile {
    if (profiles.isEmpty) {
      return null;
    }
    if (selectedVehicleId == null) {
      return profiles.first;
    }
    return profiles
            .where((p) => p.preset.vehicleId == selectedVehicleId)
            .firstOrNull ??
        profiles.first;
  }

  DynamicPricingSuggestion? get selectedDynamicSuggestion {
    final targetId = selectedProfile?.preset.vehicleId ?? selectedVehicleId;
    if (targetId == null || dynamicSuggestions.isEmpty) {
      return null;
    }
    return dynamicSuggestions.where((s) => s.vehicleId == targetId).firstOrNull;
  }

  OwnerPricingState copyWith({
    PricingPolicyConfig? policy,
    FleetMemberRole? activeRole,
    List<VehiclePricingProfile>? profiles,
    List<DynamicPricingSuggestion>? dynamicSuggestions,
    bool? dynamicPricingEnabled,
    String? selectedVehicleId,
    bool? isLoading,
    bool? isSaving,
    String? errorMessage,
    String? feedbackMessage,
    bool clearMessages = false,
  }) {
    return OwnerPricingState(
      policy: policy ?? this.policy,
      activeRole: activeRole ?? this.activeRole,
      profiles: profiles ?? this.profiles,
      dynamicSuggestions: dynamicSuggestions ?? this.dynamicSuggestions,
      dynamicPricingEnabled:
          dynamicPricingEnabled ?? this.dynamicPricingEnabled,
      selectedVehicleId: selectedVehicleId ?? this.selectedVehicleId,
      isLoading: isLoading ?? this.isLoading,
      isSaving: isSaving ?? this.isSaving,
      errorMessage: clearMessages ? null : (errorMessage ?? this.errorMessage),
      feedbackMessage: clearMessages
          ? null
          : (feedbackMessage ?? this.feedbackMessage),
    );
  }
}

final pricingPolicyProvider = Provider.autoDispose<PricingPolicyConfig>((ref) {
  final sysConfig = ref.watch(systemConfigProvider);
  final mapper = ref.watch(pricingPolicyMapperProvider);
  return mapper.fromSystemConfig(sysConfig);
});

/// Controller Riverpod 3.x (`autoDispose`) cho cấu hình giá preset & phụ phí BR-03.
final class OwnerPricingController extends Notifier<OwnerPricingState> {
  static const Uuid _uuid = Uuid();
  static const ValidatePresetPricingUseCase _presetValidator =
      ValidatePresetPricingUseCase();
  static const ValidateSurchargeSettingsUseCase _surchargeValidator =
      ValidateSurchargeSettingsUseCase();
  static const EvaluateDynamicPricingSuggestionUseCase _dynamicEvaluator =
      EvaluateDynamicPricingSuggestionUseCase();

  @override
  OwnerPricingState build() {
    final policy = ref.watch(pricingPolicyProvider);
    final activeRole = ref.watch(ownerActiveFleetRoleProvider);
    final flags = ref.watch(featureFlagsProvider);
    final dynamicEnabled = flags.isDynamicPricingSuggestEnabled;
    Future<void>.microtask(loadPricing);
    return OwnerPricingState(
      policy: policy,
      activeRole: activeRole,
      profiles: const <VehiclePricingProfile>[],
      dynamicPricingEnabled: dynamicEnabled,
      isLoading: true,
    );
  }

  Future<void> loadPricing() async {
    state = state.copyWith(isLoading: true, clearMessages: true);
    final repo = ref.read(ownerPricingRepositoryProvider);
    final result = await repo.fetchAllVehiclePricing();
    final suggestionsRes = await repo.fetchDynamicPricingSuggestions();
    if (!ref.mounted) {
      return;
    }
    final suggestions = suggestionsRes.when(
      success: (list) => list,
      failure: (_) => state.dynamicSuggestions,
    );
    result.when(
      success: (profiles) {
        state = state.copyWith(
          profiles: profiles,
          dynamicSuggestions: suggestions,
          selectedVehicleId:
              state.selectedVehicleId ??
              (profiles.isNotEmpty ? profiles.first.preset.vehicleId : null),
          isLoading: false,
        );
      },
      failure: (failure) {
        state = state.copyWith(isLoading: false, errorMessage: failure.message);
      },
    );
  }

  void selectVehicle(String vehicleId) {
    state = state.copyWith(selectedVehicleId: vehicleId, clearMessages: true);
  }

  Future<Result<VehiclePresetPricing>> savePresetPricing(
    VehiclePresetPricing pricing,
  ) async {
    final validation = _presetValidator(
      pricing: pricing,
      policy: state.policy,
      actorRole: state.activeRole,
    );
    if (validation is FailureResult<void>) {
      state = state.copyWith(errorMessage: validation.error.message);
      return FailureResult<VehiclePresetPricing>(validation.error);
    }

    state = state.copyWith(isSaving: true, clearMessages: true);
    final repo = ref.read(ownerPricingRepositoryProvider);
    final result = await repo.savePresetPricing(
      pricing,
      idempotencyKey: _uuid.v4(),
    );
    if (!ref.mounted) {
      return result;
    }

    return result.when(
      success: (saved) async {
        await loadPricing();
        final lockNotice = saved.hasLockedBookings
            ? ' (${saved.lockedActiveBookingsCount} đơn đã đặt trước đó giữ nguyên giá đã khóa).'
            : '';
        state = state.copyWith(
          isSaving: false,
          feedbackMessage: 'Đã lưu bảng giá preset mới$lockNotice',
        );
        return Success<VehiclePresetPricing>(saved);
      },
      failure: (failure) {
        state = state.copyWith(isSaving: false, errorMessage: failure.message);
        return FailureResult<VehiclePresetPricing>(failure);
      },
    );
  }

  Future<Result<VehicleSurchargeSettings>> saveSurchargeSettings(
    VehicleSurchargeSettings settings,
  ) async {
    final validation = _surchargeValidator(
      settings: settings,
      policy: state.policy,
      actorRole: state.activeRole,
    );
    if (validation is FailureResult<void>) {
      state = state.copyWith(errorMessage: validation.error.message);
      return FailureResult<VehicleSurchargeSettings>(validation.error);
    }

    state = state.copyWith(isSaving: true, clearMessages: true);
    final repo = ref.read(ownerPricingRepositoryProvider);
    final result = await repo.saveSurchargeSettings(
      settings,
      idempotencyKey: _uuid.v4(),
    );
    if (!ref.mounted) {
      return result;
    }

    return result.when(
      success: (saved) async {
        await loadPricing();
        state = state.copyWith(
          isSaving: false,
          feedbackMessage: 'Đã cập nhật bảng phụ phí trong khung trần BR-03.',
        );
        return Success<VehicleSurchargeSettings>(saved);
      },
      failure: (failure) {
        state = state.copyWith(isSaving: false, errorMessage: failure.message);
        return FailureResult<VehicleSurchargeSettings>(failure);
      },
    );
  }

  /// Áp dụng 1 chạm Gợi ý giá động V2.0 (kẹp chặt trong `[min_floor, max_ceiling]`,
  /// giữ nguyên giá đã khóa cho các đơn đã đặt).
  Future<Result<DynamicPricingSuggestion>>
  applySelectedDynamicSuggestion() async {
    if (!state.dynamicPricingEnabled) {
      const err = ValidationFailure(
        code: 'DYNAMIC_PRICING_FLAG_DISABLED',
        message: 'Tính năng Gợi ý giá động (flag_v20_dynamic_pricing_suggest) đang tắt.',
      );
      state = state.copyWith(errorMessage: err.message);
      return const FailureResult<DynamicPricingSuggestion>(err);
    }

    final suggestion = state.selectedDynamicSuggestion;
    if (suggestion == null) {
      const err = ValidationFailure(
        code: 'DYNAMIC_SUGGESTION_UNAVAILABLE',
        message: 'Chưa có dữ liệu Gợi ý giá động cho phương tiện này.',
      );
      state = state.copyWith(errorMessage: err.message);
      return const FailureResult<DynamicPricingSuggestion>(err);
    }

    final evaluated = _dynamicEvaluator(
      suggestion: suggestion,
      policy: state.policy,
      actorRole: state.activeRole,
    );
    if (evaluated is FailureResult<DynamicPricingSuggestion>) {
      state = state.copyWith(errorMessage: evaluated.error.message);
      return evaluated;
    }

    final clamped = (evaluated as Success<DynamicPricingSuggestion>).value;
    state = state.copyWith(isSaving: true, clearMessages: true);
    final repo = ref.read(ownerPricingRepositoryProvider);
    final res = await repo.applyDynamicPricingSuggestion(
      suggestion: clamped,
      idempotencyKey: _uuid.v4(),
    );
    if (!ref.mounted) {
      return res;
    }

    return res.when(
      success: (applied) async {
        await loadPricing();
        if (!ref.mounted) {
          return Success<DynamicPricingSuggestion>(applied);
        }
        final lockNote = applied.hasLockedBookings
            ? ' (${applied.lockedActiveBookingsCount} đơn đã đặt trước đó giữ nguyên giá đã khóa).'
            : '';
        state = state.copyWith(
          isSaving: false,
          feedbackMessage:
              'Đã áp dụng giá gợi ý tối ưu ${applied.clampedSuggestedDailyRate.format()}/ngày '
              '(khóa trong khung ${applied.bounds.minFloorRate.format()} – ${applied.bounds.maxCeilingRate.format()})$lockNote',
        );
        return Success<DynamicPricingSuggestion>(applied);
      },
      failure: (f) {
        state = state.copyWith(isSaving: false, errorMessage: f.message);
        return FailureResult<DynamicPricingSuggestion>(f);
      },
    );
  }

  /// Bật/tắt tự động điều chỉnh giá hoặc cập nhật khung `[min_floor, max_ceiling]`.
  Future<Result<DynamicPricingSuggestion>> updateDynamicPricingBounds({
    required Money minFloorRate,
    required Money maxCeilingRate,
    required bool autoAdjustEnabled,
  }) async {
    final current = state.selectedDynamicSuggestion;
    if (current == null) {
      const err = ValidationFailure(
        code: 'DYNAMIC_SUGGESTION_UNAVAILABLE',
        message: 'Chưa có gợi ý giá động cho xe đang chọn.',
      );
      state = state.copyWith(errorMessage: err.message);
      return const FailureResult<DynamicPricingSuggestion>(err);
    }

    final candidateBounds = DynamicPricingBounds(
      minFloorRate: minFloorRate,
      maxCeilingRate: maxCeilingRate,
      autoAdjustEnabled: autoAdjustEnabled,
    );
    final evaluated = _dynamicEvaluator(
      suggestion: current.copyWith(bounds: candidateBounds),
      policy: state.policy,
      actorRole: state.activeRole,
    );
    if (evaluated is FailureResult<DynamicPricingSuggestion>) {
      state = state.copyWith(errorMessage: evaluated.error.message);
      return evaluated;
    }

    state = state.copyWith(isSaving: true, clearMessages: true);
    final repo = ref.read(ownerPricingRepositoryProvider);
    final res = await repo.updateDynamicPricingBounds(
      vehicleId: current.vehicleId,
      bounds: candidateBounds,
      idempotencyKey: _uuid.v4(),
    );
    if (!ref.mounted) {
      return res;
    }

    return res.when(
      success: (updated) async {
        await loadPricing();
        if (!ref.mounted) {
          return Success<DynamicPricingSuggestion>(updated);
        }
        state = state.copyWith(
          isSaving: false,
          feedbackMessage: updated.bounds.autoAdjustEnabled
              ? 'Đã bật tự động điều chỉnh giá trong khung ${updated.bounds.minFloorRate.format()} – ${updated.bounds.maxCeilingRate.format()}.'
              : 'Đã lưu khung sàn–trần giá động (tự động điều chỉnh: Tắt).',
        );
        return Success<DynamicPricingSuggestion>(updated);
      },
      failure: (f) {
        state = state.copyWith(isSaving: false, errorMessage: f.message);
        return FailureResult<DynamicPricingSuggestion>(f);
      },
    );
  }
}

final ownerPricingControllerProvider =
    NotifierProvider.autoDispose<OwnerPricingController, OwnerPricingState>(
      OwnerPricingController.new,
    );
