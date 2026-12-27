import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:drivo_api_client/drivo_api_client.dart';
import 'package:drivo_app/app/env/app_env.dart';
import 'package:drivo_app/core/config/feature_flags_provider.dart';
import 'package:drivo_app/core/network/api_client_provider.dart';
import 'package:drivo_app/core/ocr/dashboard_ocr_engine.dart';
import 'package:drivo_app/core/security/security_guard.dart';
import 'package:drivo_app/features/growth/application/growth_notifier.dart';
import 'package:drivo_app/features/growth/domain/growth_entities.dart';
import 'package:drivo_app/features/growth/presentation/growth_hub_screen.dart';
import 'package:drivo_app/features/key_access/application/key_access_notifier.dart';
import 'package:drivo_app/features/key_access/data/key_access_repository_impl.dart';
import 'package:drivo_app/features/key_access/presentation/dev_ble_spike_tab.dart';
import 'package:drivo_app/features/key_access/presentation/tier1_keybox_screen.dart';
import 'package:drivo_app/features/renter/booking/application/booking_notifier.dart';
import 'package:drivo_app/features/renter/booking/domain/booking_creation_entities.dart';
import 'package:drivo_app/features/renter/discovery/application/discovery_notifier.dart';
import 'package:drivo_app/features/renter/discovery/domain/discovery_entities.dart';
import 'package:drivo_app/features/renter/guarantee/application/guarantee_notifier.dart';
import 'package:drivo_app/features/renter/guarantee/data/guarantee_repository_impl.dart';
import 'package:drivo_app/features/renter/guarantee/domain/guarantee_entities.dart';
import 'package:drivo_app/features/renter/guarantee/presentation/guarantee_checkout_screen.dart';
import 'package:drivo_app/features/trust/application/trust_notifier.dart';
import 'package:drivo_app/features/trust/domain/trust_entities.dart';
import 'package:drivo_app/features/trust/presentation/trust_profile_screen.dart';
import 'package:drivo_design_system/drivo_design_system.dart';
import 'package:drivo_key_access/drivo_key_access.dart';
import 'package:drivo_l10n/drivo_l10n.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

final class _OfflineTestAdapter implements HttpClientAdapter {
  const _OfflineTestAdapter();

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    throw DioException.connectionError(
      requestOptions: options,
      reason: 'Offline deterministic test adapter',
    );
  }

  @override
  void close({bool force = false}) {}
}

DrivoApiClient _offlineApiClient() {
  final dio = Dio(BaseOptions(baseUrl: 'https://offline.drivo.test/v1'))
    ..httpClientAdapter = const _OfflineTestAdapter();
  return DrivoApiClient(
    config: const DrivoApiConfig(baseUrl: 'https://offline.drivo.test/v1'),
    dio: dio,
  );
}

final class _FakeDrivoKeyAccess extends DrivoKeyAccess {
  @override
  Future<KeyboxPinSessionResult> prepareKeyboxPinSession(
    KeyboxPinSessionRequest request,
  ) async {
    return KeyboxPinSessionResult(
      active: true,
      bookingId: request.bookingId,
      keyboxSerial: request.keyboxSerial,
      maskedPinPreview: '•••916',
      remainingSeconds: 900,
      inMemoryOnly: true,
      requiresFlagSecure: true,
    );
  }

  @override
  Future<void> clearKeyboxSession() async {}

  @override
  Future<HardwareKeyPairResult> generateHardwareKeyPair(String keyAlias) async {
    return HardwareKeyPairResult(
      success: true,
      keyAlias: keyAlias,
      algorithm: 'ECDSA_P256_SHA256',
      publicKeySpkiBase64: 'MFkwEwYHKoZIzj0CAQYIKoZIzj0DAQcDQgAE_TEST',
      backedByStrongBoxOrSecureEnclave: true,
      storageBackend: 'AndroidKeyStoreStrongBox',
    );
  }

