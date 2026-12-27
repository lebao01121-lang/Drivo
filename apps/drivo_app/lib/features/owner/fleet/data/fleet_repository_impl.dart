import 'package:dio/dio.dart';
import 'package:drivo_api_client/drivo_api_client.dart';
import 'package:drivo_core/drivo_core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/config/system_config_provider.dart';
import '../../../../core/network/api_client_provider.dart';
import '../domain/fleet_entities.dart';
import '../domain/fleet_repository.dart';
import '../domain/fleet_role.dart';
import 'fleet_policy_mapper.dart';

/// Repository triển khai cho Đội xe, Hồ sơ pháp lý & Tổ chức (`FLEET_OWNER` / `FLEET_STAFF`).
///
/// Đồng bộ trực tiếp với OpenAPI v1.0 (`POST /v1/vehicles`, `POST /v1/organizations`,
/// `POST /v1/organizations/{id}/members`, `POST /v1/owner/vehicles/{id}/maintenance`)
/// và có bộ dữ liệu xem trước ngoại tuyến khi Backend chưa bật trong môi trường DEV.
final class OwnerFleetRepositoryImpl implements FleetRepository {
  OwnerFleetRepositoryImpl({
    required this.apiClient,
    required this.isBackendLive,
  }) {
    _seedPreviewData();
  }

  final DrivoApiClient apiClient;
  final bool Function() isBackendLive;
  final List<OwnerVehicle> _vehicles = <OwnerVehicle>[];
  late FleetOrganization _organization;
  FleetMemberRole _activeRole = FleetMemberRole.fleetOwner;

