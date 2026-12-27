import 'package:drivo_core/drivo_core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/config/system_config_provider.dart';
import '../../../core/network/api_client_provider.dart';
import '../../../shared/domain/session_state.dart';
import '../data/repositories/ev_settlement_repository_impl.dart';
import '../domain/entities/ev_settlement_entities.dart';
import '../domain/repositories/ev_settlement_repository.dart';
import '../domain/usecases/ev_soc_settlement_calculator.dart';

/// Khóa cô lập trạng thái đối soát EV theo chuyến & vai trò (`activeRole`).
typedef EvSettlementKey = ({String bookingId, UserRole activeRole});

final evSettlementRepositoryProvider = Provider<EvSettlementRepository>((ref) {
  return EvSettlementRepositoryImpl(
    readSystemConfig: () => ref.read(systemConfigProvider),
    apiClient: ref.watch(drivoApiClientProvider),
  );
});

@immutable
final class EvSettlementState {
  const EvSettlementState({
    required this.bookingId,
    required this.activeRole,
    required this.vehicleName,
    required this.isVinFastWhitePlate,
    required this.batteryCapacityKwh,
    required this.socInPercent,
    required this.socOutPercent,
    required this.policy,
    required this.vGreenNotice,
    required this.evSpec,
    this.result,
    this.vGreenAcknowledged = false,
    this.oemProvider = 'VINFAST_CONNECTED_OAUTH2',
    this.oemOwnerConsentGranted = false,
    this.oemTelemetry,
    this.partnerInvoices = const <EvPartnerChargingInvoice>[],
    this.isConnectingOem = false,
    this.errorMessage,
    this.isSubmitting = false,
  });

  final String bookingId;
  final UserRole activeRole;
  final String vehicleName;
  final bool isVinFastWhitePlate;
  final double batteryCapacityKwh;
  final double socInPercent;
  final double socOutPercent;
  final EvSettlementPolicyConfig policy;
  final EvVGreenComplianceNotice vGreenNotice;
  final EvAdvancedSpec evSpec;
  final EvBatterySettlementResult? result;
  final bool vGreenAcknowledged;
  final String oemProvider;
  final bool oemOwnerConsentGranted;
  final EvOemTelemetrySnapshot? oemTelemetry;
  final List<EvPartnerChargingInvoice> partnerInvoices;
  final bool isConnectingOem;
  final String? errorMessage;
  final bool isSubmitting;

  EvSettlementState copyWith({
    String? vehicleName,
    bool? isVinFastWhitePlate,
    double? batteryCapacityKwh,
    double? socInPercent,
    double? socOutPercent,
    EvSettlementPolicyConfig? policy,
    EvVGreenComplianceNotice? vGreenNotice,
    EvAdvancedSpec? evSpec,
    EvBatterySettlementResult? result,
    bool? vGreenAcknowledged,
    String? oemProvider,
    bool? oemOwnerConsentGranted,
    EvOemTelemetrySnapshot? oemTelemetry,
    List<EvPartnerChargingInvoice>? partnerInvoices,
    bool? isConnectingOem,
    String? errorMessage,
    bool clearError = false,
    bool? isSubmitting,
  }) {
    return EvSettlementState(
      bookingId: bookingId,
      activeRole: activeRole,
      vehicleName: vehicleName ?? this.vehicleName,
      isVinFastWhitePlate: isVinFastWhitePlate ?? this.isVinFastWhitePlate,
      batteryCapacityKwh: batteryCapacityKwh ?? this.batteryCapacityKwh,
      socInPercent: socInPercent ?? this.socInPercent,
      socOutPercent: socOutPercent ?? this.socOutPercent,
      policy: policy ?? this.policy,
      vGreenNotice: vGreenNotice ?? this.vGreenNotice,
      evSpec: evSpec ?? this.evSpec,
      result: result ?? this.result,
      vGreenAcknowledged: vGreenAcknowledged ?? this.vGreenAcknowledged,
      oemProvider: oemProvider ?? this.oemProvider,
      oemOwnerConsentGranted:
          oemOwnerConsentGranted ?? this.oemOwnerConsentGranted,
      oemTelemetry: oemTelemetry ?? this.oemTelemetry,
      partnerInvoices: partnerInvoices ?? this.partnerInvoices,
      isConnectingOem: isConnectingOem ?? this.isConnectingOem,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
      isSubmitting: isSubmitting ?? this.isSubmitting,
    );
  }
}

/// Điều phối đối soát pin EV `ΔSoC` (`BR-13`) dùng `autoDispose` tách theo `(bookingId, activeRole)`.
final class EvSettlementController extends Notifier<EvSettlementState> {
  EvSettlementController(this.arg);

  final EvSettlementKey arg;
  final EvSocSettlementCalculator _calculator =
      const EvSocSettlementCalculator();