  @override
  Future<BleHandshakeSpikeResult> runBleHandshakeSpike(
    BleHandshakeSpikeRequest request,
  ) async {
    return BleHandshakeSpikeResult(
      success: true,
      deviceId: request.deviceId,
      completedSteps: const <BleHandshakeStep>[
        BleHandshakeStep.advertise,
        BleHandshakeStep.connect,
        BleHandshakeStep.verifyOfflineToken,
        BleHandshakeStep.challengeResponse,
        BleHandshakeStep.unlockAck,
      ],
      handshakeLatencyMs: 96,
      challengeSignatureBase64: 'MEUCIQD_TEST_SIGNATURE_BASE64',
      bridgeEngineName: 'SandboxBleHandshakeSimulator',
      sandboxSimulated: true,
    );
  }
}

Widget _wrapTestApp(Widget child, {ProviderContainer? container}) {
  final app = MaterialApp(
    theme: DrivoTheme.forRole(DrivoUiRole.renter),
    locale: DrivoLocales.vi,
    supportedLocales: DrivoLocales.supported,
    localizationsDelegates: const <LocalizationsDelegate<dynamic>>[
      DrivoL10n.delegate,
      ...GlobalMaterialLocalizations.delegates,
    ],
    home: child,
  );
  if (container != null) {
    return UncontrolledProviderScope(container: container, child: app);
  }
  return ProviderScope(child: app);
}

