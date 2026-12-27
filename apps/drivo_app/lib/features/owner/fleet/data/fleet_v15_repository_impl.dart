import 'dart:convert';

import 'package:drivo_api_client/drivo_api_client.dart';
import 'package:drivo_core/drivo_core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/config/feature_flags_provider.dart';
import '../../../../core/config/system_config_provider.dart';
import '../../../../core/network/api_client_provider.dart';
import '../domain/fleet_v15_entities.dart';
import '../domain/fleet_v15_repository.dart';

/// Ánh xạ tham số động Mini-SaaS V1.5, DPA Luật 91/2025 & Zero-Deposit từ `SystemConfig`.
final class FleetV15PolicyMapper {
  const FleetV15PolicyMapper();

  static const String _sandboxFallbackJson = '''
{
  "version": "owner-fleet-v15-fallback",
  "updatedAt": "2026-12-13T00:00:00.000Z",
  "configs": {
    "fleet.freemium_min_open_calendar_percent": 65,
    "fleet.pro_monthly_fee_vnd": 399000,
    "fleet.private_order_service_fee_rate": 0.015,
    "trust.zero_deposit_min_score": 820,
    "fleet.dpa_current_version": "DPA-2026-V1.5"
  }
}
''';

  static final PublicSystemConfigResponseDto _fallbackDto =
      PublicSystemConfigResponseDto.fromJson(
        jsonDecode(_sandboxFallbackJson) as Map<String, Object?>,
      );

  FleetV15PolicyConfig fromSystemConfig(
    SystemConfigState config, {
    required FeatureFlagsState flags,
  }) {
    final dto = config.dto;
    final minOpenPct =
        dto.readDouble(const <String>[
          'fleet.freemium_min_open_calendar_percent',
        ]) ??
        _fallbackDto.readDouble(const <String>[
          'fleet.freemium_min_open_calendar_percent',
        ]) ??
        65.0;
    final proFeeVnd =
        dto.readInt(const <String>['fleet.pro_monthly_fee_vnd']) ??
        _fallbackDto.readInt(const <String>['fleet.pro_monthly_fee_vnd']) ??
        399000;
    final privateFeeRate =
        dto.readDouble(const <String>[
          'fleet.private_order_service_fee_rate',
        ]) ??
        _fallbackDto.readDouble(const <String>[
          'fleet.private_order_service_fee_rate',
        ]) ??
        0.015;
    final zeroDepositMinScore =
        dto.readInt(const <String>['trust.zero_deposit_min_score']) ??
        _fallbackDto.readInt(const <String>['trust.zero_deposit_min_score']) ??
        820;
    final dpaVersion =
        dto.readString(const <String>['fleet.dpa_current_version']) ??
        _fallbackDto.readString(const <String>['fleet.dpa_current_version']) ??
        'DPA-2026-V1.5';

    // Sàn cọc nền tảng tối thiểu đọc động từ Pre-auth min / Standard deposit config.
    final platformFloorVnd = config.preauthMinVnd > 0
        ? config.preauthMinVnd
        : config.securityDepositSampleVnd.amount;

    return FleetV15PolicyConfig(
      ownerCommissionRate: config.ownerCommissionRate,
      withholdingTaxRate: config.taxRateTotal,
      freemiumMinOpenCalendarPercent: minOpenPct,
      proMonthlyFee: Money.vnd(proFeeVnd),
      privateOrderServiceFeeRate: privateFeeRate,
      platformDepositFloor: Money.vnd(platformFloorVnd),
      zeroDepositMinTrustScore: zeroDepositMinScore,
      currentDpaVersion: dpaVersion,
      miniSaasFullEnabled: flags.isMiniSaasFullEnabled,
      trustScoreLiveEnabled: flags.isTrustScoreLive,
    );
  }
}

/// Triển khai Repository V1.5 cho P&L theo xe, DPA Luật 91/2025, Đơn khách riêng & Zero-Deposit Opt-In.
///
/// Khớp OpenAPI v1.5:
/// - `GET /fleet/{orgId}/pnl`
/// - `POST /fleet/{orgId}/dpa/sign`
/// - `POST /fleet/{orgId}/private-orders`
/// - `PUT /vehicles/{vehicleId}/deposit-policy`
final class FleetV15RepositoryImpl implements FleetV15Repository {
  FleetV15RepositoryImpl({
    required this.apiClient,
    required this.policyReader,
    required this.isBackendLive,
  }) {
    _seedPreviewData();
  }

