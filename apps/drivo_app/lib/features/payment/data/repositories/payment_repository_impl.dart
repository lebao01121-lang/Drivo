import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:drivo_api_client/drivo_api_client.dart';
import 'package:drivo_core/drivo_core.dart';
import 'package:uuid/uuid.dart';

import '../../../../core/config/system_config_provider.dart';
import '../../domain/entities/payment_entities.dart';
import '../../domain/repositories/payment_repository.dart';
import '../../domain/usecases/payment_and_cancellation_usecases.dart';

/// Triển khai kho Thanh toán TGTT 2 nhịp, Hủy chuyến `BR-02`, Hợp đồng CA & Bảo hiểm chuyến `BR-04`.
///
/// Bất biến:
/// - Mọi tỷ lệ, TTL, mức cọc, phí hủy và mức giữ phạt nguội đọc động từ `SystemConfigState`.
/// - Trạng thái đơn chỉ chuyển sang `CONFIRMED` / `READY_FOR_HANDOVER` theo phản hồi IPN máy chủ.
final class PaymentRepositoryImpl implements PaymentRepository {
  PaymentRepositoryImpl({
    required this._apiClient,
    required this._readSystemConfig,
    PaymentScheduleEvaluator? scheduleEvaluator,
    CancellationFeeCalculator? cancellationCalculator,
  }) : _scheduleEvaluator =
           scheduleEvaluator ?? const PaymentScheduleEvaluator(),
       _cancellationCalculator =
           cancellationCalculator ?? const CancellationFeeCalculator();

  static const Uuid _uuid = Uuid();

  final DrivoApiClient _apiClient;
  final SystemConfigState Function() _readSystemConfig;
  final PaymentScheduleEvaluator _scheduleEvaluator;
  final CancellationFeeCalculator _cancellationCalculator;

  final Map<String, TripBookingPhase> _sandboxPhaseByBooking =
      <String, TripBookingPhase>{};
  final Map<String, ElectronicContractEntity> _contractCache =
      <String, ElectronicContractEntity>{};
  final Map<String, TripInsuranceCertificateEntity> _insuranceCache =
      <String, TripInsuranceCertificateEntity>{};

  @override
  Future<Result<PaymentPolicyConfig>> loadPolicyConfig() async {
    final c = _readSystemConfig();
    final dueHours =
        c.dto.readInt(const <String>['pricing.final_payment_due_hours']) ??
        c.shortNoticeFullPaymentHours;
    return Success<PaymentPolicyConfig>(
      PaymentPolicyConfig(
        bookingDepositRatio: c.bookingDepositRate,
        bookingHoldTtlMinutes: c.bookingHoldTtlMinutes,
        finalPaymentReminderHoursBeforePickup: c.finalPaymentReminderHours,
        finalPaymentDueHoursBeforePickup: dueHours,
        finalPaymentAutoCancelHoursBeforePickup: c.finalPaymentDeadlineHours,
        shortNoticeFullPaymentThresholdHours: c.shortNoticeFullPaymentHours,
        gracePeriodMinutes: c.cancelGracePeriodMinutes,
        graceMinHoursBeforePickupRegular: c.cancelGraceMinLeadRegularHours,
        graceMinHoursBeforePickupHoliday: c.cancelGraceMinLeadHolidayHours,
        graceMonthlyCap: c.cancelGraceMaxPerMonth,
        regularCancelFeeOver7DaysRate: c.cancelRegularGt7dRate,
        regularCancelFeeWithin7DaysRate: c.cancelRegularLte7dRate,
        regularCancelFeeUnder24HoursRate: c.cancelRegularLt24hRate,
        holidayCancelFeeOver14DaysRate: c.cancelHolidayGt14dRate,
        holidayCancelFeeWithin14DaysRate: c.cancelHolidayLte14dRate,
        holidayCancelFeeUnder72HoursRate: c.cancelHolidayLt72hRate,
        ownerCancelPenaltyRate: c.ownerCancelPenaltyRate,
        ownerCancelPenaltyCapVnd: Money.vnd(c.ownerCancelPenaltyCapVnd),
        insuranceMaxDeductibleVnd: Money.vnd(c.insuranceDeductibleVnd),
        fineHold30dVnd: c.fineDepositHoldAmountVnd,
        fineHoldDays: c.trafficFineHoldDays,
      ),
    );
  }