void main() {
  const devEnv = AppEnv(
    environment: AppEnvironment.dev,
    appName: 'Drivo DEV',
    apiBaseUrl: 'https://api-dev.drivo.vn/v1',
    wsUrl: 'wss://ws-dev.drivo.vn/v1',
    mapStyleUrl: 'https://maps-dev.drivo.vn/style.json',
    supportHotline: '1900-0000-00',
    enableDebugBanner: false,
  );
  const prodEnv = AppEnv(
    environment: AppEnvironment.prod,
    appName: 'Drivo',
    apiBaseUrl: 'https://api.drivo.vn/v1',
    wsUrl: 'wss://ws.drivo.vn/v1',
    mapStyleUrl: 'https://maps.drivo.vn/style.json',
    supportHotline: '1900-0000-00',
    enableDebugBanner: false,
  );

  group(
    'Core V1.5 — 3-Wave Feature Flags, Circuit Breaker & Dashboard OCR',
    () {
      test('FineSupportCircuitBreakerState cảnh báo ở 70% và tự động ĐÓNG flag ngay khi lossRatio > 80%', () {
        final container = ProviderContainer();
        addTearDown(container.dispose);

        final controller = container.read(featureFlagsProvider.notifier);
        expect(
          container.read(featureFlagsProvider).isFineSupportPilotActive,
          isTrue,
        );
        expect(container.read(featureFlagsProvider).isTrustScoreLive, isFalse);

        // Ngưỡng cảnh báo 75%
        controller.updateFineSupportLossRatio(0.75);
        expect(
          container.read(featureFlagsProvider).fineSupportBreaker.isWarning,
          isTrue,
        );
        expect(
          container.read(featureFlagsProvider).isFineSupportPilotActive,
          isTrue,
        );

        // Vượt 80% -> Circuit Breaker tự động ĐÓNG flag ngay lập tức
        controller.updateFineSupportLossRatio(0.84);
        final afterTrip = container.read(featureFlagsProvider);
        expect(afterTrip.fineSupportBreaker.isClosed, isTrue);
        expect(afterTrip.isFineSupportPilotActive, isFalse);

        // Chuyển Trust Score sang LIVE_MODE
        controller.setTrustScoreRolloutMode(TrustScoreRolloutMode.liveMode);
        expect(container.read(featureFlagsProvider).isTrustScoreLive, isTrue);

        controller.setFlagOverride(
          DrivoFeatureFlagKeys.gate1HanoiExpansion,
          false,
        );
        expect(
          container.read(featureFlagsProvider).isHanoiExpansionEnabled,
          isFalse,
        );
      });

      test('OnDeviceDashboardOcrEngine bóc tách chính xác ODO, %SoC EV, Range km & Fuel %', () async {
        const engine = OnDeviceDashboardOcrEngine();
        final evReading = await engine.recognizeFromText(
          'ODO 25,480 km · SoC 78.5% · Range 330 km',
        );
        expect(evReading.hasAnySuggestion, isTrue);
        expect(evReading.suggestedOdoKm, 25480);
        expect(evReading.suggestedEvSocPercent, 78.5);
        expect(evReading.suggestedRangeKm, 330);
        expect(evReading.confidence, greaterThan(0.8));

        final gasReading = await engine.recognizeFromText(
          'Odometer: 18420 km · Nhiên liệu 65%',
        );
        expect(gasReading.suggestedOdoKm, 18420);
        expect(gasReading.suggestedFuelPercent, 65);

        final syntheticEv = await engine.recognizeFromImageBytes(
          Uint8List.fromList(<int>[10, 20, 30, 40]),
          isElectricVehicle: true,
        );
        expect(syntheticEv.suggestedEvSocPercent, isNotNull);
        expect(syntheticEv.suggestedRangeKm, isNotNull);

        final empty = await engine.recognizeFromText('');
        expect(empty.hasAnySuggestion, isFalse);
      });
    },
  );

  group('WS 1 — Guarantee (PCI SAQ-A Pre-auth, MIT, 4-Condition Zero-Deposit) & Trust Score', () {
    test('GuaranteePolicyUseCase chặn PAN/CVV (PCI SAQ-A), chặn Pre-auth > 7 ngày, chặn dùng giữ phạt nguội 30 ngày & kiểm tra 4 điều kiện Miễn cọc', () {
      const policy = GuaranteePolicyUseCase();

      // Chặn PAN/CVV
      expect(
        policy.validatePciSaqA(<String, Object?>{
          'cardNumber': '4111111111111111',
        }).isFailure,
        isTrue,
      );
      expect(
        policy.validatePciSaqA(<String, Object?>{
          'note': '4242 4242 4242 4242',
        }).isFailure,
        isTrue,
      );
      expect(
        policy.validatePciSaqA(<String, Object?>{
          'bookingId': 'bk_1',
          'mitConsentId': 'mit_01',
        }).isSuccess,
        isTrue,
      );

      // Chặn phạt nguội 30 ngày / vượt quá 7 ngày / thiếu MIT consent
      expect(
        policy
            .validatePreauthInitiation(
              tripDays: 3,
              maxHoldDays: 7,
              acceptedSeparateMitConsent: true,
              usedForTrafficFineHold: true,
            )
            .isFailure,
        isTrue,
      );
      expect(
        policy
            .validatePreauthInitiation(
              tripDays: 10,
              maxHoldDays: 7,
              acceptedSeparateMitConsent: true,
              usedForTrafficFineHold: false,
            )
            .isFailure,
        isTrue,
      );
      expect(
        policy
            .validatePreauthInitiation(
              tripDays: 3,
              maxHoldDays: 7,
              acceptedSeparateMitConsent: false,
              usedForTrafficFineHold: false,
            )
            .isFailure,
        isTrue,
      );

      // Đủ 4 điều kiện Miễn cọc -> zeroDepositEligible == true
      final eligible = policy.evaluateOptions(
        const GuaranteePolicyInput(
          baseDepositVnd: 15000000,
          preauthMinVnd: 3000000,
          preauthMaxVnd: 10000000,
          maxPreauthHoldDays: 7,
          tripDays: 3,
          trustTier: TrustTierLevel.tierS,
          tierDepositFactor: 0.30,
          isTrustScoreLiveMode: true,
          vehicleHasActiveGps: true,
          ownerZeroDepositOptIn: true,
        ),
      );
      expect(eligible.zeroDepositEligible, isTrue);
      expect(eligible.tgttDepositVnd, 0);

      // Thiếu LIVE_MODE -> không miễn cọc
      final shadow = policy.evaluateOptions(
        const GuaranteePolicyInput(
          baseDepositVnd: 15000000,
          preauthMinVnd: 3000000,
          preauthMaxVnd: 10000000,
          maxPreauthHoldDays: 7,
          tripDays: 3,
          trustTier: TrustTierLevel.tierS,
          tierDepositFactor: 0.30,
          isTrustScoreLiveMode: false,
          vehicleHasActiveGps: true,
          ownerZeroDepositOptIn: true,
        ),
      );
      expect(shadow.zeroDepositEligible, isFalse);
      expect(shadow.zeroDepositMissingReasons, isNotEmpty);
    });

    test('GuaranteeNotifier khởi tạo phiên Hosted 3DS2, chuyển AUTHORIZED_HOLD -> VOIDED_RELEASED và kiểm soát MIT', () async {
      final container = ProviderContainer(
        overrides: [
          guaranteeRepositoryProvider.overrideWithValue(
            GuaranteeRepositoryImpl(urlLauncher: (_) async => true),
          ),
        ],
      );
      addTearDown(container.dispose);

      final provider = guaranteeNotifierProvider('bk_preauth_1');
      final sub = container.listen(provider, (_, _) {});
      addTearDown(sub.close);

      final notifier = container.read(provider.notifier);
      notifier.selectMethod(GuaranteeMethod.cardPreauth);

      // Thiếu MIT consent -> từ chối
      expect(
        await notifier.initiateHosted3ds2Preauth(launchExternalBrowser: false),
        isFalse,
      );

      notifier.setAcceptedSeparateMitConsent(true);
      expect(await notifier.initiateHosted3ds2Preauth(), isTrue);
      expect(
        container.read(provider).session?.status,
        PreauthLifecycleStatus.hostedPending,
      );

      expect(
        await notifier.applyPreauthLifecycleEvent(
          PreauthLifecycleStatus.authorizedHold,
        ),
        isTrue,
      );
      expect(
        container.read(provider).session?.status,
        PreauthLifecycleStatus.authorizedHold,
      );

      expect(
        await notifier.applyPreauthLifecycleEvent(
          PreauthLifecycleStatus.captured,
          captureAmountVnd: 350000,
        ),
        isTrue,
      );
      expect(container.read(provider).session?.capturedAmountVnd, 350000);

      expect(
        await notifier.applyPreauthLifecycleEvent(
          PreauthLifecycleStatus.voidedReleased,
        ),
        isTrue,
      );
      expect(
        container.read(provider).session?.status,
        PreauthLifecycleStatus.voidedReleased,
      );

      // Đánh giá lại ngữ cảnh Hạng S LIVE_MODE
      container
          .read(featureFlagsProvider.notifier)
          .setTrustScoreRolloutMode(TrustScoreRolloutMode.liveMode);
      notifier.recalculateForContext(
        trustTier: TrustTierLevel.tierS,
        tripDays: 3,
        vehicleHasActiveGps: true,
        ownerZeroDepositOptIn: true,
      );
      expect(container.read(provider).options.zeroDepositEligible, isTrue);
      notifier.selectMethod(GuaranteeMethod.zeroDepositWaiver);
      expect(
        container.read(provider).selectedMethod,
        GuaranteeMethod.zeroDepositWaiver,
      );
    });

    test('TrustNotifier phân hạng minh bạch (không dùng dữ liệu ngoài) và gửi khiếu nại soát xét thủ công Luật 91/2025', () async {
      final container = ProviderContainer();
      addTearDown(container.dispose);

      final sub = container.listen(trustNotifierProvider, (_, _) {});
      addTearDown(sub.close);

      final state = container.read(trustNotifierProvider);
      expect(TrustProfileEntity.usesExternalCreditBureauData, isFalse);
      expect(state.profile.tierCode, 'A');
      expect(state.profile.criteria, hasLength(4));

      final notifier = container.read(trustNotifierProvider.notifier);
      // Lý do quá ngắn bị từ chối
      expect(await notifier.submitHumanReviewAppeal('ngắn'), isFalse);
      expect(container.read(trustNotifierProvider).errorMessage, isNotNull);

      // Lý do hợp lệ -> tạo phiếu soát xét thủ công
      expect(
        await notifier.submitHumanReviewAppeal(
          'Tôi đã hoàn tất 6 chuyến không tranh chấp, đề nghị kiểm tra lại hạng tín nhiệm.',
        ),
        isTrue,
      );
      expect(
        container.read(trustNotifierProvider).appealReceipt?.status,
        'HUMAN_REVIEW_QUEUED',
      );
    });
  });

  group('WS 2, 4, 6 — Growth (Multi-City, Voucher CM2/Anti-Fraud), Discovery EV & Booking V1.5', () {
    test('GrowthNotifier chuyển TP.HCM <-> Hà Nội theo Gate 1, chặn Anti-Fraud/CM2 Guard & áp mã hợp lệ', () async {
      final container = ProviderContainer();
      addTearDown(container.dispose);

      final sub = container.listen(growthNotifierProvider, (_, _) {});
      addTearDown(sub.close);

      final notifier = container.read(growthNotifierProvider.notifier);
      expect(
        container.read(growthNotifierProvider).activeCity,
        DrivoCityCode.sgn,
      );

      // Áp mã hợp lệ tại TP.HCM
      expect(await notifier.applyVoucherCode('DRIVO150K'), isTrue);
      expect(
        container.read(growthNotifierProvider).appliedVoucher?.discountVnd,
        150000,
      );

      // Anti-Fraud tự đặt chéo -> bị chặn
      expect(
        await notifier.applyVoucherCode('DRIVO150K', simulateSelfDealing: true),
        isFalse,
      );
      expect(
        container
            .read(growthNotifierProvider)
            .appliedVoucher
            ?.blockedByAntiFraud,
        isTrue,
      );

      // CM2 Guard âm biên -> bị chặn
      expect(
        await notifier.applyVoucherCode(
          'DRIVO150K',
          estimatedCmBeforePromoVnd: 50000,
        ),
        isFalse,
      );
      expect(
        container
            .read(growthNotifierProvider)
            .appliedVoucher
            ?.blockedByCm2Guard,
        isTrue,
      );

      // Chuyển sang Hà Nội khi Gate 1 đang mở
      notifier.switchCity(DrivoCityCode.han);
      expect(
        container.read(growthNotifierProvider).activeCity,
        DrivoCityCode.han,
      );
      expect(await notifier.applyVoucherCode('HANOI200K'), isTrue);
      expect(
        container
            .read(growthNotifierProvider)
            .repeatBenefit
            .computeFeeSavingVnd(1000000),
        greaterThan(0),
      );

      // Kiểm tra thêm các nhánh điều kiện Voucher (rỗng, không tồn tại, hết hạn, sai TP, thiếu ngày/giá trị, chỉ khách mới)
      const voucherUseCase = ApplyVoucherUseCase();
      final catalog = container.read(growthNotifierProvider).vouchers;
      expect(
        voucherUseCase
            .evaluate(
              rawCode: '   ',
              catalog: catalog,
              city: DrivoCityCode.sgn,
              rentalDays: 3,
              subtotalVnd: 2000000,
              estimatedContributionMarginBeforePromoVnd: 300000,
              isNewUser: false,
              antiFraudSelfDealingDetected: false,
            )
            .isFailure,
        isTrue,
      );
      expect(
        voucherUseCase
            .evaluate(
              rawCode: 'UNKNOWN999',
              catalog: catalog,
              city: DrivoCityCode.sgn,
              rentalDays: 3,
              subtotalVnd: 2000000,
              estimatedContributionMarginBeforePromoVnd: 300000,
              isNewUser: false,
              antiFraudSelfDealingDetected: false,
            )
            .isFailure,
        isTrue,
      );
      expect(
        voucherUseCase
            .evaluate(
              rawCode: 'HANOI200K',
              catalog: catalog,
              city: DrivoCityCode.sgn,
              rentalDays: 3,
              subtotalVnd: 2000000,
              estimatedContributionMarginBeforePromoVnd: 300000,
              isNewUser: false,
              antiFraudSelfDealingDetected: false,
            )
            .isFailure,
        isTrue,
      );
      expect(
        voucherUseCase
            .evaluate(
              rawCode: 'DRIVO150K',
              catalog: catalog,
              city: DrivoCityCode.sgn,
              rentalDays: 1,
              subtotalVnd: 2000000,
              estimatedContributionMarginBeforePromoVnd: 300000,
              isNewUser: false,
              antiFraudSelfDealingDetected: false,
            )
            .isFailure,
        isTrue,
      );
      expect(
        voucherUseCase
            .evaluate(
              rawCode: 'DRIVO150K',
              catalog: catalog,
              city: DrivoCityCode.sgn,
              rentalDays: 3,
              subtotalVnd: 500000,
              estimatedContributionMarginBeforePromoVnd: 300000,
              isNewUser: false,
              antiFraudSelfDealingDetected: false,
            )
            .isFailure,
        isTrue,
      );
      expect(
        voucherUseCase
            .evaluate(
              rawCode: 'WELCOME100K',
              catalog: catalog,
              city: DrivoCityCode.sgn,
              rentalDays: 2,
              subtotalVnd: 1500000,
              estimatedContributionMarginBeforePromoVnd: 300000,
              isNewUser: false,
              antiFraudSelfDealingDetected: false,
            )
            .isFailure,
        isTrue,
      );
      expect(
        voucherUseCase
            .evaluate(
              rawCode: 'DRIVO150K',
              catalog: catalog,
              city: DrivoCityCode.sgn,
              rentalDays: 3,
              subtotalVnd: 2000000,
              estimatedContributionMarginBeforePromoVnd: 300000,
              isNewUser: false,
              antiFraudSelfDealingDetected: false,
              nowUtc: DateTime.utc(2028, 1, 1),
            )
            .isFailure,
        isTrue,
      );
    });

    test('DiscoveryNotifier lọc Multi-City HAN & bộ lọc EV nâng cao (range, cổng sạc, pin kWh)', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);

      final sub = container.listen(discoveryNotifierProvider, (_, _) {});
      addTearDown(sub.close);

      final notifier = container.read(discoveryNotifierProvider.notifier);
      expect(
        container
            .read(discoveryNotifierProvider)
            .filteredVehicles
            .every((v) => v.cityCode == 'SGN'),
        isTrue,
      );

      // Lọc xe điện tại SGN theo tầm chạy >= 350km, cổng CCS2_DC_AC, pin >= 70 kWh
      notifier.updateFilter(
        container
            .read(discoveryNotifierProvider)
            .filter
            .copyWith(
              fuelType: VehicleFuelType.ev,
              minEvRangeKm: 350,
              chargingPort: 'CCS2_DC_AC',
              minBatteryKwh: 70,
            ),
      );
      final evSgn = container.read(discoveryNotifierProvider).filteredVehicles;
      expect(evSgn, hasLength(1));
      expect(evSgn.first.id, 'veh_hcmc_vf8_02');

      // Đổi sang Hà Nội
      notifier.switchCity(DrivoCityCode.han);
      final evHan = container.read(discoveryNotifierProvider).filteredVehicles;
      expect(evHan, hasLength(1));
      expect(evHan.first.cityCode, 'HAN');
      expect(evHan.first.id, 'veh_han_vf9_06');
    });

    test('BookingCreationNotifier hỗ trợ gói 12h (bãi nhân sự CM1>0), thuê tháng đơn giản, Voucher & Multi-car RtB <= 3 xe', () async {
      final container = ProviderContainer(
        overrides: [
          drivoApiClientProvider.overrideWithValue(_offlineApiClient()),
        ],
      );
      addTearDown(container.dispose);

      final provider = bookingCreationNotifierProvider('veh_hcmc_xpander_01');
      final sub = container.listen(provider, (_, _) {});
      addTearDown(sub.close);

      final notifier = container.read(provider.notifier);
      notifier.selectPackageType(RentalPackageType.package12hStaffedFleet);
      expect(
        container.read(provider).packageType,
        RentalPackageType.package12hStaffedFleet,
      );

      notifier.selectPackageType(RentalPackageType.monthlySimple);
      expect(
        container.read(provider).packageType,
        RentalPackageType.monthlySimple,
      );

      expect(await notifier.applyVoucher('DRIVO150K'), isTrue);
      expect(container.read(provider).voucherDiscountVnd, 150000);

      // Multi-car RtB <= 3 xe
      notifier.toggleBackupRtbVehicle('veh_hcmc_vf8_02');
      notifier.toggleBackupRtbVehicle('veh_hcmc_carnival_lux_04');
      expect(container.read(provider).multiCarRtbVehicleIds, hasLength(2));

      // Thử thêm xe thứ 4 -> bị chặn (tối đa 3 xe)
      notifier.toggleBackupRtbVehicle('veh_hcmc_accent_mt_03');
      expect(container.read(provider).errorMessage, isNotNull);
      expect(container.read(provider).multiCarRtbVehicleIds, hasLength(2));

      // Chặn gói 12h cho xe không phải bãi nhân sự (CM1 = 0)
      const v15Policy = BookingV15PolicyUseCase();
      expect(
        v15Policy
            .computePackageTotalVnd(
              packageType: RentalPackageType.package12hStaffedFleet,
              standardTripTotalVnd: 3000000,
              dailyAllInVnd: 1000000,
              isStaffedFleet: false,
              estimated12hCm1Vnd: 0,
              package12hRateFactor: 0.68,
              monthlyDiscountRate: 0.18,
            )
            .isFailure,
        isTrue,
      );
    });
  });

  group(
    'WS 5 & 6 — Tier-1 Smart Key-box PIN & Dev-only BLE Hardware Spike',
    () {
      test('Tier1KeyboxNotifier yêu cầu đủ 4 cổng bảo mật, lưu PIN RAM-only & Dev BLE Spike bị chặn tuyệt đối ở prod', () async {
        final devContainer = ProviderContainer(
          overrides: [
            appEnvProvider.overrideWithValue(devEnv),
            drivoApiClientProvider.overrideWithValue(_offlineApiClient()),
            keyAccessRepositoryProvider.overrideWithValue(
              KeyAccessRepositoryImpl(
                apiClient: _offlineApiClient(),
                biometricService: devContainerBiometricService(),
                keyAccessPlugin: _FakeDrivoKeyAccess(),
              ),
            ),
          ],
        );
        addTearDown(devContainer.dispose);

        final kbProvider = tier1KeyboxNotifierProvider('bk_kb_001');
        final kbSub = devContainer.listen(kbProvider, (_, _) {});
        addTearDown(kbSub.close);

        final kbNotifier = devContainer.read(kbProvider.notifier);
        // Chưa đủ cả 4 cổng -> bị chặn với thông báo rõ ràng
        kbNotifier.updateGateFlags(
          isFullPaymentConfirmed: false,
          isElectronicContractSigned: false,
          isCheckIn16PointsCompleted: false,
        );
        expect(
          devContainer.read(kbProvider).gateInput.missingConditionsVi,
          hasLength(4),
        );
        expect(await kbNotifier.authenticateAndRequestPin(), isFalse);
        expect(devContainer.read(kbProvider).pinSession, isNull);

        // Đủ cả 4 điều kiện -> cấp PIN 1 lần trong RAM
        kbNotifier.updateGateFlags(
          isFullPaymentConfirmed: true,
          isElectronicContractSigned: true,
          isCheckIn16PointsCompleted: true,
        );
        expect(await kbNotifier.authenticateAndRequestPin(), isTrue);
        final pinSession = devContainer.read(kbProvider).pinSession!;
        expect(pinSession.inMemoryOnly, isTrue);
        expect(pinSession.requiresFlagSecure, isTrue);
        expect(pinSession.oneTimePin, hasLength(6));
        expect(
          pinSession.remainingSecondsAt(pinSession.validFromUtc),
          greaterThan(0),
        );
        expect(
          pinSession.remainingSecondsAt(
            pinSession.validUntilUtc.add(const Duration(minutes: 5)),
          ),
          equals(0),
        );

        kbNotifier.togglePinReveal();
        expect(devContainer.read(kbProvider).pinRevealed, isFalse);
        await kbNotifier.clearPinFromMemory();
        expect(devContainer.read(kbProvider).pinSession, isNull);

        // Dev BLE Spike chạy thành công ở DEV
        final bleSub = devContainer.listen(
          devBleSpikeNotifierProvider,
          (_, _) {},
        );
        addTearDown(bleSub.close);
        expect(
          await devContainer
              .read(devBleSpikeNotifierProvider.notifier)
              .executeSpike(),
          isTrue,
        );
        final report = devContainer.read(devBleSpikeNotifierProvider).report!;
        expect(report.completedSteps, hasLength(5));
        expect(report.backedByStrongBoxOrSecureEnclave, isTrue);

        // Ở PROD: Dev BLE Spike bị chặn tuyệt đối
        final prodContainer = ProviderContainer(
          overrides: [
            appEnvProvider.overrideWithValue(prodEnv),
            drivoApiClientProvider.overrideWithValue(_offlineApiClient()),
          ],
        );
        addTearDown(prodContainer.dispose);
        final prodBleSub = prodContainer.listen(
          devBleSpikeNotifierProvider,
          (_, _) {},
        );
        addTearDown(prodBleSub.close);
        expect(
          await prodContainer
              .read(devBleSpikeNotifierProvider.notifier)
              .executeSpike(),
          isFalse,
        );
        expect(
          prodContainer.read(devBleSpikeNotifierProvider).errorMessage,
          contains('DEV'),
        );
      });

      testWidgets(
        'Widget smoke: GuaranteeCheckoutScreen, TrustProfileScreen, GrowthHubScreen, Tier1KeyboxScreen & DevBleSpikeTab dựng UI sạch không tràn',
        (tester) async {
          final container = ProviderContainer(
            overrides: [
              appEnvProvider.overrideWithValue(devEnv),
              drivoApiClientProvider.overrideWithValue(_offlineApiClient()),
              guaranteeRepositoryProvider.overrideWithValue(
                GuaranteeRepositoryImpl(urlLauncher: (_) async => true),
              ),
              keyAccessRepositoryProvider.overrideWithValue(
                KeyAccessRepositoryImpl(
                  apiClient: _offlineApiClient(),
                  biometricService: devContainerBiometricService(),
                  keyAccessPlugin: _FakeDrivoKeyAccess(),
                ),
              ),
            ],
          );
          addTearDown(container.dispose);

          await tester.pumpWidget(
            _wrapTestApp(
              const GuaranteeCheckoutScreen(bookingId: 'bk_ui_1'),
              container: container,
            ),
          );
          await tester.pumpAndSettle();
          expect(
            find.byKey(const Key('guarantee_selector_card')),
            findsOneWidget,
          );

          await tester.pumpWidget(
            _wrapTestApp(const TrustProfileScreen(), container: container),
          );
          await tester.pumpAndSettle();
          expect(
            find.byKey(const Key('trust_profile_summary_card')),
            findsOneWidget,
          );

          await tester.pumpWidget(
            _wrapTestApp(const GrowthHubScreen(), container: container),
          );
          await tester.pumpAndSettle();
          expect(
            find.byKey(const Key('growth_voucher_vault_card')),
            findsOneWidget,
          );
          expect(find.textContaining('Ví tiền'), findsNothing);

          await tester.pumpWidget(
            _wrapTestApp(
              const Tier1KeyboxScreen(bookingId: 'bk_ui_1'),
              container: container,
            ),
          );
          await tester.pumpAndSettle();
          expect(
            find.byKey(const Key('keybox_request_pin_btn')),
            findsOneWidget,
          );

          await tester.pumpWidget(
            _wrapTestApp(
              const Scaffold(body: DevBleSpikeTab()),
              container: container,
            ),
          );
          await tester.pumpAndSettle();
          expect(
            find.byKey(const Key('dev_ble_spike_run_btn')),
            findsOneWidget,
          );
        },
      );
    },
  );
}

BiometricReauthService devContainerBiometricService() =>
    BiometricReauthService();
