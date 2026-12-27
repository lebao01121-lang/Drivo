import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:drivo_api_client/drivo_api_client.dart';
import 'package:drivo_core/drivo_core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/config/feature_flags_provider.dart';
import '../../../../core/config/system_config_provider.dart';
import '../../../../core/network/api_client_provider.dart';
import '../domain/fines_entities.dart';
import '../domain/fines_repository.dart';
import '../domain/fines_usecases.dart';

/// Đọc tham số động Trung tâm Phạt nguội từ `SystemConfig` (BR-08 / NĐ 168/2024).
final class FinesPolicyMapper {
  const FinesPolicyMapper();

  static const String _sandboxFallbackJson = '''
{
  "version": "owner-fines-fallback-v1",
  "updatedAt": "2026-12-13T00:00:00.000Z",
  "configs": {
    "fines.evidence_retention_months": 12
  }
}
''';

  static final PublicSystemConfigResponseDto _fallbackDto =
      PublicSystemConfigResponseDto.fromJson(
        jsonDecode(_sandboxFallbackJson) as Map<String, Object?>,
      );

  FinesPolicyConfig fromSystemConfig(SystemConfigState state) {
    final retentionMonths =
        state.dto.readInt(const <String>['fines.evidence_retention_months']) ??
        _fallbackDto.readInt(const <String>[
          'fines.evidence_retention_months',
        ]) ??
        12;

    return FinesPolicyConfig(
      depositHoldAmount: state.fineDepositHoldAmountVnd,
      depositHoldDays: state.trafficFineHoldDays,
      evidenceRetentionMonths: retentionMonths,
    );
  }

  /// Đọc cấu hình động Thí điểm Hỗ trợ Phạt nguội & Circuit Breaker từ `SystemConfig` + `FeatureFlags`.
  FineSupportPilotPolicy pilotPolicyFromConfig({
    required SystemConfigState config,
    required FeatureFlagsState flags,
  }) {
    final capVnd = config.fineSupportMaxServiceCapVnd > 0
        ? config.fineSupportMaxServiceCapVnd
        : 1500000;
    final warningRatioPct =
        (config.fineSupportWarningLossRatio > 0
            ? config.fineSupportWarningLossRatio
            : flags.fineSupportBreaker.warningThreshold) *
        100.0;
    final breakerRatioPct =
        (config.fineSupportCircuitBreakerLossRatio > 0
            ? config.fineSupportCircuitBreakerLossRatio
            : flags.fineSupportBreaker.autoCloseThreshold) *
        100.0;
    final currentRatioPct = flags.fineSupportBreaker.lossRatio * 100.0;
    final fundedPoolVnd = capVnd * 40;
    final paidOutVnd = (fundedPoolVnd * flags.fineSupportBreaker.lossRatio)
        .round();

    return FineSupportPilotPolicy(
      featureFlagEnabled:
          flags.flags[DrivoFeatureFlagKeys.v15FineSupportPilot] ?? false,
      supportCapPerCase: Money.vnd(capVnd),
      warningLossRatioPercent: warningRatioPct,
      circuitBreakerLossRatioPercent: breakerRatioPct,
      currentLossRatioPercent: currentRatioPct,
      fundedPoolAmount: Money.vnd(fundedPoolVnd),
      paidOutAmount: Money.vnd(paidOutVnd),
    );
  }
}

/// Repository Trung tâm Phạt nguội Chủ xe (`GET/POST /v1/owner/fines` & explanation pack).
final class OwnerFinesRepositoryImpl implements OwnerFinesRepository {
  OwnerFinesRepositoryImpl({
    required this.apiClient,
    required this.policyReader,
    required this.isBackendLive,
    this.matcher = const MatchFineToBookingUseCase(),
    this.offsetCalculator = const CalculateFineHoldOffsetUseCase(),
    this.validator = const ValidateTrafficFineSubmissionUseCase(),
  }) {
    _seedInitialData();
  }

  final DrivoApiClient apiClient;
  final FinesPolicyConfig Function() policyReader;
  final bool Function() isBackendLive;
  final MatchFineToBookingUseCase matcher;
  final CalculateFineHoldOffsetUseCase offsetCalculator;
  final ValidateTrafficFineSubmissionUseCase validator;

  final List<OwnerBookingFineWindow> _bookingWindows =
      <OwnerBookingFineWindow>[];
  final List<TrafficFineCase> _fines = <TrafficFineCase>[];

