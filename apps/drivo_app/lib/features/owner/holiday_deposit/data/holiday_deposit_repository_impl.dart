import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:drivo_api_client/drivo_api_client.dart';
import 'package:drivo_core/drivo_core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/config/system_config_provider.dart';
import '../../../../core/network/api_client_provider.dart';
import '../domain/holiday_deposit_entities.dart';
import '../domain/holiday_deposit_repository.dart';

/// Đọc tham số động Ký quỹ cam kết Lễ Tết từ `SystemConfig` (BR-02).
final class HolidayDepositPolicyMapper {
  const HolidayDepositPolicyMapper();

  static const String _sandboxFallbackJson = '''
{
  "version": "owner-holiday-deposit-fallback-v1",
  "updatedAt": "2026-12-13T00:00:00.000Z",
  "configs": {
    "holiday.commitment_deposit_per_vehicle_vnd": 3000000,
    "holiday.deposit_release_days_after_period": 7
  }
}
''';

  static final PublicSystemConfigResponseDto _fallbackDto =
      PublicSystemConfigResponseDto.fromJson(
        jsonDecode(_sandboxFallbackJson) as Map<String, Object?>,
      );

  HolidayDepositPolicy fromSystemConfig(SystemConfigState state) {
    final dto = state.dto;
    int readInt(List<String> keys) =>
        dto.readInt(keys) ?? _fallbackDto.readInt(keys) ?? 0;

    return HolidayDepositPolicy(
      requiredDepositPerVehicle: Money.vnd(
        readInt(const <String>[
          'holiday.commitment_deposit_per_vehicle_vnd',
          'pricing.holiday_commitment_deposit_vnd',
        ]),
      ),
      ownerCancelDepositPenaltyRate: state.ownerCancelPenaltyRate,
      ownerCancelPenaltyCap: Money.vnd(state.ownerCancelPenaltyCapVnd),
      releaseDaysAfterHoliday: readInt(const <String>[
        'holiday.deposit_release_days_after_period',
      ]),
    );
  }
}

/// Repository Ký quỹ cam kết Lễ Tết qua TGTT (`GET/POST /v1/owner/holiday-deposits`).
final class HolidayDepositRepositoryImpl implements HolidayDepositRepository {
  HolidayDepositRepositoryImpl({
    required this.apiClient,
    required this.isBackendLive,
  });

  final DrivoApiClient apiClient;
  final bool Function() isBackendLive;
  bool _seeded = false;
  final List<HolidayCommitmentDeposit> _deposits = <HolidayCommitmentDeposit>[];

  void _ensureSeeded(HolidayDepositPolicy policy) {
    if (_seeded) {
      return;
    }
    _seeded = true;
    final perVehicle = policy.requiredDepositPerVehicle;
    _deposits.addAll(<HolidayCommitmentDeposit>[
      HolidayCommitmentDeposit(
        id: 'hd-tet-2027',
        ownerId: 'preview-user',
        period: HolidayPeriodSlot(
          id: 'TET-2027',
          name: 'Tết Nguyên Đán 2027',
          startAtUtc: DateTime.utc(2027, 2, 4),
          endAtUtc: DateTime.utc(2027, 2, 14),
          calendarOpen: false,
        ),
        vehicleCount: 2,
        requiredAmount: perVehicle.multiply(2),
        heldAmount: Money.zero,
        deductedPenaltyAmount: Money.zero,
        status: HolidayDepositStatus.notDeposited,
        tgttAccountReference: 'TGTT-VA-DRIVO-TET2027',
        releaseEligibleAtUtc: DateTime.utc(
          2027,
          2,
          14,
        ).add(Duration(days: policy.releaseDaysAfterHoliday)),
      ),
      HolidayCommitmentDeposit(
        id: 'hd-newyear-2027',
        ownerId: 'preview-user',
        period: HolidayPeriodSlot(
          id: 'NEWYEAR-2027',
          name: 'Tết Dương Lịch 2027',
          startAtUtc: DateTime.utc(2026, 12, 31),
          endAtUtc: DateTime.utc(2027, 1, 4),
          calendarOpen: true,
        ),
        vehicleCount: 1,
        requiredAmount: perVehicle,
        heldAmount: perVehicle,
        deductedPenaltyAmount: Money.zero,
        status: HolidayDepositStatus.activeHeldAtTgtt,
        tgttAccountReference: 'TGTT-VA-DRIVO-NY2027',
        depositedAtUtc: DateTime.now().toUtc().subtract(
          const Duration(days: 5),
        ),
        releaseEligibleAtUtc: DateTime.utc(
          2027,
          1,
          4,
        ).add(Duration(days: policy.releaseDaysAfterHoliday)),
      ),
    ]);
  }

  @override
  Future<Result<List<HolidayCommitmentDeposit>>> fetchHolidayDeposits({
    required HolidayDepositPolicy policy,
  }) async {
    _ensureSeeded(policy);
    return Success<List<HolidayCommitmentDeposit>>(
      List<HolidayCommitmentDeposit>.unmodifiable(_deposits),
    );
  }