  @override
  EvSettlementState build() {
    final config = ref.watch(systemConfigProvider);
    final policy = EvSettlementPolicyConfig(
      socTolerancePercent: config.evSocTolerancePercent.toDouble(),
      kwhUnitPriceVnd: Money.vnd(config.evKwhRateVnd),
    );
    const defaultCapacity = 87.7;
    const defaultSocIn = 85.0;
    const defaultSocOut = 70.0;
    final initialResult = _calculator.calculate(
      EvBatterySettlementInput(
        bookingId: arg.bookingId,
        vehicleName: 'VinFast VF 8 Plus',
        isVinFastWhitePlate: true,
        batteryCapacityKwh: defaultCapacity,
        socInPercent: defaultSocIn,
        socOutPercent: defaultSocOut,
        policy: policy,
      ),
    );
    return EvSettlementState(
      bookingId: arg.bookingId,
      activeRole: arg.activeRole,
      vehicleName: 'VinFast VF 8 Plus',
      isVinFastWhitePlate: true,
      batteryCapacityKwh: defaultCapacity,
      socInPercent: defaultSocIn,
      socOutPercent: defaultSocOut,
      policy: policy,
      vGreenNotice: _calculator.buildVGreenNotice(isVinFastWhitePlate: true),
      evSpec: const EvAdvancedSpec(
        vehicleName: 'VinFast VF 8 Plus',
        wltpRangeKm: 471,
        chargingPortType: EvChargingPortType.acAndDcCombo,
        batteryCapacityKwh: defaultCapacity,
        fastCharge10To80Minutes: 31,
        ownerChargingPolicyVi: 'Khách thuê tự thanh toán phí sạc thực tế tại trạm công cộng và đối soát chênh lệch %SoC lúc trả xe theo đơn giá điện cấu hình (không gắn nhãn ưu đãi sạc V-Green mặc định).',
        isVinFastWhitePlate: true,
      ),
      result: initialResult is Success<EvBatterySettlementResult>
          ? initialResult.value
          : null,
    );
  }

  /// WS 6 (BR-13): Cập nhật thông số EV nâng cao kèm kiểm định không gắn nhãn miễn phí sạc V-Green.
  bool updateEvAdvancedSpec(EvAdvancedSpec spec) {
    final check = _calculator.validateAdvancedSpec(spec);
    return check.when(
      success: (_) {
        state = state.copyWith(
          evSpec: spec,
          vehicleName: spec.vehicleName,
          batteryCapacityKwh: spec.batteryCapacityKwh,
          isVinFastWhitePlate: spec.isVinFastWhitePlate,
          vGreenNotice: _calculator.buildVGreenNotice(
            isVinFastWhitePlate: spec.isVinFastWhitePlate,
          ),
          clearError: true,
        );
        return true;
      },
      failure: (err) {
        state = state.copyWith(errorMessage: err.message);
        return false;
      },
    );
  }

  Future<void> recalculate({
    double? batteryCapacityKwh,
    double? socInPercent,
    double? socOutPercent,
    bool? isVinFastWhitePlate,
    String? vehicleName,
  }) async {
    final nextCapacity = batteryCapacityKwh ?? state.batteryCapacityKwh;
    final nextSocIn = socInPercent ?? state.socInPercent;
    final nextSocOut = socOutPercent ?? state.socOutPercent;
    final nextVinFast = isVinFastWhitePlate ?? state.isVinFastWhitePlate;
    final nextVehicle = vehicleName ?? state.vehicleName;

    state = state.copyWith(isSubmitting: true, clearError: true);
    final repo = ref.read(evSettlementRepositoryProvider);
    final policyRes = await repo.loadPolicyConfig();
    final policy = policyRes.when(
      success: (p) => p,
      failure: (_) => state.policy,
    );

    final calcRes = await repo.previewOrSubmitSettlement(
      EvBatterySettlementInput(
        bookingId: state.bookingId,
        vehicleName: nextVehicle,
        isVinFastWhitePlate: nextVinFast,
        batteryCapacityKwh: nextCapacity,
        socInPercent: nextSocIn,
        socOutPercent: nextSocOut,
        policy: policy,
      ),
    );

    calcRes.when(
      success: (result) {
        state = state.copyWith(
          vehicleName: nextVehicle,
          isVinFastWhitePlate: nextVinFast,
          batteryCapacityKwh: nextCapacity,
          socInPercent: nextSocIn,
          socOutPercent: nextSocOut,
          policy: policy,
          vGreenNotice: _calculator.buildVGreenNotice(
            isVinFastWhitePlate: nextVinFast,
          ),
          result: result,
          isSubmitting: false,
          clearError: true,
        );
      },
      failure: (err) {
        state = state.copyWith(isSubmitting: false, errorMessage: err.message);
      },
    );
  }