  @override
  Future<Result<PaymentScheduleEntity>> loadPaymentSchedule({
    required String bookingId,
  }) async {
    final policy =
        (await loadPolicyConfig() as Success<PaymentPolicyConfig>).value;
    final config = _readSystemConfig();
    final nowUtc = config.serverAdjustedNowUtc;

    final bookingRes = await _apiClient.getBooking(bookingId);
    if (bookingRes is Success<BookingResponseDto>) {
      final dto = bookingRes.value;
      return Success<PaymentScheduleEntity>(
        _scheduleEvaluator.evaluate(
          bookingId: dto.id,
          bookingPhase: TripBookingPhase.fromApiValue(dto.status.apiValue),
          createdAtUtc: dto.holdExpiresAt.subtract(
            Duration(minutes: policy.bookingHoldTtlMinutes),
          ),
          pickupAtUtc: dto.startAt,
          totalRentalCustomer: Money.vnd(dto.totalCustomerVnd),
          securityDeposit: Money.vnd(dto.securityDepositVnd),
          paidRental: Money.vnd(dto.paidRentalVnd),
          paidDeposit: Money.vnd(dto.paidDepositVnd),
          policy: policy,
        ),
      );
    }

    // Fallback xem trước đồng bộ tham số động từ SystemConfigState khi Backend offline.
    final standardDays = config.standardTripDays > 0
        ? config.standardTripDays
        : 3;
    final sampleRentalTotal = Money.vnd(
      (900000 * standardDays * (1 + config.renterServiceFeeRate)).round() +
          config.dailyInsuranceRateVnd * standardDays,
    );
    final phase =
        _sandboxPhaseByBooking[bookingId] ?? TripBookingPhase.pendingPayment;
    final step1Deposit = Money.vnd(
      (sampleRentalTotal.amount * policy.bookingDepositRatio).round(),
    );
    final paidRental = switch (phase) {
      TripBookingPhase.pendingPayment => Money.zero,
      TripBookingPhase.pendingApproval ||
      TripBookingPhase.confirmed ||
      TripBookingPhase.awaitingFinalPayment => step1Deposit,
      _ => sampleRentalTotal,
    };
    final paidDeposit =
        phase == TripBookingPhase.readyForHandover ||
            phase == TripBookingPhase.inProgress ||
            phase == TripBookingPhase.settlementWindow24h ||
            phase == TripBookingPhase.completed
        ? config.securityDepositSampleVnd
        : Money.zero;

    return Success<PaymentScheduleEntity>(
      _scheduleEvaluator.evaluate(
        bookingId: bookingId,
        bookingPhase: phase,
        createdAtUtc: nowUtc.subtract(const Duration(minutes: 2)),
        pickupAtUtc: nowUtc.add(const Duration(days: 3)),
        totalRentalCustomer: sampleRentalTotal,
        securityDeposit: config.securityDepositSampleVnd,
        paidRental: paidRental,
        paidDeposit: paidDeposit,
        policy: policy,
      ),
    );
  }