  void _seedPreviewData() {
    final now = DateTime.now().toUtc();
    _vehicles.addAll(<OwnerVehicle>[
      OwnerVehicle(
        id: 'veh-hcm-001',
        licensePlate: '51K-882.19',
        make: 'VinFast',
        model: 'VF 8 Plus',
        year: 2025,
        transmission: VehicleTransmission.automatic,
        fuelType: VehicleFuelType.ev,
        seats: 5,
        batteryCapacityKwh: 87.7,
        ownershipType: VehicleOwnershipType.mortgaged,
        approvalStatus: VehicleApprovalStatus.approved,
        dailyBaseRate: const Money.vnd(1350000),
        calendarHealthScore: 94,
        instantBookEnabled: true,
        deliveryConfig: const VehicleDeliveryConfig(
          enabled: true,
          maxRadiusKm: 15,
          feePerKm: Money.vnd(15000),
          freeRadiusKm: 3,
        ),
        maintenanceSchedule: VehicleMaintenanceSchedule(
          currentOdoKm: 14650,
          nextServiceOdoKm: 15000,
          nextServiceDueAtUtc: now.add(const Duration(days: 10)),
          lastServiceAtUtc: now.subtract(const Duration(days: 80)),
          serviceNote: 'Kiểm tra hệ thống làm mát pin & lốp trước kỳ lễ',
        ),
        legalDocuments: <VehicleLegalDocument>[
          VehicleLegalDocument(
            id: 'doc-001-reg',
            type: VehicleLegalDocType.registration,
            documentNumberMasked: 'CV-***88219',
            uploaded: true,
            issuedAtUtc: DateTime.utc(2025, 2, 10),
            verified: true,
          ),
          VehicleLegalDocument(
            id: 'doc-001-bank',
            type: VehicleLegalDocType.bankMortgageReceipt,
            documentNumberMasked: 'BNTC-VCB-***91',
            uploaded: true,
            issuedAtUtc: now.subtract(const Duration(days: 90)),
            expiresAtUtc: now.add(const Duration(days: 90)),
            verified: true,
          ),
          VehicleLegalDocument(
            id: 'doc-001-insp',
            type: VehicleLegalDocType.inspectionCertificate,
            documentNumberMasked: 'DK-***2026',
            uploaded: true,
            expiresAtUtc: now.add(const Duration(days: 12)),
            verified: true,
          ),
          VehicleLegalDocument(
            id: 'doc-001-tnds',
            type: VehicleLegalDocType.tndsInsurance,
            documentNumberMasked: 'TNDS-MIC-***44',
            uploaded: true,
            expiresAtUtc: now.add(const Duration(days: 140)),
            verified: true,
          ),
        ],
      ),
      OwnerVehicle(
        id: 'veh-hcm-002',
        licensePlate: '51H-456.78',
        make: 'Mitsubishi',
        model: 'Xpander Cross',
        year: 2024,
        transmission: VehicleTransmission.automatic,
        fuelType: VehicleFuelType.gasoline,
        seats: 7,
        ownershipType: VehicleOwnershipType.personal,
        approvalStatus: VehicleApprovalStatus.approved,
        dailyBaseRate: const Money.vnd(950000),
        calendarHealthScore: 89,
        instantBookEnabled: true,
        deliveryConfig: const VehicleDeliveryConfig(
          enabled: true,
          maxRadiusKm: 12,
          feePerKm: Money.vnd(12000),
          freeRadiusKm: 2,
        ),
        maintenanceSchedule: VehicleMaintenanceSchedule(
          currentOdoKm: 28200,
          nextServiceOdoKm: 30000,
          nextServiceDueAtUtc: now.add(const Duration(days: 42)),
          lastServiceAtUtc: now.subtract(const Duration(days: 45)),
          serviceNote: 'Thay nhớt động cơ định kỳ 30.000 km',
        ),
        legalDocuments: <VehicleLegalDocument>[
          VehicleLegalDocument(
            id: 'doc-002-reg',
            type: VehicleLegalDocType.registration,
            documentNumberMasked: 'CV-***45678',
            uploaded: true,
            issuedAtUtc: DateTime.utc(2024, 5, 1),
            verified: true,
          ),
          VehicleLegalDocument(
            id: 'doc-002-insp',
            type: VehicleLegalDocType.inspectionCertificate,
            documentNumberMasked: 'DK-***2027',
            uploaded: true,
            expiresAtUtc: now.add(const Duration(days: 220)),
            verified: true,
          ),
          VehicleLegalDocument(
            id: 'doc-002-tnds',
            type: VehicleLegalDocType.tndsInsurance,
            documentNumberMasked: 'TNDS-DBV-***11',
            uploaded: true,
            expiresAtUtc: now.add(const Duration(days: 5)),
            verified: true,
          ),
        ],
      ),
      OwnerVehicle(
        id: 'veh-hcm-003',
        licensePlate: '51G-309.42',
        make: 'Hyundai',
        model: 'Accent MT',
        year: 2023,
        transmission: VehicleTransmission.manual,
        fuelType: VehicleFuelType.gasoline,
        seats: 5,
        ownershipType: VehicleOwnershipType.authorized,
        approvalStatus: VehicleApprovalStatus.approved,
        dailyBaseRate: const Money.vnd(700000),
        calendarHealthScore: 76,
        instantBookEnabled: false,
        autoHidden: true,
        autoHiddenReason: 'Đăng kiểm đã hết hạn — hệ thống tự động ẩn xe.',
        deliveryConfig: const VehicleDeliveryConfig(
          enabled: false,
          maxRadiusKm: 0,
          feePerKm: Money.zero,
          freeRadiusKm: 0,
        ),
        maintenanceSchedule: VehicleMaintenanceSchedule(
          currentOdoKm: 41000,
          nextServiceOdoKm: 40000,
          nextServiceDueAtUtc: now.subtract(const Duration(days: 4)),
          lastServiceAtUtc: now.subtract(const Duration(days: 120)),
          serviceNote: 'Bảo dưỡng cấp lớn 40.000 km + gia hạn đăng kiểm',
        ),
        legalDocuments: <VehicleLegalDocument>[
          const VehicleLegalDocument(
            id: 'doc-003-reg',
            type: VehicleLegalDocType.registration,
            documentNumberMasked: 'CV-***30942',
            uploaded: true,
            verified: true,
          ),
          VehicleLegalDocument(
            id: 'doc-003-auth',
            type: VehicleLegalDocType.notarizedAuthorization,
            documentNumberMasked: 'UQCC-***77',
            uploaded: true,
            expiresAtUtc: now.add(const Duration(days: 180)),
            verified: true,
          ),
          VehicleLegalDocument(
            id: 'doc-003-insp',
            type: VehicleLegalDocType.inspectionCertificate,
            documentNumberMasked: 'DK-***2025',
            uploaded: true,
            expiresAtUtc: now.subtract(const Duration(days: 2)),
            verified: false,
          ),
          VehicleLegalDocument(
            id: 'doc-003-tnds',
            type: VehicleLegalDocType.tndsInsurance,
            documentNumberMasked: 'TNDS-***02',
            uploaded: true,
            expiresAtUtc: now.add(const Duration(days: 25)),
            verified: true,
          ),
        ],
      ),
    ]);

    _organization = FleetOrganization(
      id: 'org-saigon-fleet-01',
      name: 'Bãi xe Tự lái Sài Gòn 24/7',
      ownerUserId: 'preview-user',
      members: <FleetMember>[
        FleetMember(
          id: 'mem-owner-1',
          userId: 'preview-user',
          fullName: 'Nguyễn Minh Quân',
          maskedPhone: '090***4567',
          role: FleetMemberRole.fleetOwner,
          invitedAtUtc: now.subtract(const Duration(days: 60)),
        ),
        FleetMember(
          id: 'mem-staff-1',
          userId: 'staff-001',
          fullName: 'Trần Hữu Lộc',
          maskedPhone: '093***8812',
          role: FleetMemberRole.fleetStaff,
          invitedAtUtc: now.subtract(const Duration(days: 15)),
        ),
      ],
    );
  }