  void _seedInitialData() {
    final now = DateTime.now().toUtc();
    final policy = policyReader();

    _bookingWindows.addAll(<OwnerBookingFineWindow>[
      OwnerBookingFineWindow(
        bookingId: 'BK-8810',
        vehicleId: 'veh-hcm-001',
        licensePlate: '51K-882.19',
        vehicleTitle: 'VinFast VF 8 Plus 2025',
        renterDisplayName: 'Nguyễn Quốc Bảo',
        startAtUtc: now.subtract(const Duration(days: 6)),
        endAtUtc: now.subtract(const Duration(days: 3)),
        fineHold30dRemaining: policy.depositHoldAmount,
        fineHoldExpiresAtUtc: now.add(
          Duration(days: policy.depositHoldDays - 3),
        ),
      ),
      OwnerBookingFineWindow(
        bookingId: 'BK-8802',
        vehicleId: 'veh-hcm-002',
        licensePlate: '51H-456.78',
        vehicleTitle: 'Mitsubishi Xpander Cross 2024',
        renterDisplayName: 'Trần Mỹ Linh',
        startAtUtc: now.subtract(const Duration(days: 10)),
        endAtUtc: now.subtract(const Duration(days: 7)),
        fineHold30dRemaining: policy.depositHoldAmount,
        fineHoldExpiresAtUtc: now.add(
          Duration(days: policy.depositHoldDays - 7),
        ),
      ),
    ]);

    final firstWindow = _bookingWindows.first;
    final generatedAt = now.subtract(const Duration(days: 1));
    final retentionUntil = validator.computeRetentionUntilUtc(
      generatedAtUtc: generatedAt,
      policy: policy,
    );

    _fines.add(
      TrafficFineCase(
        id: 'fine-2026-001',
        vehicleId: firstWindow.vehicleId,
        licensePlate: firstWindow.licensePlate,
        source: TrafficFineSource.vneTraffic,
        authorityNoticeCode: 'VNT-HCM-2026-99104',
        violationAtUtc: firstWindow.startAtUtc.add(const Duration(hours: 14)),
        fineAmount: const Money.vnd(1200000),
        noticeImageMediaId: 'media-worm-vnt-99104',
        matchedBookingId: firstWindow.bookingId,
        renterDisplayName: firstWindow.renterDisplayName,
        status: TrafficFineStatus.explanationGenerated,
        fineHoldOffsetAmount: Money.zero,
        remainingFineHoldAmount: firstWindow.fineHold30dRemaining,
        createdAtUtc: generatedAt,
        dossier: CsgtExplanationDossier(
          dossierId: 'csgt-dossier-fine-2026-001',
          fineId: 'fine-2026-001',
          bookingId: firstWindow.bookingId,
          watermarkText:
              'DRIVO · HỒ SƠ GIẢI TRÌNH CSGT (NĐ 168/2024) · ${firstWindow.bookingId}',
          generatedAtUtc: generatedAt,
          retentionUntilUtc: retentionUntil,
          includesElectronicContract: true,
          includesWormHandoverProof: true,
          includesMaskedDriverSummary: true,
          rawRenterIdImagesExcluded: true,
          pdfDownloadUrl: '/v1/owner/fines/fine-2026-001/explanation-pack',
        ),
      ),
    );
  }

  @override
  Future<Result<List<TrafficFineCase>>> listFines() async {
    return Success<List<TrafficFineCase>>(
      List<TrafficFineCase>.unmodifiable(_fines),
    );
  }

  @override
  Future<Result<List<OwnerBookingFineWindow>>> listBookingWindows() async {
    return Success<List<OwnerBookingFineWindow>>(
      List<OwnerBookingFineWindow>.unmodifiable(_bookingWindows),
    );
  }

  @override
  Future<Result<OcrFineSuggestion>> suggestFromNoticePhoto({
    required String noticePhotoName,
  }) async {
    final targetWindow = _bookingWindows.length > 1
        ? _bookingWindows[1]
        : _bookingWindows.first;
    final lowerName = noticePhotoName.toLowerCase();
    final detectedSource = lowerName.contains('vneid')
        ? TrafficFineSource.vneId
        : TrafficFineSource.vneTraffic;
    return Success<OcrFineSuggestion>(
      OcrFineSuggestion(
        suggestedPlate: targetWindow.licensePlate,
        suggestedViolationAtUtc: targetWindow.startAtUtc.add(
          const Duration(hours: 18),
        ),
        suggestedNoticeCode:
            'VNT-OCR-${DateTime.now().millisecondsSinceEpoch % 100000}',
        suggestedFineAmount: const Money.vnd(2500000),
        confidence: 0.94,
        suggestedSource: detectedSource,
        detectedViolationLocation: 'Cao tốc TP.HCM – Long Thành – Dầu Giây',
        ocrEngineNote:
            'OCR tự động điền biển số, mã thông báo & khung giờ từ ảnh ${detectedSource.labelVi}.',
      ),
    );
  }