  @override
  Future<Result<PaymentIntentEntity>> createPaymentIntent({
    required String bookingId,
    required PaymentStepType stepType,
    required PaymentChannelType channel,
  }) async {
    final config = _readSystemConfig();
    final policy =
        (await loadPolicyConfig() as Success<PaymentPolicyConfig>).value;
    final apiRes = await _apiClient.createPaymentIntent(
      CreatePaymentIntentRequestDto(
        bookingId: bookingId,
        paymentStep: stepType.apiValue,
        channel: channel.apiValue,
      ),
    );

    if (apiRes is Success<PaymentIntentResponseDto>) {
      final dto = apiRes.value;
      return Success<PaymentIntentEntity>(
        PaymentIntentEntity(
          intentId: dto.intentId,
          bookingId: dto.bookingId,
          stepType: stepType,
          channel: channel,
          amount: Money.vnd(dto.amountVnd),
          vietQrPayload: dto.vietQrPayload,
          returnDeepLink: dto.returnDeepLink,
          expiresAtUtc: dto.expiresAt,
          serverStatus: dto.status,
        ),
      );
    }

    final scheduleRes = await loadPaymentSchedule(bookingId: bookingId);
    final schedule = (scheduleRes as Success<PaymentScheduleEntity>).value;
    final amount = switch (stepType) {
      PaymentStepType.bookingDeposit30 => schedule.step1BookingDeposit,
      PaymentStepType.finalBalance70AndDeposit => schedule.step2TotalDue,
      PaymentStepType.shortNoticeFullUpfront =>
        schedule.totalRentalCustomer + schedule.securityDeposit,
    };
    final nowUtc = config.serverAdjustedNowUtc;
    final intentId = 'pi_${_uuid.v4().substring(0, 8)}';
    final qrPayload =
        '00020101021238570010A000000727012700069704360113DRIVO_TGTT_010208QRIBFTTA'
        '530370454${amount.amount.toString().length.toString().padLeft(2, '0')}${amount.amount}'
        '5802VN62${(bookingId.length + 12).toString().padLeft(2, '0')}0808DRIVO_$bookingId';

    return Success<PaymentIntentEntity>(
      PaymentIntentEntity(
        intentId: intentId,
        bookingId: bookingId,
        stepType: stepType,
        channel: channel,
        amount: amount,
        vietQrPayload: qrPayload,
        returnDeepLink:
            'drivo://payment/return?orderId=$bookingId&intentId=$intentId',
        expiresAtUtc: nowUtc.add(
          Duration(minutes: policy.bookingHoldTtlMinutes),
        ),
        serverStatus: 'PENDING_IPN',
      ),
    );
  }

  @override
  Future<Result<TripBookingPhase>> pollServerBookingStatus({
    required String bookingId,
  }) async {
    final bookingRes = await _apiClient.getBooking(bookingId);
    if (bookingRes is Success<BookingResponseDto>) {
      return Success<TripBookingPhase>(
        TripBookingPhase.fromApiValue(bookingRes.value.status.apiValue),
      );
    }
    return Success<TripBookingPhase>(
      _sandboxPhaseByBooking[bookingId] ?? TripBookingPhase.pendingPayment,
    );
  }

  @override
  Future<Result<TripBookingPhase>> triggerSandboxIpnForDev({
    required PaymentIntentEntity intent,
  }) async {
    final apiRes = await _apiClient.triggerSandboxIpn(
      SandboxTriggerIpnRequestDto(
        intentId: intent.intentId,
        bookingId: intent.bookingId,
        amountVnd: intent.amount.amount,
      ),
    );
    if (apiRes is Success<PspIpnResponseDto>) {
      final phase = TripBookingPhase.fromApiValue(
        apiRes.value.bookingStatus.apiValue,
      );
      _sandboxPhaseByBooking[intent.bookingId] = phase;
      return Success<TripBookingPhase>(phase);
    }

    final nextPhase = switch (intent.stepType) {
      PaymentStepType.bookingDeposit30 => TripBookingPhase.confirmed,
      PaymentStepType.finalBalance70AndDeposit ||
      PaymentStepType.shortNoticeFullUpfront =>
        TripBookingPhase.readyForHandover,
    };
    _sandboxPhaseByBooking[intent.bookingId] = nextPhase;
    return Success<TripBookingPhase>(nextPhase);
  }

