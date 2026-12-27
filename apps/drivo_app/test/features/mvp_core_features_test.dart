import 'package:dio/dio.dart';
import 'package:drivo_api_client/drivo_api_client.dart';
import 'package:drivo_app/core/config/feature_flags_provider.dart';
import 'package:drivo_app/core/network/api_client_provider.dart';
import 'package:drivo_app/core/notifications/notification_channel_router.dart';
import 'package:drivo_app/core/security/security_guard.dart';
import 'package:drivo_app/core/startup/startup_optimizer.dart';
import 'package:drivo_app/core/storage/drivo_local_database.dart';
import 'package:drivo_app/features/auth/application/auth_notifier.dart';
import 'package:drivo_app/features/auth/domain/auth_entities.dart';
import 'package:drivo_app/features/auth/presentation/auth_screen.dart';
import 'package:drivo_app/features/consent_privacy/application/consent_notifier.dart';
import 'package:drivo_app/features/consent_privacy/domain/consent_entities.dart';
import 'package:drivo_app/features/consent_privacy/presentation/consent_screen.dart';
import 'package:drivo_app/features/ekyc/application/ekyc_notifier.dart';
import 'package:drivo_app/features/ekyc/domain/ekyc_entities.dart';
import 'package:drivo_app/features/ekyc/presentation/ekyc_screen.dart';
import 'package:drivo_app/features/profile_settings/application/profile_settings_notifier.dart';
import 'package:drivo_app/features/profile_settings/domain/profile_settings_entities.dart';
import 'package:drivo_app/features/profile_settings/presentation/profile_settings_screen.dart';
import 'package:drivo_app/features/renter/booking/application/booking_notifier.dart';
import 'package:drivo_app/features/renter/discovery/application/discovery_notifier.dart';
import 'package:drivo_app/features/renter/discovery/domain/discovery_entities.dart';
import 'package:drivo_app/features/renter/trips/application/renter_trips_notifier.dart';
import 'package:drivo_app/features/renter/vehicle_detail/domain/br01_eligibility_use_case.dart';
import 'package:drivo_app/features/renter/vehicle_detail/presentation/vehicle_detail_screen.dart';
import 'package:drivo_app/features/role_switch/application/role_switch_notifier.dart';
import 'package:drivo_app/features/role_switch/domain/role_switch_policy.dart';
import 'package:drivo_app/shared/domain/session_state.dart';
import 'package:drivo_core/drivo_core.dart';
import 'package:drivo_l10n/drivo_l10n.dart';
import 'package:drivo_secure_screen/drivo_secure_screen.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

final class _OfflineAdapter implements HttpClientAdapter {
  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    throw DioException.connectionError(
      requestOptions: options,
      reason: 'Offline unit test',
    );
  }

  @override
  void close({bool force = false}) {}
}

final class _RecordingSecureScreen extends DrivoSecureScreen {
  final List<bool> states = <bool>[];

  @override
  Future<void> setSecureModeEnabled(bool enabled) async {
    states.add(enabled);
  }
}

DrivoApiClient _offlineApi() {
  final dio = Dio(BaseOptions(baseUrl: 'http://localhost:3001/v1'))
    ..httpClientAdapter = _OfflineAdapter();
  return DrivoApiClient(
    config: const DrivoApiConfig(baseUrl: 'http://localhost:3001/v1'),
    dio: dio,
    enableLogging: false,
  );
}