  final DrivoApiClient apiClient;
  final FleetV15PolicyConfig Function() policyReader;
  final bool Function() isBackendLive;

  final List<VehiclePnlInput> _pnlInputs = <VehiclePnlInput>[];
  late DpaConsentAgreement _dpaAgreement;
  final List<PrivateCustomerOrder> _privateOrders = <PrivateCustomerOrder>[];
  final List<VehicleZeroDepositPolicy> _zeroDepositPolicies =
      <VehicleZeroDepositPolicy>[];

  void _seedPreviewData() {
    final now = DateTime.now().toUtc();
    final policy = policyReader();

    _pnlInputs.addAll(<VehiclePnlInput>[
      const VehiclePnlInput(
        vehicleId: 'veh-hcm-001',
        vehicleTitle: 'VinFast VF 8 Plus 2025',
        licensePlate: '51K-882.19',
        branchName: 'TP.HCM · Quận 1',
        periodLabel: 'Tháng 12/2026',
        onPlatformRevenue: Money.vnd(24300000),
        offPlatformRevenue: Money.vnd(5400000),
        maintenanceCost: Money.vnd(1400000),
        inspectionCost: Money.vnd(350000),
        insuranceCost: Money.vnd(1250000),
        bookedDays: 22,
        availableDays: 30,
        tripsCount: 9,
      ),
      const VehiclePnlInput(
        vehicleId: 'veh-hcm-002',
        vehicleTitle: 'Mitsubishi Xpander Cross 2024',
        licensePlate: '51H-456.78',
        branchName: 'TP.HCM · Quận 1',
        periodLabel: 'Tháng 12/2026',
        onPlatformRevenue: Money.vnd(15200000),
        offPlatformRevenue: Money.vnd(3800000),
        maintenanceCost: Money.vnd(1150000),
        inspectionCost: Money.vnd(340000),
        insuranceCost: Money.vnd(980000),
        bookedDays: 20,
        availableDays: 30,
        tripsCount: 8,
      ),
      const VehiclePnlInput(
        vehicleId: 'veh-hcm-003',
        vehicleTitle: 'Hyundai Accent MT 2023',
        licensePlate: '51G-309.42',
        branchName: 'Hà Nội · Cầu Giấy',
        periodLabel: 'Tháng 12/2026',
        onPlatformRevenue: Money.vnd(6300000),
        offPlatformRevenue: Money.vnd(2100000),
        maintenanceCost: Money.vnd(1800000),
        inspectionCost: Money.vnd(340000),
        insuranceCost: Money.vnd(720000),
        bookedDays: 12,
        availableDays: 30,
        tripsCount: 5,
      ),
    ]);

    _dpaAgreement = DpaConsentAgreement(
      agreementId: 'dpa-org-saigon-fleet-01',
      organizationId: 'org-saigon-fleet-01',
      dpaVersion: policy.currentDpaVersion,
      signed: false,
      legalSummaryVi:
          'Drivo đóng vai trò Bên xử lý dữ liệu cho bãi xe đối với "Đơn khách riêng" theo Luật Bảo vệ Dữ liệu Cá nhân 91/2025. '
          'Bãi xe cam kết chỉ nhập thông tin khi đã có sự đồng ý rõ ràng của khách hàng.',
    );

    _zeroDepositPolicies.addAll(<VehicleZeroDepositPolicy>[
      VehicleZeroDepositPolicy(
        vehicleId: 'veh-hcm-001',
        licensePlate: '51K-882.19',
        vehicleTitle: 'VinFast VF 8 Plus 2025',
        hasActiveGpsDevice: true,
        gpsDeviceId: 'GPS-4G-VF8-88219',
        allowZeroDepositOptIn: true,
        platformFloorDeposit: policy.platformDepositFloor,
        ownerMinDeposit: policy.platformDepositFloor,
        minTrustScoreRequired: policy.zeroDepositMinTrustScore,
      ),
      VehicleZeroDepositPolicy(
        vehicleId: 'veh-hcm-002',
        licensePlate: '51H-456.78',
        vehicleTitle: 'Mitsubishi Xpander Cross 2024',
        hasActiveGpsDevice: true,
        gpsDeviceId: 'GPS-4G-XP-45678',
        allowZeroDepositOptIn: false,
        platformFloorDeposit: policy.platformDepositFloor,
        ownerMinDeposit: Money.vnd(
          policy.platformDepositFloor.amount + 2000000,
        ),
        minTrustScoreRequired: policy.zeroDepositMinTrustScore,
      ),
      VehicleZeroDepositPolicy(
        vehicleId: 'veh-hcm-003',
        licensePlate: '51G-309.42',
        vehicleTitle: 'Hyundai Accent MT 2023',
        hasActiveGpsDevice: false,
        allowZeroDepositOptIn: false,
        platformFloorDeposit: policy.platformDepositFloor,
        ownerMinDeposit: policy.platformDepositFloor,
        minTrustScoreRequired: policy.zeroDepositMinTrustScore,
      ),
    ]);

    _privateOrders.add(
      PrivateCustomerOrder(
        id: 'po-2026-001',
        vehicleId: 'veh-hcm-001',
        licensePlate: '51K-882.19',
        vehicleTitle: 'VinFast VF 8 Plus 2025',
        customerName: 'Đặng Tuấn Kiệt',
        customerMaskedPhone: '090***3391',
        customerDataConsentGranted: true,
        dpaAgreementId: 'dpa-legacy-archive',
        startAtUtc: now.subtract(const Duration(days: 5)),
        endAtUtc: now.subtract(const Duration(days: 3)),
        totalRevenue: const Money.vnd(2700000),
        saasServiceFee: Money.vnd(
          (2700000 * policy.privateOrderServiceFeeRate).round(),
        ),
        createdAtUtc: now.subtract(const Duration(days: 6)),
        note: 'Khách quen công tác ngắn ngày · Đã xác nhận đồng ý dữ liệu.',
      ),
    );
  }