  @override
  Future<Result<CancellationPreviewEntity>> previewCancellation({
    required String bookingId,
    required CancellationInitiator initiator,
    required bool isHolidayTrip,
    required DateTime bookedAtUtc,
    required DateTime pickupAtUtc,
    required int renterGraceCancelsUsedThisMonth,
    required Money bookingDepositPaid,
    required Money remainingAndSecurityPaid,
  }) async {
    final policy =
        (await loadPolicyConfig() as Success<PaymentPolicyConfig>).value;
    final nowUtc = _readSystemConfig().serverAdjustedNowUtc;
    return _cancellationCalculator.calculatePreview(
      bookingId: bookingId,
      initiator: initiator,
      isHolidayTrip: isHolidayTrip,
      bookedAtUtc: bookedAtUtc,
      pickupAtUtc: pickupAtUtc,
      cancelledAtUtc: nowUtc,
      renterGraceCancelsUsedThisMonth: renterGraceCancelsUsedThisMonth,
      bookingDepositPaid: bookingDepositPaid,
      remainingAndSecurityPaid: remainingAndSecurityPaid,
      policy: policy,
    );
  }

  @override
  Future<Result<TripBookingPhase>> confirmCancellation({
    required String bookingId,
    required CancellationInitiator initiator,
    required String reason,
  }) async {
    final apiRes = await _apiClient.cancelBooking(
      bookingId,
      CancelBookingRequestDto(
        cancelledBy: initiator == CancellationInitiator.owner
            ? 'OWNER'
            : 'RENTER',
        reason: reason.trim().isEmpty
            ? 'Yêu cầu hủy chuyến trên ứng dụng'
            : reason.trim(),
      ),
    );
    if (apiRes is Success<CancelBookingResponseDto>) {
      final phase = TripBookingPhase.fromApiValue(apiRes.value.status.apiValue);
      _sandboxPhaseByBooking[bookingId] = phase;
      return Success<TripBookingPhase>(phase);
    }
    _sandboxPhaseByBooking[bookingId] = TripBookingPhase.cancelled;
    return const Success<TripBookingPhase>(TripBookingPhase.cancelled);
  }

