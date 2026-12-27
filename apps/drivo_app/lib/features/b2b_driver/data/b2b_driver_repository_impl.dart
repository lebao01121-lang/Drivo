import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:drivo_api_client/drivo_api_client.dart';
import 'package:drivo_core/drivo_core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/config/system_config_provider.dart';
import '../../../core/network/api_client_provider.dart';
import '../domain/b2b_driver_entities.dart';
import '../domain/b2b_driver_repository.dart';

/// Đọc tham số cấu hình động cho luồng Tài xế Doanh nghiệp (WS 4) từ `SystemConfig`.
final class B2bDriverPolicyMapper {
  const B2bDriverPolicyMapper();

  static const String _sandboxFallbackJson = '''
{
  "version": "b2b-driver-v20-fallback",
  "updatedAt": "2026-12-13T00:00:00.000Z",
  "configs": {
    "handover.min_required_points": 16,
    "b2b.credit_warning_utilization_ratio": 0.80,
    "b2b.invitation_validity_hours": 72
  }
}
''';

  static final PublicSystemConfigResponseDto _fallbackDto =
      PublicSystemConfigResponseDto.fromJson(
        jsonDecode(_sandboxFallbackJson) as Map<String, Object?>,
      );

  B2bDriverPolicyConfig fromSystemConfig(SystemConfigState state) {
    final dto = state.dto;
    final minPoints = state.minHandoverPoints > 0
        ? state.minHandoverPoints
        : (_fallbackDto.readInt(const <String>[
                'handover.min_required_points',
              ]) ??
              16);
    final warningRatio =
        dto.readDouble(const <String>[
          'b2b.credit_warning_utilization_ratio',
        ]) ??
        _fallbackDto.readDouble(const <String>[
          'b2b.credit_warning_utilization_ratio',
        ]) ??
        0.80;
    final validityHours =
        dto.readInt(const <String>['b2b.invitation_validity_hours']) ??
        _fallbackDto.readInt(const <String>['b2b.invitation_validity_hours']) ??
        72;

    return B2bDriverPolicyConfig(
      minHandoverPoints: minPoints,
      creditWarningUtilizationRatio: warningRatio,
      vatReadyRequiredForCorporateBilling: true,
      invitationValidityHours: validityHours,
    );
  }
}

/// Kho dữ liệu luồng Tài xế Doanh nghiệp được ủy quyền (`/b2b/driver` — WS 4).
final class B2bDriverRepositoryImpl implements B2bDriverRepository {
  B2bDriverRepositoryImpl({
    required this.apiClient,
    required this.isBackendLive,
  }) {
    _seedInitialData();
  }

  final DrivoApiClient apiClient;
  final bool Function() isBackendLive;

  final List<CorporateDriverInvitation> _invitations =
      <CorporateDriverInvitation>[];
  late PersonalDriverKycState _personalKyc;
  late CorporateCreditSummary _creditSummary;
  final List<B2bAssignedTrip> _assignedTrips = <B2bAssignedTrip>[];