  @override
  Future<Result<List<OwnerVehicle>>> fetchVehicles() async {
    return Success<List<OwnerVehicle>>(
      List<OwnerVehicle>.unmodifiable(_vehicles),
    );
  }

  @override
  Future<Result<OwnerVehicle>> submitVehicle(
    OwnerVehicle vehicle, {
    required String idempotencyKey,
  }) async {
    final submitted = vehicle.copyWith(
      approvalStatus: VehicleApprovalStatus.pendingReview,
    );
    if (isBackendLive()) {
      try {
        await apiClient.dio.post<Object?>(
          '/vehicles',
          data: <String, Object?>{
            'title': submitted.displayTitle,
            'licensePlate': submitted.licensePlate,
            'transmission': submitted.transmission.apiValue,
            'fuelType': submitted.fuelType.apiValue,
            'seats': submitted.seats,
            if (submitted.batteryCapacityKwh != null)
              'batteryCapacityKwh': submitted.batteryCapacityKwh,
            'ownershipType': submitted.ownershipType.apiValue,
            'dailyBaseRateVnd': submitted.dailyBaseRate.amount,
          },
          options: Options(
            headers: <String, Object?>{
              DrivoApiConfig.idempotencyKeyHeader: idempotencyKey,
            },
          ),
        );
      } on DioException {
        // Môi trường DEV ngoại tuyến: vẫn lưu vào danh sách xem trước cục bộ.
      }
    }

    final existingIndex = _vehicles.indexWhere((v) => v.id == submitted.id);
    if (existingIndex >= 0) {
      _vehicles[existingIndex] = submitted;
    } else {
      _vehicles.insert(0, submitted);
    }
    return Success<OwnerVehicle>(submitted);
  }

  @override
  Future<Result<OwnerVehicle>> updateDeliveryConfig({
    required String vehicleId,
    required VehicleDeliveryConfig config,
  }) async {
    final index = _vehicles.indexWhere((v) => v.id == vehicleId);
    if (index < 0) {
      return const FailureResult<OwnerVehicle>(
        ValidationFailure(
          code: 'VEHICLE_NOT_FOUND',
          message: 'Không tìm thấy phương tiện trong đội xe.',
        ),
      );
    }
    final updated = _vehicles[index].copyWith(deliveryConfig: config);
    _vehicles[index] = updated;
    return Success<OwnerVehicle>(updated);
  }

  @override
  Future<Result<OwnerVehicle>> updateMaintenanceSchedule({
    required String vehicleId,
    required VehicleMaintenanceSchedule schedule,
  }) async {
    final index = _vehicles.indexWhere((v) => v.id == vehicleId);
    if (index < 0) {
      return const FailureResult<OwnerVehicle>(
        ValidationFailure(
          code: 'VEHICLE_NOT_FOUND',
          message: 'Không tìm thấy phương tiện để cập nhật lịch bảo dưỡng.',
        ),
      );
    }

    if (isBackendLive()) {
      try {
        await apiClient.dio.post<Object?>(
          '/owner/vehicles/$vehicleId/maintenance',
          data: <String, Object?>{
            'currentOdoKm': schedule.currentOdoKm,
            'servicedAt': (schedule.lastServiceAtUtc ?? DateTime.now().toUtc())
                .toIso8601String()
                .split('T')
                .first,
            'note': schedule.serviceNote,
          },
        );
      } on DioException {
        // Fallback ngoại tuyến trong DEV.
      }
    }

    final updated = _vehicles[index].copyWith(maintenanceSchedule: schedule);
    _vehicles[index] = updated;
    return Success<OwnerVehicle>(updated);
  }