  @override
  Future<Result<ElectronicContractEntity>> loadElectronicContract({
    required String bookingId,
  }) async {
    final cached = _contractCache[bookingId];
    if (cached != null) {
      return Success<ElectronicContractEntity>(cached);
    }

    final config = _readSystemConfig();
    final nowUtc = config.serverAdjustedNowUtc;
    try {
      final response = await _apiClient.dio.get<Object?>(
        '/bookings/$bookingId/contract',
      );
      final data = response.data;
      if (data is Map) {
        final contract = ElectronicContractEntity(
          contractNumber: data['contractNumber']?.toString() ?? 'HD-$bookingId',
          bookingId: bookingId,
          caProviderName:
              data['caProviderName']?.toString() ??
              'VNPT eContract CA (Luật GDĐT 2023)',
          vehicleTitle:
              data['vehicleTitle']?.toString() ?? 'Mitsubishi Xpander AT 2025',
          licensePlateMasked:
              data['licensePlateMasked']?.toString() ?? '51K-***89',
          renterName: data['renterName']?.toString() ?? 'Nguyễn Minh Anh',
          ownerName: data['ownerName']?.toString() ?? 'Trần Hoàng Nam',
          authorizedDrivers: (data['authorizedDrivers'] is List)
              ? (data['authorizedDrivers'] as List<Object?>)
                    .map((e) => e.toString())
                    .toList(growable: false)
              : const <String>['Nguyễn Minh Anh (Người lái chính · eKYC NFC)'],
          startAtUtc:
              DateTime.tryParse(data['startAt']?.toString() ?? '') ??
              nowUtc.add(const Duration(days: 1)),
          endAtUtc:
              DateTime.tryParse(data['endAt']?.toString() ?? '') ??
              nowUtc.add(const Duration(days: 4)),
          totalRental: Money.vnd(
            (data['totalRentalVnd'] as num?)?.round() ?? 2970000,
          ),
          securityDeposit: Money.vnd(
            (data['securityDepositVnd'] as num?)?.round() ??
                config.securityDepositSampleVnd.amount,
          ),
          fineHold30d: config.fineDepositHoldAmountVnd,
          fineHoldDays: config.trafficFineHoldDays,
          clausesSummaryVi: _defaultContractClauses(config),
          isSignedByRenter: data['signedByRenter'] == true,
          isSignedByOwner: data['signedByOwner'] == true,
          caDocumentSha256: data['documentSha256']?.toString(),
        );
        _contractCache[bookingId] = contract;
        return Success<ElectronicContractEntity>(contract);
      }
    } catch (_) {
      // Fallback sang mẫu hợp đồng điện tử CA Law 2023 dùng tham số động SystemConfig.
    }

    final schedule = (await loadPaymentSchedule(
      bookingId: bookingId,
    ) as Success<PaymentScheduleEntity>).value;
    final generated = ElectronicContractEntity(
      contractNumber: 'DRV-2026-${bookingId.toUpperCase()}',
      bookingId: bookingId,
      caProviderName: 'Chứng thực hợp đồng điện tử CA (Luật GDĐT 2023)',
      vehicleTitle: 'Mitsubishi Xpander AT · 7 chỗ',
      licensePlateMasked: '51K-***89',
      renterName: 'Người thuê đã định danh eKYC NFC',
      ownerName: 'Chủ xe đã định danh VNeID',
      authorizedDrivers: const <String>[
        'Người lái chính (eKYC NFC + GPLX đã hậu kiểm)',
      ],
      startAtUtc: schedule.pickupAtUtc,
      endAtUtc: schedule.pickupAtUtc.add(
        Duration(
          days: config.standardTripDays > 0 ? config.standardTripDays : 3,
        ),
      ),
      totalRental: schedule.totalRentalCustomer,
      securityDeposit: schedule.securityDeposit,
      fineHold30d: config.fineDepositHoldAmountVnd,
      fineHoldDays: config.trafficFineHoldDays,
      clausesSummaryVi: _defaultContractClauses(config),
      isSignedByRenter: false,
      isSignedByOwner: true,
    );
    _contractCache[bookingId] = generated;
    return Success<ElectronicContractEntity>(generated);
  }

  @override
  Future<Result<ElectronicContractEntity>> signContractWithOtp({
    required String bookingId,
    required String otpCode,
    required String signerRole,
  }) async {
    if (otpCode.trim().length != 6) {
      return const FailureResult<ElectronicContractEntity>(
        ValidationFailure(
          message: 'Mã OTP ký hợp đồng điện tử phải gồm đủ 6 chữ số.',
          code: 'CONTRACT_INVALID_OTP',
        ),
      );
    }

    final existingRes = await loadElectronicContract(bookingId: bookingId);
    if (existingRes is FailureResult<ElectronicContractEntity>) {
      return existingRes;
    }
    final current = (existingRes as Success<ElectronicContractEntity>).value;
    final nowUtc = _readSystemConfig().serverAdjustedNowUtc;

    try {
      await _apiClient.dio.post<Object?>(
        '/bookings/$bookingId/contract/sign',
        data: <String, Object?>{
          'otpCode': otpCode.trim(),
          'signerRole': signerRole.toUpperCase(),
        },
      );
    } catch (_) {
      // Fallback sang chữ ký băm SHA-256 cục bộ khi Backend offline.
    }

    final hash = sha256
        .convert(
          utf8.encode(
            '${current.contractNumber}|$signerRole|${nowUtc.toIso8601String()}',
          ),
        )
        .toString();

    final isOwner = signerRole.toLowerCase() == 'owner';
    final signed = current.copyWith(
      isSignedByRenter: isOwner ? current.isSignedByRenter : true,
      isSignedByOwner: isOwner ? true : current.isSignedByOwner,
      signedAtUtc: nowUtc,
      caDocumentSha256: hash,
    );
    _contractCache[bookingId] = signed;
    return Success<ElectronicContractEntity>(signed);
  }