  void _seedInitialData() {
    final now = DateTime.now().toUtc();
    _invitations.addAll(<CorporateDriverInvitation>[
      CorporateDriverInvitation(
        invitationId: 'b2b-inv-2026-01',
        corporateAccountId: 'corp-fpt-001',
        companyName: 'Công ty Cổ phần Công nghệ Hoàng Long',
        companyTaxCode: '0315228899',
        invitedByAdminName: 'Lê Thị Thu Hà (Company Admin)',
        costCenterCode: 'CC-SALES-SGN',
        costCenterName: 'Khối Kinh doanh Miền Nam',
        employeeRole: 'AUTHORIZED_EMPLOYEE',
        invitedAtUtc: now.subtract(const Duration(hours: 3)),
        expiresAtUtc: now.add(const Duration(hours: 69)),
        status: B2bInvitationStatus.pending,
      ),
    ]);

    _personalKyc = const PersonalDriverKycState(
      driverFullName: 'Nguyễn Minh Quân',
      maskedCccd: '0790***8912',
      nfcCccdVerified: false,
      livenessVerified: false,
      gplxVerified: false,
      gplxClass: 'B2',
      status: PersonalKycStatus.notStarted,
    );

    _creditSummary = const CorporateCreditSummary(
      corporateAccountId: 'corp-fpt-001',
      companyName: 'Công ty Cổ phần Công nghệ Hoàng Long',
      companyTaxCode: '0315228899',
      creditLimit: Money.vnd(250000000),
      usedPostpaidBalance: Money.vnd(82400000),
      statementCycleLabelVi: 'Sao kê tháng · Đối soát TGTT / Chuyển khoản NH',
      statementCycleLabelEn:
          'Monthly Statement · TGTT / Corporate Bank Transfer',
    );

    _assignedTrips.addAll(<B2bAssignedTrip>[
      B2bAssignedTrip(
        bookingId: 'bk-b2b-2026-01',
        bookingCode: 'B2B-2026-4410',
        corporateAccountId: 'corp-fpt-001',
        companyName: 'Công ty Cổ phần Công nghệ Hoàng Long',
        companyTaxCode: '0315228899',
        costCenterCode: 'CC-SALES-SGN',
        costCenterName: 'Khối Kinh doanh Miền Nam',
        vehicleId: 'veh-b2b-vf8-01',
        vehicleTitle: 'VinFast VF 8 Plus 2025 (Keyless Tier-2)',
        licensePlate: '51K-882.19',
        isB2bVatReady: true,
        vatReadinessTier: B2bVatReadinessTier.legalEntityFleet,
        startAtUtc: now.add(const Duration(hours: 2)),
        endAtUtc: now.add(const Duration(days: 2, hours: 2)),
        pickupLocation: 'Tòa nhà Bitexco, Quận 1, TP.HCM',
        corporateBilledAmount: const Money.vnd(3240000),
        personalExcessAmount: Money.zero,
        hasTier2DigitalKey: true,
        handoverPointsCaptured: 0,
        handoverCheckInCompleted: false,
        handoverCheckOutCompleted: false,
        status: B2bTripStatus.awaitingDriverKyc,
      ),
      B2bAssignedTrip(
        bookingId: 'bk-b2b-2026-02',
        bookingCode: 'B2B-2026-4418',
        corporateAccountId: 'corp-fpt-001',
        companyName: 'Công ty Cổ phần Công nghệ Hoàng Long',
        companyTaxCode: '0315228899',
        costCenterCode: 'CC-ENG-HAN',
        costCenterName: 'Trung tâm Kỹ thuật Hà Nội',
        vehicleId: 'veh-b2b-camry-02',
        vehicleTitle: 'Toyota Camry 2.5Q 2025 (Đội xe VAT)',
        licensePlate: '30K-991.08',
        isB2bVatReady: true,
        vatReadinessTier: B2bVatReadinessTier.approvedResellerModel,
        startAtUtc: now.add(const Duration(days: 4)),
        endAtUtc: now.add(const Duration(days: 6)),
        pickupLocation: 'Khu CNC Hòa Lạc / Cầu Giấy, Hà Nội',
        corporateBilledAmount: const Money.vnd(3850000),
        personalExcessAmount: const Money.vnd(250000),
        hasTier2DigitalKey: true,
        handoverPointsCaptured: 0,
        handoverCheckInCompleted: false,
        handoverCheckOutCompleted: false,
        status: B2bTripStatus.awaitingDriverKyc,
      ),
    ]);
  }

  B2bDriverHubSnapshot _currentSnapshot() {
    return B2bDriverHubSnapshot(
      invitations: List<CorporateDriverInvitation>.unmodifiable(_invitations),
      personalKyc: _personalKyc,
      creditSummary: _creditSummary,
      assignedTrips: List<B2bAssignedTrip>.unmodifiable(_assignedTrips),
    );
  }

  void _syncTripStatusesAfterKycAndInvite() {
    final hasAccepted = _invitations.any(
      (i) => i.status == B2bInvitationStatus.accepted,
    );
    final kycOk = _personalKyc.isBr01CompliantAt(DateTime.now().toUtc());
    if (!hasAccepted || !kycOk) {
      return;
    }
    for (var i = 0; i < _assignedTrips.length; i++) {
      if (_assignedTrips[i].status == B2bTripStatus.awaitingDriverKyc) {
        _assignedTrips[i] = _assignedTrips[i].copyWith(
          status: B2bTripStatus.readyForHandover,
        );
      }
    }
  }

  @override
  Future<Result<B2bDriverHubSnapshot>> fetchDriverHub() async {
    if (isBackendLive()) {
      try {
        await apiClient.dio.get<Object?>(
          '/b2b/accounts/${_creditSummary.corporateAccountId}/bookings',
        );
      } on DioException {
        // Fallback ngoại tuyến DEV.
      }
    }
    return Success<B2bDriverHubSnapshot>(_currentSnapshot());
  }

  @override
  Future<Result<CorporateDriverInvitation>> respondToInvitation({
    required String invitationId,
    required bool accept,
    required String idempotencyKey,
  }) async {
    final idx = _invitations.indexWhere((i) => i.invitationId == invitationId);
    if (idx < 0) {
      return const FailureResult<CorporateDriverInvitation>(
        ValidationFailure(
          code: 'B2B_INVITATION_NOT_FOUND',
          message: 'Không tìm thấy lời mời Tài xế Doanh nghiệp.',
        ),
      );
    }

    if (isBackendLive()) {
      try {
        await apiClient.dio.post<Object?>(
          '/b2b/invitations/$invitationId/accept',
          data: <String, Object?>{'accept': accept},
          options: Options(
            headers: <String, Object?>{
              DrivoApiConfig.idempotencyKeyHeader: idempotencyKey,
            },
          ),
        );
      } on DioException {
        // Fallback ngoại tuyến DEV.
      }
    }

    final updated = _invitations[idx].copyWith(
      status: accept
          ? B2bInvitationStatus.accepted
          : B2bInvitationStatus.declined,
    );
    _invitations[idx] = updated;
    _syncTripStatusesAfterKycAndInvite();
    return Success<CorporateDriverInvitation>(updated);
  }