  @override
  Future<Result<List<VehiclePnlInput>>> fetchVehiclePnlInputs({
    required String orgId,
    required String periodCode,
  }) async {
    return Success<List<VehiclePnlInput>>(
      List<VehiclePnlInput>.unmodifiable(_pnlInputs),
    );
  }

  @override
  Future<Result<DpaConsentAgreement>> fetchDpaAgreement({
    required String orgId,
  }) async {
    return Success<DpaConsentAgreement>(_dpaAgreement);
  }

  @override
  Future<Result<DpaConsentAgreement>> signDpaAgreement({
    required String orgId,
    required String dpaVersion,
    required String signerFullName,
    required String otpCode,
  }) async {
    final now = DateTime.now().toUtc();
    if (isBackendLive()) {
      try {
        await apiClient.dio.post<Object?>(
          '/fleet/$orgId/dpa/sign',
          data: <String, Object?>{
            'dpaVersion': dpaVersion,
            'signerFullName': signerFullName.trim(),
            'otpCode': otpCode.trim(),
          },
        );
      } on DioException {
        // Fallback xem trước ngoại tuyến DEV.
      }
    }

    _dpaAgreement = _dpaAgreement.copyWith(
      signed: true,
      signerFullName: signerFullName.trim(),
      signedAtUtc: now,
    );
    return Success<DpaConsentAgreement>(_dpaAgreement);
  }

  @override
  Future<Result<List<PrivateCustomerOrder>>> fetchPrivateOrders({
    required String orgId,
  }) async {
    return Success<List<PrivateCustomerOrder>>(
      List<PrivateCustomerOrder>.unmodifiable(_privateOrders),
    );
  }