  Future<void> acknowledgeVGreenLegalNotice() async {
    final repo = ref.read(evSettlementRepositoryProvider);
    final res = await repo.acknowledgeVGreenCompliance(
      bookingId: state.bookingId,
      actorRole: state.activeRole.name,
    );
    res.when(
      success: (_) {
        state = state.copyWith(vGreenAcknowledged: true, clearError: true);
      },
      failure: (err) {
        state = state.copyWith(errorMessage: err.message);
      },
    );
  }

  /// V2.0 WS 5: Chủ xe bật/tắt đồng ý OAuth2 cho `EvOemProviderAdapter`.
  void setOemOwnerConsentGranted(bool granted) {
    state = state.copyWith(oemOwnerConsentGranted: granted, clearError: true);
  }

  /// V2.0 WS 5: Kết nối OAuth2 OEM đọc trực tiếp `%SoC`, `Estimated Range`, trạng thái sạc.
  Future<bool> connectEvOemOAuth({
    String vehicleId = 'veh_hcmc_vf8_02',
    String? oemProvider,
  }) async {
    final providerName = oemProvider ?? state.oemProvider;
    state = state.copyWith(isConnectingOem: true, clearError: true);
    final res = await ref
        .read(evSettlementRepositoryProvider)
        .connectEvOemOAuth(
          vehicleId: vehicleId,
          oemProvider: providerName,
          ownerConsentGranted: state.oemOwnerConsentGranted,
        );
    if (!ref.mounted) {
      return false;
    }
    return res.when(
      success: (snapshot) {
        state = state.copyWith(
          isConnectingOem: false,
          oemProvider: providerName,
          oemTelemetry: snapshot,
          socOutPercent: snapshot.socPercent,
          clearError: true,
        );
        return true;
      },
      failure: (err) {
        state = state.copyWith(
          isConnectingOem: false,
          errorMessage: err.message,
        );
        return false;
      },
    );
  }

  /// V2.0 WS 5: Tự động đọc Telemetry OEM hoặc fallback về ML Kit OCR + ΔSoC khi OEM gián đoạn.
  Future<EvOemTelemetrySnapshot?> refreshEvOemOrFallback({
    String vehicleId = 'veh_hcmc_vf8_02',
    bool simulateOemOutage = false,
  }) async {
    state = state.copyWith(isConnectingOem: true, clearError: true);
    final res = await ref
        .read(evSettlementRepositoryProvider)
        .fetchEvOemTelemetryOrFallback(
          vehicleId: vehicleId,
          oemProvider: state.oemProvider,
          fallbackOcrSocPercent: state.socOutPercent,
          fallbackOcrRangeKm:
              (state.evSpec.wltpRangeKm * (state.socOutPercent / 100.0))
                  .round(),
          simulateOemOutage: simulateOemOutage,
        );
    if (!ref.mounted) {
      return null;
    }
    return res.when(
      success: (snapshot) {
        state = state.copyWith(
          isConnectingOem: false,
          oemTelemetry: snapshot,
          clearError: true,
        );
        return snapshot;
      },
      failure: (err) {
        state = state.copyWith(
          isConnectingOem: false,
          errorMessage: err.message,
        );
        return null;
      },
    );
  }

  /// V2.0 WS 5: Đồng bộ hóa đơn sạc trạm đối tác (tính theo đơn giá điện cấu hình động).
  Future<bool> syncPartnerChargingInvoice({
    String vehicleId = 'veh_hcmc_vf8_02',
    String partnerStationNetwork = 'EV_PARTNER_FAST_DC',
    double kwhDelivered = 24.5,
  }) async {
    state = state.copyWith(isSubmitting: true, clearError: true);
    final res = await ref
        .read(evSettlementRepositoryProvider)
        .syncPartnerChargingInvoice(
          vehicleId: vehicleId,
          bookingId: state.bookingId,
          partnerStationNetwork: partnerStationNetwork,
          kwhDelivered: kwhDelivered,
        );
    if (!ref.mounted) {
      return false;
    }
    return res.when(
      success: (invoice) {
        state = state.copyWith(
          isSubmitting: false,
          partnerInvoices: List<EvPartnerChargingInvoice>.unmodifiable(
            <EvPartnerChargingInvoice>[...state.partnerInvoices, invoice],
          ),
          clearError: true,
        );
        return true;
      },
      failure: (err) {
        state = state.copyWith(isSubmitting: false, errorMessage: err.message);
        return false;
      },
    );
  }
}

final evSettlementControllerProvider = NotifierProvider.autoDispose
    .family<EvSettlementController, EvSettlementState, EvSettlementKey>(
      EvSettlementController.new,
    );