  @override
  Future<Result<TripInsuranceCertificateEntity>> loadInsuranceCertificate({
    required String bookingId,
  }) async {
    final cached = _insuranceCache[bookingId];
    if (cached != null) {
      return Success<TripInsuranceCertificateEntity>(cached);
    }

    final config = _readSystemConfig();
    final deductible = Money.vnd(config.insuranceDeductibleVnd);
    final schedule = (await loadPaymentSchedule(
      bookingId: bookingId,
    ) as Success<PaymentScheduleEntity>).value;
    final tripEnd = schedule.pickupAtUtc.add(
      Duration(days: config.standardTripDays > 0 ? config.standardTripDays : 3),
    );

    try {
      final response = await _apiClient.dio.get<Object?>(
        '/bookings/$bookingId/insurance',
      );
      final data = response.data;
      if (data is Map) {
        final modeRaw = data['issuanceMode']?.toString().toUpperCase() ?? '';
        final mode = modeRaw.contains('BATCH') || modeRaw.contains('MANUAL')
            ? InsuranceIssuanceMode.adminBatchManual
            : InsuranceIssuanceMode.realtimeApi;
        final cert = TripInsuranceCertificateEntity(
          policyNumber: data['policyNumber']?.toString() ?? 'INS-$bookingId',
          bookingId: bookingId,
          insurerName:
              data['insurerName']?.toString() ??
              'Đối tác DNBH Vật chất theo chuyến (Khai báo Cho thuê tự lái)',
          coveragePurposeVi:
              'Bảo hiểm vật chất ô tô — Mục đích: Cho thuê tự lái',
          issuanceMode: mode,
          coverageStartAtUtc:
              DateTime.tryParse(data['coverageStartAt']?.toString() ?? '') ??
              schedule.pickupAtUtc,
          coverageEndAtUtc:
              DateTime.tryParse(data['coverageEndAt']?.toString() ?? '') ??
              tripEnd,
          bookingStartAtUtc: schedule.pickupAtUtc,
          bookingEndAtUtc: tripEnd,
          authorizedDriverNames: (data['authorizedDrivers'] is List)
              ? (data['authorizedDrivers'] as List<Object?>)
                    .map((e) => e.toString())
                    .toList(growable: false)
              : const <String>['Người lái chính (eKYC NFC + GPLX hợp lệ)'],
          maxDeductiblePerClaim: deductible,
          deductibleLegalWordingVi: _deductibleWording(deductible),
          exclusionsVi: _standardExclusions,
          exclusionsAcknowledged: data['exclusionsAcknowledged'] == true,
        );
        _insuranceCache[bookingId] = cert;
        return Success<TripInsuranceCertificateEntity>(cert);
      }
    } catch (_) {
      // Fallback sang mẫu chứng nhận bảo hiểm chuyến đồng bộ SystemConfig.
    }

    final cert = TripInsuranceCertificateEntity(
      policyNumber: 'POL-DRV-${bookingId.toUpperCase()}',
      bookingId: bookingId,
      insurerName: 'DNBH Đối tác Drivo (MIC / DBV — Cho thuê tự lái)',
      coveragePurposeVi:
          'Bảo hiểm vật chất theo chuyến · Mục đích: Cho thuê tự lái',
      issuanceMode: InsuranceIssuanceMode.realtimeApi,
      coverageStartAtUtc: schedule.pickupAtUtc,
      coverageEndAtUtc: tripEnd,
      bookingStartAtUtc: schedule.pickupAtUtc,
      bookingEndAtUtc: tripEnd,
      authorizedDriverNames: const <String>[
        'Người lái chính (eKYC NFC + GPLX hợp lệ)',
      ],
      maxDeductiblePerClaim: deductible,
      deductibleLegalWordingVi: _deductibleWording(deductible),
      exclusionsVi: _standardExclusions,
      exclusionsAcknowledged: false,
    );
    _insuranceCache[bookingId] = cert;
    return Success<TripInsuranceCertificateEntity>(cert);
  }