  @override
  Future<Result<HolidayCommitmentDeposit>> initiateDepositViaTgtt({
    required String periodId,
    required int vehicleCount,
    required Money amount,
    required String idempotencyKey,
  }) async {
    final idx = _deposits.indexWhere((d) => d.period.id == periodId);
    if (idx < 0) {
      return const FailureResult<HolidayCommitmentDeposit>(
        ValidationFailure(
          code: 'HOLIDAY_PERIOD_NOT_FOUND',
          message: 'Không tìm thấy đợt Lễ Tết cần ký quỹ.',
        ),
      );
    }

    var confirmedFromServer = false;
    if (isBackendLive()) {
      try {
        await apiClient.dio.post<Object?>(
          '/owner/holiday-deposits',
          data: <String, Object?>{
            'holidayPeriodCode': periodId,
            'amountVnd': amount.amount,
          },
          options: Options(
            headers: <String, Object?>{
              DrivoApiConfig.idempotencyKeyHeader: idempotencyKey,
            },
          ),
        );
        confirmedFromServer = true;
      } on DioException {
        // Ngoại tuyến: tạo mã VietQR chờ xác nhận IPN từ TGTT.
      }
    }

    final current = _deposits[idx];
    final next = current.copyWith(
      vehicleCount: vehicleCount,
      requiredAmount: amount,
      heldAmount: confirmedFromServer ? amount : current.heldAmount,
      status: confirmedFromServer
          ? HolidayDepositStatus.activeHeldAtTgtt
          : HolidayDepositStatus.pendingIpn,
      vietQrPayload:
          '00020101021238570010A000000727012700069704360113${current.tgttAccountReference}5407${amount.amount}5802VN6304DRVO',
      depositedAtUtc: confirmedFromServer ? DateTime.now().toUtc() : null,
    );
    _deposits[idx] = next;
    return Success<HolidayCommitmentDeposit>(next);
  }

  @override
  Future<Result<HolidayCommitmentDeposit>> confirmSandboxDepositIpn({
    required String depositId,
    required String idempotencyKey,
  }) async {
    final idx = _deposits.indexWhere((d) => d.id == depositId);
    if (idx < 0) {
      return const FailureResult<HolidayCommitmentDeposit>(
        ValidationFailure(
          code: 'HOLIDAY_DEPOSIT_NOT_FOUND',
          message: 'Không tìm thấy lệnh ký quỹ Lễ Tết.',
        ),
      );
    }

    final current = _deposits[idx];
    final updated = current.copyWith(
      heldAmount: current.requiredAmount,
      status: HolidayDepositStatus.activeHeldAtTgtt,
      depositedAtUtc: DateTime.now().toUtc(),
    );
    _deposits[idx] = updated;
    return Success<HolidayCommitmentDeposit>(updated);
  }

  @override
  Future<Result<HolidayCommitmentDeposit>> setHolidayCalendarOpen({
    required String depositId,
    required bool open,
    required String idempotencyKey,
  }) async {
    final idx = _deposits.indexWhere((d) => d.id == depositId);
    if (idx < 0) {
      return const FailureResult<HolidayCommitmentDeposit>(
        ValidationFailure(
          code: 'HOLIDAY_DEPOSIT_NOT_FOUND',
          message: 'Không tìm thấy đợt Lễ Tết.',
        ),
      );
    }
    final current = _deposits[idx];
    final updated = current.copyWith(
      period: current.period.copyWith(calendarOpen: open),
    );
    _deposits[idx] = updated;
    return Success<HolidayCommitmentDeposit>(updated);
  }

  @override
  Future<Result<HolidayCommitmentDeposit>> requestRefundAfterHoliday({
    required String depositId,
    required String idempotencyKey,
  }) async {
    final idx = _deposits.indexWhere((d) => d.id == depositId);
    if (idx < 0) {
      return const FailureResult<HolidayCommitmentDeposit>(
        ValidationFailure(
          code: 'HOLIDAY_DEPOSIT_NOT_FOUND',
          message: 'Không tìm thấy khoản ký quỹ để hoàn trả.',
        ),
      );
    }
    final current = _deposits[idx];
    final updated = current.copyWith(
      status: HolidayDepositStatus.refunded,
      heldAmount: Money.zero,
      period: current.period.copyWith(calendarOpen: false),
    );
    _deposits[idx] = updated;
    return Success<HolidayCommitmentDeposit>(updated);
  }
}

final holidayDepositPolicyMapperProvider = Provider<HolidayDepositPolicyMapper>(
  (ref) => const HolidayDepositPolicyMapper(),
);

final holidayDepositRepositoryProvider = Provider<HolidayDepositRepository>((
  ref,
) {
  final apiClient = ref.watch(drivoApiClientProvider);
  return HolidayDepositRepositoryImpl(
    apiClient: apiClient,
    isBackendLive: () =>
        ref.read(systemConfigProvider).source == SystemConfigSource.liveBackend,
  );
});