  @override
  Future<Result<PersonalDriverKycState>> completePersonalBr01Kyc({
    required String nfcSessionToken,
    required String gplxNumberMasked,
    required String gplxClass,
    required DateTime gplxExpiryUtc,
    required String idempotencyKey,
  }) async {
    if (isBackendLive()) {
      try {
        await apiClient.dio.post<Object?>(
          '/b2b/driver/personal-kyc',
          data: <String, Object?>{
            'nfcSessionToken': nfcSessionToken,
            'gplxNumberMasked': gplxNumberMasked,
            'gplxClass': gplxClass,
            'gplxExpiry': gplxExpiryUtc.toIso8601String(),
          },
          options: Options(
            headers: <String, Object?>{
              DrivoApiConfig.idempotencyKeyHeader: idempotencyKey,
            },
          ),
        );
      } on DioException {
        // Fallback ngoại tuyến DEV.
      }
    }

    _personalKyc = _personalKyc.copyWith(
      nfcCccdVerified: true,
      livenessVerified: true,
      gplxVerified: true,
      gplxClass: gplxClass,
      gplxExpiryUtc: gplxExpiryUtc,
      verifiedAtUtc: DateTime.now().toUtc(),
      status: PersonalKycStatus.verified,
    );
    _syncTripStatusesAfterKycAndInvite();
    return Success<PersonalDriverKycState>(_personalKyc);
  }

  @override
  Future<Result<B2bAssignedTrip>> completeHandoverCheckpoint({
    required String bookingId,
    required bool isCheckOut,
    required int capturedPoints,
    required String idempotencyKey,
  }) async {
    final idx = _assignedTrips.indexWhere((t) => t.bookingId == bookingId);
    if (idx < 0) {
      return const FailureResult<B2bAssignedTrip>(
        ValidationFailure(
          code: 'B2B_TRIP_NOT_FOUND',
          message: 'Không tìm thấy chuyến công tác B2B.',
        ),
      );
    }

    if (isBackendLive()) {
      try {
        await apiClient.dio.post<Object?>(
          '/bookings/$bookingId/handover',
          data: <String, Object?>{
            'type': isCheckOut ? 'CHECK_OUT' : 'CHECK_IN',
            'capturedPoints': capturedPoints,
            'b2bAuthorizedDriver': true,
          },
          options: Options(
            headers: <String, Object?>{
              DrivoApiConfig.idempotencyKeyHeader: idempotencyKey,
            },
          ),
        );
      } on DioException {
        // Fallback ngoại tuyến DEV.
      }
    }

    final current = _assignedTrips[idx];
    final updated = isCheckOut
        ? current.copyWith(
            handoverPointsCaptured: capturedPoints,
            handoverCheckOutCompleted: true,
            status: B2bTripStatus.completed,
          )
        : current.copyWith(
            handoverPointsCaptured: capturedPoints,
            handoverCheckInCompleted: true,
            status: B2bTripStatus.inTrip,
          );
    _assignedTrips[idx] = updated;
    return Success<B2bAssignedTrip>(updated);
  }

  @override
  Future<Result<B2bAssignedTrip>> activateTier2DigitalKeyHandoff({
    required String bookingId,
    required String idempotencyKey,
  }) async {
    final idx = _assignedTrips.indexWhere((t) => t.bookingId == bookingId);
    if (idx < 0) {
      return const FailureResult<B2bAssignedTrip>(
        ValidationFailure(
          code: 'B2B_TRIP_NOT_FOUND',
          message:
              'Không tìm thấy chuyến công tác B2B để kích hoạt Chìa khóa số.',
        ),
      );
    }

    final current = _assignedTrips[idx];
    if (!current.hasTier2DigitalKey) {
      return const FailureResult<B2bAssignedTrip>(
        ValidationFailure(
          code: 'TIER2_KEYLESS_NOT_SUPPORTED',
          message: 'Xe này chưa trang bị IoT Keyless Tier-2.',
        ),
      );
    }

    final updated = current.copyWith(digitalKeyHandoffActive: true);
    _assignedTrips[idx] = updated;
    return Success<B2bAssignedTrip>(updated);
  }
}

final b2bDriverPolicyMapperProvider = Provider<B2bDriverPolicyMapper>(
  (ref) => const B2bDriverPolicyMapper(),
);

final b2bDriverRepositoryProvider = Provider<B2bDriverRepository>((ref) {
  final apiClient = ref.watch(drivoApiClientProvider);
  return B2bDriverRepositoryImpl(
    apiClient: apiClient,
    isBackendLive: () =>
        ref.read(systemConfigProvider).source == SystemConfigSource.liveBackend,
  );
});