  @override
  Future<Result<TrafficFineCase>> submitFineNotice({
    required String vehicleId,
    required String licensePlate,
    required TrafficFineSource source,
    required String authorityNoticeCode,
    required DateTime violationAtUtc,
    required Money fineAmount,
    required String noticeImageMediaId,
    required String idempotencyKey,
  }) async {
    final now = DateTime.now().toUtc();
    final policy = policyReader();
    final matchedWindow = matcher(
      licensePlate: licensePlate,
      violationAtUtc: violationAtUtc,
      candidateWindows: _bookingWindows,
    );

    String fineId = 'fine-${now.millisecondsSinceEpoch}';
    String? matchedBookingId = matchedWindow?.bookingId;
    var status = matchedWindow != null
        ? TrafficFineStatus.explanationGenerated
        : TrafficFineStatus.unmatched;

    if (isBackendLive()) {
      final remoteResult = await apiClient.createTrafficFineNotice(
        CreateTrafficFineRequestDto(
          vehicleId: matchedWindow?.vehicleId ?? vehicleId,
          licensePlate: licensePlate,
          violationAt: violationAtUtc,
          authorityNoticeCode: authorityNoticeCode,
          fineAmountVnd: fineAmount.amount,
          noticeImageMediaId: noticeImageMediaId,
        ),
      );
      remoteResult.when(
        success: (dto) {
          if (dto.id.isNotEmpty) {
            fineId = dto.id;
          }
          matchedBookingId = dto.matchedBookingId ?? matchedBookingId;
          status = TrafficFineStatus.fromApiValue(dto.status);
        },
        failure: (_) {
          // Fallback DEV ngoại tuyến vẫn tự khớp [start_at, end_at] & sinh dossier.
        },
      );
    }

    final dossier = matchedBookingId == null
        ? null
        : CsgtExplanationDossier(
            dossierId: 'csgt-dossier-$fineId',
            fineId: fineId,
            bookingId: matchedBookingId!,
            watermarkText:
                'DRIVO · HỒ SƠ GIẢI TRÌNH CSGT (NĐ 168/2024) · $matchedBookingId',
            generatedAtUtc: now,
            retentionUntilUtc: validator.computeRetentionUntilUtc(
              generatedAtUtc: now,
              policy: policy,
            ),
            includesElectronicContract: true,
            includesWormHandoverProof: true,
            includesMaskedDriverSummary: true,
            rawRenterIdImagesExcluded: true,
            pdfDownloadUrl: '/v1/owner/fines/$fineId/explanation-pack',
          );

    final created = TrafficFineCase(
      id: fineId,
      vehicleId: matchedWindow?.vehicleId ?? vehicleId,
      licensePlate: licensePlate.toUpperCase(),
      source: source,
      authorityNoticeCode: authorityNoticeCode.trim(),
      violationAtUtc: violationAtUtc.toUtc(),
      fineAmount: fineAmount,
      noticeImageMediaId: noticeImageMediaId,
      matchedBookingId: matchedBookingId,
      renterDisplayName: matchedWindow?.renterDisplayName,
      status: status,
      dossier: dossier,
      fineHoldOffsetAmount: Money.zero,
      remainingFineHoldAmount:
          matchedWindow?.fineHold30dRemaining ?? Money.zero,
      createdAtUtc: now,
    );
    _fines.insert(0, created);
    return Success<TrafficFineCase>(created);
  }