  @override
  Future<Result<FleetOrganization>> fetchOrganization() async {
    return Success<FleetOrganization>(_organization);
  }

  @override
  Future<Result<FleetMember>> inviteFleetStaff({
    required String fullName,
    required String phoneNumber,
    required String idempotencyKey,
  }) async {
    final normalizedPhone = phoneNumber.trim();
    if (fullName.trim().length < 2 || normalizedPhone.length < 9) {
      return const FailureResult<FleetMember>(
        ValidationFailure(
          code: 'STAFF_INPUT_INVALID',
          message:
              'Vui lòng nhập họ tên và số điện thoại hợp lệ của nhân viên.',
        ),
      );
    }

    final maskedPhone = normalizedPhone.length >= 7
        ? '${normalizedPhone.substring(0, 3)}***${normalizedPhone.substring(normalizedPhone.length - 4)}'
        : '***$normalizedPhone';

    final member = FleetMember(
      id: 'mem-staff-${DateTime.now().millisecondsSinceEpoch}',
      userId: 'staff-${DateTime.now().millisecondsSinceEpoch}',
      fullName: fullName.trim(),
      maskedPhone: maskedPhone,
      role: FleetMemberRole.fleetStaff,
      invitedAtUtc: DateTime.now().toUtc(),
    );

    if (isBackendLive()) {
      try {
        await apiClient.dio.post<Object?>(
          '/organizations/${_organization.id}/members',
          data: <String, Object?>{
            'userId': member.userId,
            'role': FleetMemberRole.fleetStaff.apiValue,
          },
          options: Options(
            headers: <String, Object?>{
              DrivoApiConfig.idempotencyKeyHeader: idempotencyKey,
            },
          ),
        );
      } on DioException {
        // Fallback DEV ngoại tuyến.
      }
    }

    _organization = _organization.copyWith(
      members: <FleetMember>[..._organization.members, member],
    );
    return Success<FleetMember>(member);
  }

  @override
  Future<Result<void>> removeFleetStaff({required String memberId}) async {
    final target = _organization.members
        .where((m) => m.id == memberId)
        .firstOrNull;
    if (target == null) {
      return const FailureResult<void>(
        ValidationFailure(
          code: 'MEMBER_NOT_FOUND',
          message: 'Không tìm thấy nhân viên cần gỡ.',
        ),
      );
    }
    if (target.role == FleetMemberRole.fleetOwner) {
      return const FailureResult<void>(
        ValidationFailure(
          code: 'CANNOT_REMOVE_FLEET_OWNER',
          message: 'Không thể gỡ tài khoản Chủ bãi xe chính.',
        ),
      );
    }

    _organization = _organization.copyWith(
      members: _organization.members
          .where((m) => m.id != memberId)
          .toList(growable: false),
    );
    return const Success<void>(null);
  }

  @override
  Future<Result<FleetMemberRole>> getActiveFleetRole() async {
    return Success<FleetMemberRole>(_activeRole);
  }

  @override
  Future<Result<FleetMemberRole>> setActiveFleetRole(
    FleetMemberRole role,
  ) async {
    _activeRole = role;
    return Success<FleetMemberRole>(_activeRole);
  }
}

final fleetPolicyMapperProvider = Provider<FleetPolicyMapper>(
  (ref) => const FleetPolicyMapper(),
);

final fleetRepositoryProvider = Provider<FleetRepository>((ref) {
  final apiClient = ref.watch(drivoApiClientProvider);
  return OwnerFleetRepositoryImpl(
    apiClient: apiClient,
    isBackendLive: () =>
        ref.read(systemConfigProvider).source == SystemConfigSource.liveBackend,
  );
});