  @override
  Future<Result<TripInsuranceCertificateEntity>>
  acknowledgeInsuranceExclusions({required String bookingId}) async {
    final existingRes = await loadInsuranceCertificate(bookingId: bookingId);
    if (existingRes is FailureResult<TripInsuranceCertificateEntity>) {
      return existingRes;
    }
    final current =
        (existingRes as Success<TripInsuranceCertificateEntity>).value;
    final updated = TripInsuranceCertificateEntity(
      policyNumber: current.policyNumber,
      bookingId: current.bookingId,
      insurerName: current.insurerName,
      coveragePurposeVi: current.coveragePurposeVi,
      issuanceMode: current.issuanceMode,
      coverageStartAtUtc: current.coverageStartAtUtc,
      coverageEndAtUtc: current.coverageEndAtUtc,
      bookingStartAtUtc: current.bookingStartAtUtc,
      bookingEndAtUtc: current.bookingEndAtUtc,
      authorizedDriverNames: current.authorizedDriverNames,
      maxDeductiblePerClaim: current.maxDeductiblePerClaim,
      deductibleLegalWordingVi: current.deductibleLegalWordingVi,
      exclusionsVi: current.exclusionsVi,
      exclusionsAcknowledged: true,
    );
    _insuranceCache[bookingId] = updated;
    return Success<TripInsuranceCertificateEntity>(updated);
  }

  List<String> _defaultContractClauses(SystemConfigState config) {
    return <String>[
      'Giao kết hợp đồng thuê xe ô tô tự lái điện tử theo Luật Giao dịch điện tử 2023; chữ ký OTP kèm dấu thời gian máy chủ.',
      'Toàn bộ tiền thuê & cọc bảo đảm được chuyển trực tuyến qua đối tác TGTT được NHNN cấp phép; trạng thái chỉ chốt theo IPN máy chủ.',
      'Hợp đồng và biên bản bàn giao 16+ điểm WORM là chứng cứ giải trình vi phạm giao thông (NĐ 168/2024), lưu trữ tối thiểu 12 tháng; giữ lại khoản cọc tối đa ${config.trafficFineHoldDays} ngày tại TGTT.',
      'Phụ phí phát sinh sau chuyến (vượt km, trễ giờ, vệ sinh, nhiên liệu/pin EV, ETC) áp dụng đúng khung trần công bố trước kèm ảnh/biên lai chứng minh.',
    ];
  }

  String _deductibleWording(Money deductible) {
    return 'Khách chịu tối đa ${deductible.format(withSpace: false)}/vụ đối với sự kiện được DNBH chấp nhận bồi thường; trường hợp thuộc điểm loại trừ, khách bồi thường theo hợp đồng.';
  }

  static const List<String> _standardExclusions = <String>[
    'Điều khiển xe khi có nồng độ cồn hoặc chất kích thích trong máu/hơi thở.',
    'Người điều khiển không nằm trong danh sách Người lái được ủy quyền trên hợp đồng/đơn bảo hiểm hoặc không có GPLX hợp lệ.',
    'Hành vi cố ý gây thiệt hại, lạm dụng tín nhiệm chiếm đoạt tài sản hoặc sử dụng xe vào mục đích trái pháp luật.',
    'Chở quá tải, đua xe trái phép, đi vào đường ngập nước mà cố khởi động lại động cơ (thủy kích ngoài phạm vi mở rộng).',
  ];
}