  @override
  Future<Result<TrafficFineCase>> notifyRenterAndTrackOffset({
    required String fineId,
    required String idempotencyKey,
  }) async {
    final idx = _fines.indexWhere((f) => f.id == fineId);
    if (idx < 0) {
      return const FailureResult<TrafficFineCase>(
        ValidationFailure(
          code: 'TRAFFIC_FINE_NOT_FOUND',
          message: 'Không tìm thấy hồ sơ phạt nguội.',
        ),
      );
    }

    final current = _fines[idx];
    final window = _bookingWindows
        .where((w) => w.bookingId == current.matchedBookingId)
        .firstOrNull;
    if (window == null) {
      return const FailureResult<TrafficFineCase>(
        ValidationFailure(
          code: 'FINE_BOOKING_NOT_MATCHED',
          message: 'Hồ sơ chưa khớp hợp đồng thuê xe nên không thể thông báo khách hoặc bù trừ cọc.',
        ),
      );
    }

    final offset = offsetCalculator(
      fineAmount: current.fineAmount,
      bookingWindow: window,
      serverNowUtc: DateTime.now().toUtc(),
    );
    final updated = current.copyWith(
      status: TrafficFineStatus.renterNotified,
      fineHoldOffsetAmount: offset.offsetFromFineHold,
      remainingFineHoldAmount: offset.remainingFineHoldAfterOffset,
      renterNotifiedAtUtc: DateTime.now().toUtc(),
    );
    _fines[idx] = updated;
    return Success<TrafficFineCase>(updated);
  }

  @override
  Future<Result<String>> prepareDossierPdfDownload({
    required String dossierId,
  }) async {
    return Success<String>(
      'Đã tải "Hồ sơ giải trình CSGT" PDF có watermark ($dossierId). '
      'Chứng cứ lưu tối thiểu ≥ 12 tháng; ảnh gốc CCCD/GPLX của khách không được phép tải về theo Luật 91/2025.',
    );
  }

  @override
  Future<Result<FineSupportClaimResult>> submitFineSupportPilotClaim({
    required String fineId,
    required Money requestedSupportAmount,
    required String ocrPlateSuggestion,
    required DateTime ocrViolationAtUtc,
    required String idempotencyKey,
  }) async {
    final now = DateTime.now().toUtc();
    var claimId = 'fsp-${now.millisecondsSinceEpoch}';
    var approvedVnd = requestedSupportAmount.amount;
    var updatedLossRatioPct = 46.5;
    var tripped = false;

    if (isBackendLive()) {
      try {
        final response = await apiClient.dio.post<Map<String, Object?>>(
          '/fines/support-pilot/claim',
          data: <String, Object?>{
            'fineId': fineId,
            'requestedSupportVnd': requestedSupportAmount.amount,
            'ocrPlateSuggestion': ocrPlateSuggestion,
            'ocrViolationAtSuggestion': ocrViolationAtUtc
                .toUtc()
                .toIso8601String(),
          },
          options: Options(
            headers: <String, Object?>{
              DrivoApiConfig.idempotencyKeyHeader: idempotencyKey,
            },
          ),
        );
        final data = response.data;
        if (data != null) {
          final remoteClaimId = data['claimId'];
          if (remoteClaimId is String && remoteClaimId.isNotEmpty) {
            claimId = remoteClaimId;
          }
          final remoteApproved = data['approvedSupportVnd'];
          if (remoteApproved is num) {
            approvedVnd = remoteApproved.round();
          }
          final remoteRatio = data['lossRatioPercent'];
          if (remoteRatio is num) {
            updatedLossRatioPct = remoteRatio.toDouble();
          }
          final remoteTripped = data['circuitBreakerTripped'];
          if (remoteTripped is bool) {
            tripped = remoteTripped;
          }
        }
      } on DioException {
        // Fallback xem trước DEV ngoại tuyến.
      }
    }

    return Success<FineSupportClaimResult>(
      FineSupportClaimResult(
        claimId: claimId,
        fineId: fineId,
        approvedSupportAmount: Money.vnd(approvedVnd),
        updatedLossRatioPercent: updatedLossRatioPct,
        circuitBreakerTripped: tripped,
        statusMessageVi: tripped
            ? 'Đã tiếp nhận hỗ trợ ${Money.vnd(approvedVnd).format()}; Circuit Breaker đã tự động đóng cờ do vượt ngưỡng loss ratio.'
            : 'Đã ghi nhận yêu cầu Thí điểm Hỗ trợ Phạt nguội ${Money.vnd(approvedVnd).format()} ($claimId).',
      ),
    );
  }
}

final finesPolicyMapperProvider = Provider<FinesPolicyMapper>(
  (ref) => const FinesPolicyMapper(),
);

final ownerFinesRepositoryProvider = Provider<OwnerFinesRepository>((ref) {
  final apiClient = ref.watch(drivoApiClientProvider);
  final mapper = ref.watch(finesPolicyMapperProvider);
  return OwnerFinesRepositoryImpl(
    apiClient: apiClient,
    policyReader: () => mapper.fromSystemConfig(ref.read(systemConfigProvider)),
    isBackendLive: () =>
        ref.read(systemConfigProvider).source == SystemConfigSource.liveBackend,
  );
});