void main() {
  group('Core Hardening, Feature Flags, Notifications & Drift MVP Tables', () {
    test(
      'FeatureFlagsController đồng bộ cờ MVP và xoay vòng SPKI Pin động',
      () {
        final container = ProviderContainer(
          overrides: [drivoApiClientProvider.overrideWithValue(_offlineApi())],
        );
        addTearDown(container.dispose);

        final initial = container.read(featureFlagsProvider);
        expect(initial.isEnabled('mvp.instant_book'), isTrue);
        expect(initial.isEnabled('v20.ble_iot_keyless'), isFalse);

        container
            .read(featureFlagsProvider.notifier)
            .applyRemoteResponse(
              FeatureFlagsResponseDto.fromJson(<String, Object?>{
                'version': 'v1.0-rotated',
                'flags': <String, Object?>{'mvp.ev_delta_soc_settlement': true},
                'spkiPins': <String, Object?>{
                  'primarySha256': 'ROTATED_PRIMARY_PIN==',
                  'backupSha256': 'ROTATED_BACKUP_PIN==',
                  'rotatedAt': '2026-12-13T10:00:00Z',
                },
                'updatedAt': '2026-12-13T10:00:00Z',
              }),
            );

        final updated = container.read(featureFlagsProvider);
        expect(updated.syncedFromRemote, isTrue);
        expect(
          container
              .read(spkiPinningConfiguratorProvider)
              .verifyPin('api.drivo.vn', 'ROTATED_PRIMARY_PIN=='),
          isTrue,
        );
      },
    );

    test('RuntimeSecurityGuard phát hiện mối đe dọa & NotificationChannelRouter hỏi chuyển vai trò', () async {
      final fakeSecure = _RecordingSecureScreen();
      RuntimeThreatType? lastThreat;
      final guard = RuntimeSecurityGuard(
        secureScreen: fakeSecure,
        onThreatDetected: (t) => lastThreat = t,
      );
      await guard.initialize(
        const AppEnv(
          environment: AppEnvironment.prod,
          appName: 'Drivo',
          apiBaseUrl: 'https://api.drivo.vn/v1',
          wsUrl: 'wss://ws.drivo.vn/v1',
          mapStyleUrl: 'https://maps.drivo.vn/style.json',
          supportHotline: '1900-0000-00',
          enableDebugBanner: false,
        ),
      );
      expect(guard.currentStatus.initialized, isTrue);
      expect(guard.currentStatus.hasCriticalThreat, isFalse);

      guard.reportThreat(RuntimeThreatType.fridaOrHookDetected);
      expect(lastThreat, RuntimeThreatType.fridaOrHookDetected);
      expect(guard.currentStatus.hasCriticalThreat, isTrue);

      await guard.setSensitiveScreenProtected(true);
      expect(fakeSecure.states, <bool>[true]);

      const router = NotificationChannelRouter();
      final crossRole = router.evaluateIncoming(
        payload: const IncomingNotificationPayload(
          id: 'n1',
          channel: DrivoNotificationChannel.booking,
          title: 'Có yêu cầu đặt xe mới',
          body: 'Duyệt trong 15 phút',
          targetRoute: '/o/requests',
          targetRole: UserRole.owner,
        ),
        currentActiveRole: UserRole.renter,
      );
      expect(crossRole.requiresRoleSwitchConfirmation, isTrue);
      expect(crossRole.confirmationPromptVi, contains('Chủ xe'));

      final sameRole = router.evaluateIncoming(
        payload: const IncomingNotificationPayload(
          id: 'n2',
          channel: DrivoNotificationChannel.criticalSecurity,
          title: 'SOS',
          body: 'Cảnh báo',
          targetRoute: '/r/trips',
          targetRole: UserRole.renter,
        ),
        currentActiveRole: UserRole.renter,
      );
      expect(sameRole.requiresRoleSwitchConfirmation, isFalse);

      final startup = StartupOptimizer()..markBootstrapStarted();
      expect(startup.meetsColdStartBudget, isTrue);
    });

    test('InMemoryHandoverLocalStore hỗ trợ lịch xe offline và outbox chat tách theo activeRole', () async {
      final store = InMemoryHandoverLocalStore();
      await store.upsertCalendarBlock(
        CalendarBlockCacheRecord(
          id: 'blk_1',
          vehicleId: 'veh_1',
          startAtUtc: DateTime.utc(2026, 12, 20),
          endAtUtc: DateTime.utc(2026, 12, 21),
          reason: 'OFF_PLATFORM_BOOKING',
          synced: false,
        ),
      );
      expect(await store.listCalendarBlocks('veh_1'), hasLength(1));
      await store.deleteCalendarBlock('blk_1');
      expect(await store.listCalendarBlocks('veh_1'), isEmpty);

      await store.enqueueChatOutbox(
        ChatOutboxRecord(
          id: 'msg_r1',
          bookingId: 'bk_1',
          activeRole: 'renter',
          messageType: 'TEXT',
          content: 'Xin chào chủ xe',
          status: 'QUEUED',
          createdAtUtc: DateTime.utc(2026, 12, 13, 9),
        ),
      );
      await store.enqueueChatOutbox(
        ChatOutboxRecord(
          id: 'msg_o1',
          bookingId: 'bk_1',
          activeRole: 'owner',
          messageType: 'TEXT',
          content: 'Xe sẵn sàng giao',
          status: 'QUEUED',
          createdAtUtc: DateTime.utc(2026, 12, 13, 9, 1),
        ),
      );
      await store.markChatOutboxStatus(messageId: 'msg_r1', status: 'SENT');

      final renterOutbox = await store.listChatOutbox(
        bookingId: 'bk_1',
        activeRole: 'renter',
      );
      final ownerOutbox = await store.listChatOutbox(
        bookingId: 'bk_1',
        activeRole: 'owner',
      );
      expect(renterOutbox, hasLength(1));
      expect(renterOutbox.first.status, 'SENT');
      expect(ownerOutbox, hasLength(1));
      expect(ownerOutbox.first.id, 'msg_o1');
    });
  });

  group('Sprint 1 — Auth, Granular Consent (Law 91/2025) & Role Switch', () {
    test('AuthUseCases chuẩn hóa SĐT Việt Nam và chặn OTP sai định dạng', () {
      expect(
        AuthUseCases.normalizeVietnamPhone('090 123 4567'),
        '+84901234567',
      );
      expect(
        AuthUseCases.normalizeVietnamPhone('+84901234567'),
        '+84901234567',
      );
      expect(AuthUseCases.normalizeVietnamPhone('12345'), isNull);
      expect(AuthUseCases.maskPhone('+84901234567'), '+849***567');
    });

    test('AuthNotifier gửi/xác thực OTP & đăng nhập Apple/Google cập nhật SessionState', () async {
      final container = ProviderContainer(
        overrides: [drivoApiClientProvider.overrideWithValue(_offlineApi())],
      );
      addTearDown(container.dispose);
      final sub = container.listen(authNotifierProvider, (_, _) {});
      addTearDown(sub.close);

      final notifier = container.read(authNotifierProvider.notifier);
      expect(await notifier.sendOtp('bad-phone'), isFalse);
      expect(container.read(authNotifierProvider).errorMessage, isNotNull);

      notifier.selectChannel(OtpChannel.zalo);
      expect(await notifier.sendOtp('0901234567'), isTrue);
      expect(container.read(authNotifierProvider).hasActiveChallenge, isTrue);

      expect(await notifier.verifyOtp('123'), isFalse);
      expect(await notifier.verifyOtp('123456'), isTrue);
      expect(container.read(sessionProvider).isAuthenticated, isTrue);

      expect(await notifier.signInWithSocial(SocialAuthProvider.apple), isTrue);
      expect(
        await notifier.signInWithSocial(SocialAuthProvider.google),
        isTrue,
      );
    });

    test(
      'Granular Consent yêu cầu 4 lựa chọn độc lập, Marketing mặc định TẮT',
      () async {
        final container = ProviderContainer(
          overrides: [drivoApiClientProvider.overrideWithValue(_offlineApi())],
        );
        addTearDown(container.dispose);

        container.read(sessionProvider.notifier).signOut();
        final sub = container.listen(consentNotifierProvider, (_, _) {});
        addTearDown(sub.close);
        final consentNotifier = container.read(
          consentNotifierProvider.notifier,
        );

        expect(
          container.read(consentNotifierProvider).selection.marketingPromotions,
          isFalse,
        );
        expect(await consentNotifier.submitConsents(), isFalse);

        consentNotifier.setPurpose(ConsentPurpose.basicContract, true);
        expect(await consentNotifier.submitConsents(), isFalse);

        consentNotifier.setPurpose(ConsentPurpose.biometricAndId, true);
        consentNotifier.setPurpose(ConsentPurpose.vehicleTelematics, true);
        expect(await consentNotifier.submitConsents(), isTrue);
        expect(container.read(sessionProvider).hasRequiredConsents, isTrue);
        expect(
          container.read(sessionProvider).consents.marketingPromotions,
          isFalse,
        );
      },
    );

    test('RoleSwitchPolicy điều hướng chính xác theo trạng thái đăng nhập, đồng ý và VNeID Chủ xe', () async {
      const policy = EvaluateRoleSwitchUseCase();

      expect(
        policy
            .evaluate(
              isAuthenticated: false,
              hasRequiredConsents: false,
              target: RoleTarget.owner,
              ownerStatus: OwnerOnboardingState.notRegistered,
            )
            .targetRoute,
        '/auth',
      );
      expect(
        policy
            .evaluate(
              isAuthenticated: true,
              hasRequiredConsents: false,
              target: RoleTarget.renter,
              ownerStatus: OwnerOnboardingState.notRegistered,
            )
            .targetRoute,
        '/consent',
      );
      expect(
        policy
            .evaluate(
              isAuthenticated: true,
              hasRequiredConsents: true,
              target: RoleTarget.owner,
              ownerStatus: OwnerOnboardingState.notRegistered,
            )
            .targetRoute,
        '/role/become-owner',
      );
      expect(
        policy
            .evaluate(
              isAuthenticated: true,
              hasRequiredConsents: true,
              target: RoleTarget.owner,
              ownerStatus: OwnerOnboardingState.pendingVneid,
            )
            .targetRoute,
        '/o/onboarding-vneid',
      );
      expect(
        policy
            .evaluate(
              isAuthenticated: true,
              hasRequiredConsents: true,
              target: RoleTarget.owner,
              ownerStatus: OwnerOnboardingState.pendingReview,
            )
            .targetRoute,
        '/role/owner-pending',
      );

      final container = ProviderContainer();
      addTearDown(container.dispose);
      final sub = container.listen(roleSwitchNotifierProvider, (_, _) {});
      addTearDown(sub.close);
      final decision = await container
          .read(roleSwitchNotifierProvider.notifier)
          .requestSwitch(UserRole.owner);
      expect(decision.allowedImmediateSwitch, isTrue);
      expect(decision.targetRoute, '/o/dashboard');
    });

    testWidgets(
      'AuthScreen & ConsentPrivacyScreen hiển thị Zalo/Google + Apple (iOS 4.8) + 4 công tắc độc lập',
      (tester) async {
        debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
        addTearDown(() => debugDefaultTargetPlatformOverride = null);

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              drivoApiClientProvider.overrideWithValue(_offlineApi()),
            ],
            child: const MaterialApp(
              localizationsDelegates: <LocalizationsDelegate<Object>>[
                DrivoL10n.delegate,
              ],
              home: AuthScreen(),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('auth_zalo_btn')), findsOneWidget);
        expect(find.byKey(const Key('auth_apple_btn')), findsOneWidget);
        expect(find.byKey(const Key('auth_google_btn')), findsOneWidget);

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              drivoApiClientProvider.overrideWithValue(_offlineApi()),
            ],
            child: const MaterialApp(
              localizationsDelegates: <LocalizationsDelegate<Object>>[
                DrivoL10n.delegate,
              ],
              home: ConsentPrivacyScreen(),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('consent_switch_basic')), findsOneWidget);
        expect(
          find.byKey(const Key('consent_switch_biometric')),
          findsOneWidget,
        );
        expect(
          find.byKey(const Key('consent_switch_telematics')),
          findsOneWidget,
        );
        expect(
          find.byKey(const Key('consent_switch_marketing')),
          findsOneWidget,
        );
      },
    );
  });

  group(
    'Sprint 2 — eKYC NFC, Non-NFC Fallback, Buffer Wipe & Secondary Drivers',
    () {
      test('xóa trắng bộ đệm ảnh nhạy cảm ngay sau khi nộp GPLX & chặn quá 2 người lái phụ', () async {
        final container = ProviderContainer(
          overrides: [drivoApiClientProvider.overrideWithValue(_offlineApi())],
        );
        addTearDown(container.dispose);
        final sub = container.listen(ekycNotifierProvider, (_, _) {});
        addTearDown(sub.close);

        final notifier = container.read(ekycNotifierProvider.notifier);
        // 1. Luồng NFC thành công
        expect(await notifier.startNfcAndLiveness(), isTrue);
        expect(container.read(sessionProvider).kycLevel, KycLevel.nfcVerified);

        // 2. Luồng không NFC -> fallback cờ enhancedReviewRequired
        notifier.setHardwareHasNfc(false);
        expect(await notifier.startNfcAndLiveness(), isTrue);
        expect(
          container.read(ekycNotifierProvider).verification?.fallbackRequired,
          isTrue,
        );
        expect(
          container
              .read(ekycNotifierProvider)
              .verification
              ?.enhancedReviewRequired,
          isTrue,
        );

        // 3. Nộp GPLX -> xóa sạch buffer byte ảnh nhạy cảm khỏi RAM
        final frontBuf = Uint8List.fromList(<int>[99, 88, 77, 66]);
        final backBuf = Uint8List.fromList(<int>[55, 44, 33, 22]);
        expect(
          await notifier.submitDriverLicense(
            submission: const DriverLicenseSubmission(
              licenseNumber: '790198001234',
              licenseClass: 'B',
              isAutomaticOnly: true,
              issuedAtIso: '2020-01-01',
              expiresAtIso: '2030-01-01',
              holderBirthDateIso: '1994-05-01',
            ),
            frontBytes: frontBuf,
            backBytes: backBuf,
          ),
          isTrue,
        );
        expect(frontBuf.every((b) => b == 0), isTrue);
        expect(backBuf.every((b) => b == 0), isTrue);

        // 4. Người lái phụ: chặn chưa eKYC và chặn quá 2 người
        expect(
          notifier.addSecondaryDriver(
            const SecondaryDriverProfile(
              driverUserId: 'unverified',
              displayName: 'Chưa xác minh',
              maskedCccd: '079***111',
              licenseClass: 'B',
              ekycVerified: false,
              licenseVerified: true,
            ),
          ),
          isFalse,
        );
        expect(
          notifier.addSecondaryDriver(
            const SecondaryDriverProfile(
              driverUserId: 'drv_1',
              displayName: 'Người lái 1',
              maskedCccd: '079***111',
              licenseClass: 'B2',
              ekycVerified: true,
              licenseVerified: true,
            ),
          ),
          isTrue,
        );
        expect(
          notifier.addSecondaryDriver(
            const SecondaryDriverProfile(
              driverUserId: 'drv_2',
              displayName: 'Người lái 2',
              maskedCccd: '079***222',
              licenseClass: 'B',
              ekycVerified: true,
              licenseVerified: true,
            ),
          ),
          isTrue,
        );
        expect(
          notifier.addSecondaryDriver(
            const SecondaryDriverProfile(
              driverUserId: 'drv_3',
              displayName: 'Người lái 3 (Quá giới hạn)',
              maskedCccd: '079***333',
              licenseClass: 'B',
              ekycVerified: true,
              licenseVerified: true,
            ),
          ),
          isFalse,
        );
      });

      testWidgets('EkycScreen bật FLAG_SECURE khi mở và tắt khi đóng', (
        tester,
      ) async {
        final fakeSecure = _RecordingSecureScreen();
        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              drivoApiClientProvider.overrideWithValue(_offlineApi()),
            ],
            child: MaterialApp(home: EkycScreen(secureScreen: fakeSecure)),
          ),
        );
        await tester.pumpAndSettle();
        expect(fakeSecure.states, contains(true));

        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pumpAndSettle();
        expect(fakeSecure.states.last, isFalse);
      });
    },
  );

  group('Sprints 3–4 — Discovery, BR-01 Vehicle Detail, Booking & Trips', () {
    test('DiscoveryNotifier lọc xe theo AT/MT, EV, 7 chỗ, Instant Book & đổi List <-> Map', () {
      final container = ProviderContainer(
        overrides: [drivoApiClientProvider.overrideWithValue(_offlineApi())],
      );
      addTearDown(container.dispose);
      final sub = container.listen(discoveryNotifierProvider, (_, _) {});
      addTearDown(sub.close);

      final notifier = container.read(discoveryNotifierProvider.notifier);
      final initial = container.read(discoveryNotifierProvider);
      expect(initial.filteredVehicles.length, greaterThanOrEqualTo(4));

      notifier.updateFilter(
        initial.filter.copyWith(fuelType: VehicleFuelType.ev),
      );
      expect(
        container
            .read(discoveryNotifierProvider)
            .filteredVehicles
            .every((v) => v.isEv),
        isTrue,
      );

      notifier.updateFilter(initial.filter.copyWith(instantBookOnly: true));
      expect(
        container
            .read(discoveryNotifierProvider)
            .filteredVehicles
            .every((v) => v.instantBookEnabled),
        isTrue,
      );

      notifier.toggleViewMode();
      expect(
        container.read(discoveryNotifierProvider).filter.viewMode,
        DiscoveryViewMode.map,
      );
    });

    test('BR-01 Rule Engine khóa xe số sàn với GPLX hạng B AT-only / B1_AT / hết hạn / thiếu tuổi', () {
      const br01 = EvaluateBr01EligibilityUseCase();
      const params = EligibilityAndPricingParams(
        standardMinAgeYears: 21,
        standardMinTenureMonths: 12,
        luxuryMinAgeYears: 25,
        luxuryMinTenureMonths: 24,
        renterServiceFeeRate: 0.06,
        dailyInsuranceRateVnd: 90000,
        standardDepositVnd: 15000000,
        luxuryDepositVnd: 30000000,
        fineHold30dVnd: 2000000,
        bookingDepositRatio: 0.30,
      );
      const mtVehicle = DiscoveryVehicle(
        id: 'veh_mt',
        title: 'Accent MT',
        district: 'Tân Bình',
        latitude: 10.8,
        longitude: 106.65,
        isP2pBlurred: false,
        blurRadiusMeters: 0,
        transmission: VehicleTransmission.mt,
        fuelType: VehicleFuelType.gasoline,
        seats: 5,
        segment: VehicleSegmentType.standard,
        dailyBaseRateVnd: 680000,
        dailyAllInVnd: 810000,
        standardTripTotalVnd: 2430000,
        standardTripDays: 3,
        instantBookEnabled: false,
        calendarHealthScore: 75,
        deliveryAvailable: false,
      );

      final now = DateTime.utc(2026, 12, 13);
      final returnAt = DateTime.utc(2026, 12, 20);

      // Post-2025 B AT-only bị chặn trên xe MT
      final bAtOnly = br01.evaluate(
        kycVerifiedOrFallbackAllowed: true,
        license: DriverLicenseInput(
          licenseClass: 'B',
          isAutomaticOnly: true,
          issuedAtUtc: DateTime.utc(2020, 1, 1),
          expiresAtUtc: DateTime.utc(2030, 1, 1),
          holderBirthDateUtc: DateTime.utc(1995, 1, 1),
        ),
        vehicle: mtVehicle,
        expectedReturnAtUtc: returnAt,
        nowUtc: now,
        params: params,
      );
      expect(bAtOnly.eligible, isFalse);

      // Legacy B1_AT bị chặn trên xe MT
      final b1At = br01.evaluate(
        kycVerifiedOrFallbackAllowed: true,
        license: DriverLicenseInput(
          licenseClass: 'B1_AT',
          isAutomaticOnly: true,
          issuedAtUtc: DateTime.utc(2020, 1, 1),
          expiresAtUtc: DateTime.utc(2030, 1, 1),
          holderBirthDateUtc: DateTime.utc(1995, 1, 1),
        ),
        vehicle: mtVehicle,
        expectedReturnAtUtc: returnAt,
        nowUtc: now,
        params: params,
      );
      expect(b1At.eligible, isFalse);

      // B2 hết hạn trước ngày trả xe bị chặn
      final expired = br01.evaluate(
        kycVerifiedOrFallbackAllowed: true,
        license: DriverLicenseInput(
          licenseClass: 'B2',
          isAutomaticOnly: false,
          issuedAtUtc: DateTime.utc(2015, 1, 1),
          expiresAtUtc: DateTime.utc(2026, 12, 19),
          holderBirthDateUtc: DateTime.utc(1990, 1, 1),
        ),
        vehicle: mtVehicle,
        expectedReturnAtUtc: returnAt,
        nowUtc: now,
        params: params,
      );
      expect(expired.eligible, isFalse);

      // B2 hợp lệ được phép đặt xe MT
      final validB2 = br01.evaluate(
        kycVerifiedOrFallbackAllowed: true,
        license: DriverLicenseInput(
          licenseClass: 'B2',
          isAutomaticOnly: false,
          issuedAtUtc: DateTime.utc(2019, 1, 1),
          expiresAtUtc: DateTime.utc(2030, 1, 1),
          holderBirthDateUtc: DateTime.utc(1990, 1, 1),
        ),
        vehicle: mtVehicle,
        expectedReturnAtUtc: returnAt,
        nowUtc: now,
        params: params,
      );
      expect(validB2.eligible, isTrue);
    });

    test('BookingCreationNotifier áp BR-12 Calendar Health & thêm đơn mới vào RenterTrips', () async {
      final container = ProviderContainer(
        overrides: [drivoApiClientProvider.overrideWithValue(_offlineApi())],
      );
      addTearDown(container.dispose);

      // Xe Calendar Health 76 < 85 -> tự động hạ về Request-to-Book 1 xe!
      final subBooking = container.listen(
        bookingCreationNotifierProvider('veh_hcmc_accent_mt_03'),
        (_, _) {},
      );
      final subTrips = container.listen(renterTripsNotifierProvider, (_, _) {});
      addTearDown(subBooking.close);
      addTearDown(subTrips.close);
      final mtNotifier = container.read(
        bookingCreationNotifierProvider('veh_hcmc_accent_mt_03').notifier,
      );
      final receipt = await mtNotifier.submitBooking();
      expect(receipt, isNotNull);
      expect(receipt!.statusApiValue, 'PENDING_PAYMENT');
      expect(receipt.instantBook, isFalse);

      final trips = container.read(renterTripsNotifierProvider);
      expect(trips.any((t) => t.bookingId == receipt.bookingId), isTrue);
    });

    testWidgets(
      'VehicleDetailScreen khóa nút đặt xe khi GPLX B AT-only xem xe MT',
      (tester) async {
        final container = ProviderContainer(
          overrides: [drivoApiClientProvider.overrideWithValue(_offlineApi())],
        );
        addTearDown(container.dispose);

        container
            .read(sessionProvider.notifier)
            .updateKycStatus(
              kycLevel: KycLevel.nfcVerified,
              driverLicense: SessionDriverLicense(
                licenseClass: 'B',
                isAutomaticOnly: true,
                issuedAt: DateTime.utc(2020, 1, 1),
                expiresAt: DateTime.utc(2030, 1, 1),
                holderBirthDate: DateTime.utc(1995, 1, 1),
              ),
            );

        await tester.pumpWidget(
          UncontrolledProviderScope(
            container: container,
            child: const MaterialApp(
              localizationsDelegates: <LocalizationsDelegate<Object>>[
                DrivoL10n.delegate,
              ],
              home: VehicleDetailScreen(vehicleId: 'veh_hcmc_accent_mt_03'),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(
          find.byKey(const Key('vehicle_br01_blocked_card')),
          findsOneWidget,
        );
        expect(find.byKey(const Key('vehicle_book_now_btn')), findsOneWidget);
        final button = tester.widget<FilledButton>(
          find.byKey(const Key('vehicle_book_now_btn')),
        );
        expect(button.onPressed, isNull);
      },
    );
  });

  group(
    'Sprint 6 — Profile Settings, Consent Withdrawal & Account Deletion',
    () {
      test('chặn xóa tài khoản khi có chuyến đang chạy, tranh chấp mở hoặc số dư đối soát âm', () async {
        final container = ProviderContainer(
          overrides: [drivoApiClientProvider.overrideWithValue(_offlineApi())],
        );
        addTearDown(container.dispose);
        final sub = container.listen(
          profileSettingsNotifierProvider,
          (_, _) {},
        );
        addTearDown(sub.close);

        final notifier = container.read(
          profileSettingsNotifierProvider.notifier,
        );

        expect(
          await notifier.deleteAccount(
            const AccountDeletionContext(
              hasActiveTrip: true,
              hasOpenDispute: false,
              reconciliationBalanceVnd: 0,
            ),
          ),
          isFalse,
        );
        expect(
          await notifier.deleteAccount(
            const AccountDeletionContext(
              hasActiveTrip: false,
              hasOpenDispute: true,
              reconciliationBalanceVnd: 0,
            ),
          ),
          isFalse,
        );
        expect(
          await notifier.deleteAccount(
            const AccountDeletionContext(
              hasActiveTrip: false,
              hasOpenDispute: false,
              reconciliationBalanceVnd: -500000,
            ),
          ),
          isFalse,
        );

        // Rút đồng ý tiếp thị & đổi ngôn ngữ sang EN.
        notifier.withdrawOptionalMarketing(false);
        notifier.switchLocale(DrivoLocales.en);
        expect(container.read(sessionProvider).locale, DrivoLocales.en);

        // Khi không còn nghĩa vụ mở -> cho phép ẩn danh hóa & giữ lưu trữ thuế/hợp đồng luật định.
        expect(
          await notifier.deleteAccount(
            const AccountDeletionContext(
              hasActiveTrip: false,
              hasOpenDispute: false,
              reconciliationBalanceVnd: 0,
            ),
          ),
          isTrue,
        );
        expect(
          container
              .read(profileSettingsNotifierProvider)
              .deletionResult
              ?.archivedStatutoryRecords,
          isTrue,
        );
        expect(container.read(sessionProvider).isAuthenticated, isFalse);
      });

      testWidgets(
        'ProfileSettingsScreen hiển thị rút đồng ý & xóa tài khoản trong app',
        (tester) async {
          await tester.pumpWidget(
            ProviderScope(
              overrides: [
                drivoApiClientProvider.overrideWithValue(_offlineApi()),
              ],
              child: const MaterialApp(
                localizationsDelegates: <LocalizationsDelegate<Object>>[
                  DrivoL10n.delegate,
                ],
                home: Scaffold(body: ProfileSettingsScreen()),
              ),
            ),
          );
          await tester.pumpAndSettle();

          expect(
            find.byKey(const Key('profile_withdraw_marketing_switch')),
            findsOneWidget,
          );
          await tester.scrollUntilVisible(
            find.byKey(const Key('profile_delete_account_btn')),
            200,
          );
          expect(
            find.byKey(const Key('profile_delete_account_btn')),
            findsOneWidget,
          );
        },
      );
    },
  );
}