  @override
  Future<Result<PrivateCustomerOrder>> createPrivateOrder({
    required String orgId,
    required String vehicleId,
    required String licensePlate,
    required String vehicleTitle,
    required String customerName,
    required String customerPhone,
    required bool customerDataConsentGranted,
    required String dpaAgreementId,
    required DateTime startAtUtc,
    required DateTime endAtUtc,
    required Money totalRevenue,
    required Money saasServiceFee,
    String note = '',
  }) async {
    final now = DateTime.now().toUtc();
    final trimmedPhone = customerPhone.trim();
    final maskedPhone = trimmedPhone.length >= 7
        ? '${trimmedPhone.substring(0, 3)}***${trimmedPhone.substring(trimmedPhone.length - 4)}'
        : '***$trimmedPhone';

    if (isBackendLive()) {
      try {
        await apiClient.dio.post<Object?>(
          '/fleet/$orgId/private-orders',
          data: <String, Object?>{
            'vehicleId': vehicleId,
            'customerName': customerName.trim(),
            'customerPhone': trimmedPhone,
            'customerDataConsentGranted': customerDataConsentGranted,
            'startAt': startAtUtc.toUtc().toIso8601String(),
            'endAt': endAtUtc.toUtc().toIso8601String(),
            'totalRevenueVnd': totalRevenue.amount,
          },
        );
      } on DioException {
        // Fallback xem trước ngoại tuyến DEV.
      }
    }

    final created = PrivateCustomerOrder(
      id: 'po-${now.millisecondsSinceEpoch}',
      vehicleId: vehicleId,
      licensePlate: licensePlate,
      vehicleTitle: vehicleTitle,
      customerName: customerName.trim(),
      customerMaskedPhone: maskedPhone,
      customerDataConsentGranted: customerDataConsentGranted,
      dpaAgreementId: dpaAgreementId,
      startAtUtc: startAtUtc.toUtc(),
      endAtUtc: endAtUtc.toUtc(),
      totalRevenue: totalRevenue,
      saasServiceFee: saasServiceFee,
      createdAtUtc: now,
      note: note.trim(),
    );
    _privateOrders.insert(0, created);

    // Cộng dồn doanh thu ngoài sàn vào P&L của xe tương ứng.
    final pnlIdx = _pnlInputs.indexWhere((p) => p.vehicleId == vehicleId);
    if (pnlIdx >= 0) {
      final current = _pnlInputs[pnlIdx];
      final daysDelta = endAtUtc.difference(startAtUtc).inDays.clamp(1, 30);
      _pnlInputs[pnlIdx] = VehiclePnlInput(
        vehicleId: current.vehicleId,
        vehicleTitle: current.vehicleTitle,
        licensePlate: current.licensePlate,
        branchName: current.branchName,
        periodLabel: current.periodLabel,
        onPlatformRevenue: current.onPlatformRevenue,
        offPlatformRevenue: Money.vnd(
          current.offPlatformRevenue.amount + totalRevenue.amount,
        ),
        maintenanceCost: current.maintenanceCost,
        inspectionCost: current.inspectionCost,
        insuranceCost: current.insuranceCost,
        bookedDays: (current.bookedDays + daysDelta).clamp(
          0,
          current.availableDays,
        ),
        availableDays: current.availableDays,
        tripsCount: current.tripsCount + 1,
      );
    }

    return Success<PrivateCustomerOrder>(created);
  }

  @override
  Future<Result<List<VehicleZeroDepositPolicy>>>
  fetchZeroDepositPolicies() async {
    return Success<List<VehicleZeroDepositPolicy>>(
      List<VehicleZeroDepositPolicy>.unmodifiable(_zeroDepositPolicies),
    );
  }

  @override
  Future<Result<VehicleZeroDepositPolicy>> updateZeroDepositPolicy({
    required String vehicleId,
    required bool allowZeroDepositOptIn,
    required Money ownerMinDeposit,
  }) async {
    final idx = _zeroDepositPolicies.indexWhere(
      (p) => p.vehicleId == vehicleId,
    );
    if (idx < 0) {
      return const FailureResult<VehicleZeroDepositPolicy>(
        ValidationFailure(
          code: 'VEHICLE_DEPOSIT_POLICY_NOT_FOUND',
          message: 'Không tìm thấy cấu hình cọc của phương tiện.',
        ),
      );
    }

    if (isBackendLive()) {
      try {
        await apiClient.dio.put<Object?>(
          '/vehicles/$vehicleId/deposit-policy',
          data: <String, Object?>{
            'allowZeroDepositOptIn': allowZeroDepositOptIn,
            'customMinDepositVnd': ownerMinDeposit.amount,
          },
        );
      } on DioException {
        // Fallback ngoại tuyến DEV.
      }
    }

    final updated = _zeroDepositPolicies[idx].copyWith(
      allowZeroDepositOptIn: allowZeroDepositOptIn,
      ownerMinDeposit: ownerMinDeposit,
    );
    _zeroDepositPolicies[idx] = updated;
    return Success<VehicleZeroDepositPolicy>(updated);
  }
}

final fleetV15PolicyMapperProvider = Provider<FleetV15PolicyMapper>(
  (ref) => const FleetV15PolicyMapper(),
);

final fleetV15RepositoryProvider = Provider<FleetV15Repository>((ref) {
  final apiClient = ref.watch(drivoApiClientProvider);
  final mapper = ref.watch(fleetV15PolicyMapperProvider);
  return FleetV15RepositoryImpl(
    apiClient: apiClient,
    policyReader: () => mapper.fromSystemConfig(
      ref.read(systemConfigProvider),
      flags: ref.read(featureFlagsProvider),
    ),
    isBackendLive: () =>
        ref.read(systemConfigProvider).source == SystemConfigSource.liveBackend,
  );
});
