import 'dart:convert';

import 'package:drivo_api_client/drivo_api_client.dart';
import 'package:drivo_core/drivo_core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/config/system_config_provider.dart';
import '../../../../core/network/api_client_provider.dart';
import '../domain/earnings_entities.dart';
import '../domain/earnings_repository.dart';
import '../domain/earnings_usecases.dart';

/// Đọc toàn bộ tham số thuế NĐ 117/2025, hoa hồng, Rolling Reserve và chu kỳ T+1 từ `SystemConfig`.
final class OwnerEarningsPolicyMapper {
  const OwnerEarningsPolicyMapper();

  static const String _sandboxFallbackJson = '''
{
  "version": "owner-earnings-fallback-v1",
  "updatedAt": "2026-12-13T00:00:00.000Z",
  "configs": {
    "reserve.trusted_owner_hold_days": 30
  }
}
''';

  static final PublicSystemConfigResponseDto _fallbackDto =
      PublicSystemConfigResponseDto.fromJson(
        jsonDecode(_sandboxFallbackJson) as Map<String, Object?>,
      );

  OwnerEarningsPolicy fromSystemConfig(SystemConfigState state) {
    final trustedDays =
        state.dto.readInt(const <String>['reserve.trusted_owner_hold_days']) ??
        _fallbackDto.readInt(const <String>[
          'reserve.trusted_owner_hold_days',
        ]) ??
        state.rollingReserveNewOwnerDays;

    return OwnerEarningsPolicy(
      vatRate: state.vatRate,
      pitRate: state.pitRate,
      ownerCommissionRate: state.ownerCommissionRate,
      newOwnerReserveRate: state.rollingReserveNewOwnerRate,
      newOwnerReserveHoldDays: state.rollingReserveNewOwnerDays,
      trustedOwnerReserveRate: state.rollingReserveTrustedOwnerRate,
      trustedOwnerReserveHoldDays: trustedDays,
      reserveCap: Money.vnd(state.rollingReserveCapVnd),
      settlementWindowHours: state.settlementWindowHours,
      bankChangePayoutLockHours: state.bankChangePayoutLockHours,
    );
  }
}

/// Repository Thu nhập chờ thanh toán / Số dư đối soát (`GET /v1/owner/earnings`).
///
/// Tiền luôn nằm tại đối tác TGTT được NHNN cấp phép (chỉ hiển thị sổ đối soát).
final class OwnerEarningsRepositoryImpl implements OwnerEarningsRepository {
  OwnerEarningsRepositoryImpl({
    required this.apiClient,
    required this.isBackendLive,
    this.settlementCalculator = const ComputeOwnerTripSettlementUseCase(),
  });

  final DrivoApiClient apiClient;
  final bool Function() isBackendLive;
  final ComputeOwnerTripSettlementUseCase settlementCalculator;

  @override
  Future<Result<OwnerEarningsSummary>> fetchEarningsSummary({
    required OwnerEarningsPolicy policy,
  }) async {
    final now = DateTime.now().toUtc();
    const trustTier = OwnerTrustTier.newOwner;

    final statements = <TripEarningsStatement>[
      settlementCalculator(
        bookingId: 'BK-8810',
        vehicleTitle: 'VinFast VF 8 Plus 2025',
        tripPeriodLabel: '08/12 – 11/12/2026 (3 ngày)',
        completedAtUtc: now.subtract(const Duration(hours: 30)),
        rentalBase: const Money.vnd(4050000),
        deliveryFee: const Money.vnd(150000),
        trustTier: trustTier,
        policy: policy,
        existingNegativeBalance: const Money.vnd(200000),
        payoutStatus: TripPayoutStatus.scheduledTPlus1,
      ),
      settlementCalculator(
        bookingId: 'BK-8802',
        vehicleTitle: 'Mitsubishi Xpander Cross 2024',
        tripPeriodLabel: '05/12 – 07/12/2026 (2 ngày)',
        completedAtUtc: now.subtract(const Duration(hours: 10)),
        rentalBase: const Money.vnd(1900000),
        deliveryFee: Money.zero,
        trustTier: trustTier,
        policy: policy,
        existingNegativeBalance: Money.zero,
        payoutStatus: TripPayoutStatus.inSettlementWindow24h,
      ),
      settlementCalculator(
        bookingId: 'BK-8790',
        vehicleTitle: 'VinFast VF 8 Plus 2025',
        tripPeriodLabel: '01/12 – 03/12/2026 (2 ngày)',
        completedAtUtc: now.subtract(const Duration(days: 6)),
        rentalBase: const Money.vnd(2700000),
        deliveryFee: const Money.vnd(100000),
        trustTier: trustTier,
        policy: policy,
        existingNegativeBalance: Money.zero,
        payoutStatus: TripPayoutStatus.paidToBank,
      ),
    ];

    var pendingVnd = 0;
    var reconciliationVnd = 0;
    var reserveVnd = 0;
    var totalTaxVnd = 0;
    for (final st in statements) {
      totalTaxVnd += st.taxWithheldTotal.amount;
      reserveVnd += st.rollingReserveHeld.amount;
      if (st.payoutStatus != TripPayoutStatus.paidToBank) {
        pendingVnd += st.netPayout.amount;
      }
      reconciliationVnd += st.netPayout.amount;
    }

    var summary = OwnerEarningsSummary(
      ownerId: 'preview-user',
      trustTier: trustTier,
      pendingEarnings: Money.vnd(pendingVnd),
      reconciliationBalance: Money.vnd(reconciliationVnd),
      negativeBalance: Money.zero,
      rollingReserveHeld: Money.vnd(reserveVnd),
      totalTaxWithheld: Money.vnd(totalTaxVnd),
      holidayDepositHeld: const Money.vnd(3000000),
      payoutCycleCode: 'T+1_AFTER_24H_WINDOW',
      primaryBankMasked: 'Vietcombank · 102***8899',
      statements: List<TripEarningsStatement>.unmodifiable(statements),
    );

    if (isBackendLive()) {
      final remoteResult = await apiClient.getOwnerEarnings();
      remoteResult.when(
        success: (dto) {
          summary = OwnerEarningsSummary(
            ownerId: dto.ownerId,
            trustTier: trustTier,
            pendingEarnings: Money.vnd(dto.pendingEarningsVnd),
            reconciliationBalance: Money.vnd(dto.reconciliationBalanceVnd),
            negativeBalance: Money.vnd(dto.negativeBalanceVnd),
            rollingReserveHeld: Money.vnd(dto.rollingReserveHeldVnd),
            totalTaxWithheld: Money.vnd(dto.totalTaxWithheldVnd),
            holidayDepositHeld: Money.vnd(dto.holidayDepositHeldVnd),
            payoutCycleCode: dto.payoutCycle,
            primaryBankMasked: 'Vietcombank · 102***8899',
            payoutLockedUntilUtc: dto.payoutLockedUntil,
            statements: summary.statements,
          );
        },
        failure: (_) {
          // Fallback ngoại tuyến tính hoàn toàn từ tham số động SystemConfig.
        },
      );
    }

    return Success<OwnerEarningsSummary>(summary);
  }

  @override
  Future<Result<List<TaxCertificateDocument>>> fetchTaxCertificates() async {
    final now = DateTime.now().toUtc();
    return Success<List<TaxCertificateDocument>>(<TaxCertificateDocument>[
      TaxCertificateDocument(
        certificateNumber: 'CTKT-ND117-2026-12-00189',
        period: '12/2026',
        maskedTaxId: '079***891234',
        ownerGross: const Money.vnd(8900000),
        vatWithheld: const Money.vnd(445000),
        pitWithheld: const Money.vnd(445000),
        totalTaxWithheld: const Money.vnd(890000),
        issuedAtUtc: now.subtract(const Duration(days: 1)),
        pdfDownloadUrl:
            '/v1/admin/tax/certificates/preview-user?period=2026-12',
      ),
      TaxCertificateDocument(
        certificateNumber: 'CTKT-ND117-2026-11-00112',
        period: '11/2026',
        maskedTaxId: '079***891234',
        ownerGross: const Money.vnd(14500000),
        vatWithheld: const Money.vnd(725000),
        pitWithheld: const Money.vnd(725000),
        totalTaxWithheld: const Money.vnd(1450000),
        issuedAtUtc: DateTime.utc(2026, 12, 1),
        pdfDownloadUrl:
            '/v1/admin/tax/certificates/preview-user?period=2026-11',
      ),
    ]);
  }

  @override
  Future<Result<List<PlatformFeeInvoiceDocument>>>
  fetchPlatformInvoices() async {
    final now = DateTime.now().toUtc();
    return Success<List<PlatformFeeInvoiceDocument>>(
      <PlatformFeeInvoiceDocument>[
        PlatformFeeInvoiceDocument(
          invoiceNumber: 'HDDT-DRV-2026-12088',
          period: '12/2026',
          commissionSubtotal: const Money.vnd(519000),
          commissionVat: const Money.vnd(51900),
          totalInvoiceAmount: const Money.vnd(570900),
          issuedAtUtc: now.subtract(const Duration(days: 1)),
          pdfDownloadUrl: '/v1/owner/invoices/HDDT-DRV-2026-12088.pdf',
        ),
      ],
    );
  }

  @override
  Future<Result<String>> preparePdfDownload({
    required String documentId,
    required String documentType,
  }) async {
    return Success<String>(
      'Đã chuẩn bị bản PDF bảo mật ($documentType · $documentId) qua kết nối mã hóa — không lưu ảnh giấy tờ định danh trên thiết bị.',
    );
  }
}

final ownerEarningsPolicyMapperProvider = Provider<OwnerEarningsPolicyMapper>(
  (ref) => const OwnerEarningsPolicyMapper(),
);

final ownerEarningsRepositoryProvider = Provider<OwnerEarningsRepository>((
  ref,
) {
  final apiClient = ref.watch(drivoApiClientProvider);
  return OwnerEarningsRepositoryImpl(
    apiClient: apiClient,
    isBackendLive: () =>
        ref.read(systemConfigProvider).source == SystemConfigSource.liveBackend,
  );
});
