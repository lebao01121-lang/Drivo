import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/config/feature_flags_provider.dart';
import '../../../core/config/system_config_provider.dart';
import '../../../core/security/security_guard.dart';
import '../data/tier2_digital_key_repository_impl.dart';
import '../domain/tier2_digital_key_entities.dart';

@immutable
final class Tier2DigitalKeyUiState {
  const Tier2DigitalKeyUiState({
    required this.bookingId,
    required this.vehicleId,
    required this.iotBoxId,
    required this.slaHealth,
    this.isIotTier2Certified = true,
    this.isBiometricVerified = false,
    this.bluetoothRationaleAcknowledged = false,
    this.doorLocked = true,
    this.within500mGeofence = true,
    this.distanceToVehicleMeters = 120.0,
    this.offlineToken,
    this.lastCommandResult,
    this.activeFallbackTicket,
    this.offlineReturnBundle,
    this.isBusy = false,
    this.statusMessage,
    this.errorMessage,
  });

  final String bookingId;
  final String vehicleId;
  final String iotBoxId;
  final bool isIotTier2Certified;
  final bool isBiometricVerified;
  final bool bluetoothRationaleAcknowledged;
  final bool doorLocked;
  final bool within500mGeofence;
  final double distanceToVehicleMeters;
  final OfflineAccessTokenEntity? offlineToken;
  final Tier2CommandExecutionResult? lastCommandResult;
  final KeylessFallbackTicket? activeFallbackTicket;
  final OfflineBasementReturnBundle? offlineReturnBundle;
  final Tier2SlaHealthSnapshot slaHealth;
  final bool isBusy;
  final String? statusMessage;
  final String? errorMessage;

  bool get hasValidOfflineToken =>
      offlineToken != null && offlineToken!.isValidAt(DateTime.now().toUtc());

  Tier2DigitalKeyUiState copyWith({
    bool? isIotTier2Certified,
    bool? isBiometricVerified,
    bool? bluetoothRationaleAcknowledged,
    bool? doorLocked,
    bool? within500mGeofence,
    double? distanceToVehicleMeters,
    OfflineAccessTokenEntity? offlineToken,
    Tier2CommandExecutionResult? lastCommandResult,
    KeylessFallbackTicket? activeFallbackTicket,
    OfflineBasementReturnBundle? offlineReturnBundle,
    Tier2SlaHealthSnapshot? slaHealth,
    bool? isBusy,
    String? statusMessage,
    String? errorMessage,
    bool clearError = false,
  }) {
    return Tier2DigitalKeyUiState(
      bookingId: bookingId,
      vehicleId: vehicleId,
      iotBoxId: iotBoxId,
      isIotTier2Certified: isIotTier2Certified ?? this.isIotTier2Certified,
      isBiometricVerified: isBiometricVerified ?? this.isBiometricVerified,
      bluetoothRationaleAcknowledged:
          bluetoothRationaleAcknowledged ?? this.bluetoothRationaleAcknowledged,
      doorLocked: doorLocked ?? this.doorLocked,
      within500mGeofence: within500mGeofence ?? this.within500mGeofence,
      distanceToVehicleMeters:
          distanceToVehicleMeters ?? this.distanceToVehicleMeters,
      offlineToken: offlineToken ?? this.offlineToken,
      lastCommandResult: lastCommandResult ?? this.lastCommandResult,
      activeFallbackTicket: activeFallbackTicket ?? this.activeFallbackTicket,
      offlineReturnBundle: offlineReturnBundle ?? this.offlineReturnBundle,
      slaHealth: slaHealth ?? this.slaHealth,
      isBusy: isBusy ?? this.isBusy,
      statusMessage: statusMessage ?? this.statusMessage,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
    );
  }
}

/// Điều phối Chìa khóa số Tier-2 (BLE Challenge-Response, 3-Tier Fallback & Trả xe Offline dưới tầng hầm).
final class Tier2DigitalKeyNotifier extends Notifier<Tier2DigitalKeyUiState> {
  Tier2DigitalKeyNotifier(this.bookingId);

  final String bookingId;
  final EvaluateTier2GeofenceAndTokenUseCase _geofenceUseCase =
      const EvaluateTier2GeofenceAndTokenUseCase();
  final ValidateOfflineBasementReturnUseCase _offlineReturnValidator =
      const ValidateOfflineBasementReturnUseCase();

  @override
  Tier2DigitalKeyUiState build() {
    final config = ref.watch(systemConfigProvider);
    final targetSla = config.tier2UnlockSlaTargetRate > 0
        ? config.tier2UnlockSlaTargetRate
        : 0.995;
    final lowBattVolts = config.tier2LowBatteryAlertVolts > 0
        ? config.tier2LowBatteryAlertVolts
        : 11.8;

    return Tier2DigitalKeyUiState(
      bookingId: bookingId,
      vehicleId: 'veh_hcmc_vf8_02',
      iotBoxId: 'IOT-T2-SGN-088',
      slaHealth: Tier2SlaHealthSnapshot(
        unlockSuccessRate: 0.997,
        slaTargetRate: targetSla,
        batteryVolts: 12.6,
        lowBatteryThresholdVolts: lowBattVolts,
      ),
    );
  }

  void acknowledgeBluetoothRationale() {
    state = state.copyWith(
      bluetoothRationaleAcknowledged: true,
      clearError: true,
    );
  }

  /// Tải trước `OfflineAccessToken` Ed25519 vào `flutter_secure_storage` ngay sau khi ký hợp đồng.
  Future<bool> prefetchTokenAfterContractSign() async {
    final flags = ref.read(featureFlagsProvider);
    if (!flags.isTier2IotKeylessEnabled || !state.isIotTier2Certified) {
      state = state.copyWith(
        errorMessage:
            'Xe chưa đạt chứng nhận IoT Tier-2 hoặc cờ tính năng đang tắt.',
      );
      return false;
    }

    state = state.copyWith(isBusy: true, clearError: true);
    final repo = ref.read(tier2DigitalKeyRepositoryProvider);
    final res = await repo.prefetchAndStoreOfflineToken(
      bookingId: state.bookingId,
      vehicleId: state.vehicleId,
      iotBoxId: state.iotBoxId,
    );
    if (!ref.mounted) {
      return false;
    }

    return res.when(
      success: (token) {
        state = state.copyWith(
          isBusy: false,
          offlineToken: token,
          statusMessage:
              'Đã tải & lưu an toàn Offline Access Token ${token.tokenSerial} (Ed25519).',
        );
        return true;
      },
      failure: (err) {
        state = state.copyWith(isBusy: false, errorMessage: err.message);
        return false;
      },
    );
  }

  /// Kiểm tra bán kính foreground 500m (KHÔNG dùng vị trí nền) để làm mới token nếu sắp hết hạn.
  Future<GeofenceTokenCheckResult> checkForegroundGeofenceAndRefresh({
    required double userLat,
    required double userLng,
    required double vehicleLat,
    required double vehicleLng,
  }) async {
    final config = ref.read(systemConfigProvider);
    final repo = ref.read(tier2DigitalKeyRepositoryProvider);
    final cached =
        state.offlineToken ??
        await repo.loadCachedOfflineToken(state.bookingId);
    final check = _geofenceUseCase.evaluate(
      userLat: userLat,
      userLng: userLng,
      vehicleLat: vehicleLat,
      vehicleLng: vehicleLng,
      geofenceRadiusMeters: config.tier2KeylessGeofenceRadiusMeters,
      cachedToken: cached,
      nowUtc: DateTime.now().toUtc(),
    );
    if (!ref.mounted) {
      return check;
    }

    state = state.copyWith(
      offlineToken: cached,
      within500mGeofence: check.withinGeofence,
      distanceToVehicleMeters: check.distanceMeters,
    );

    if (check.shouldRefreshToken) {
      await prefetchTokenAfterContractSign();
    }
    return check;
  }

  Future<bool> executeBleCommand({
    required String command,
    String localizedBiometricReason =
        'Xác thực sinh trắc học để mở/khóa Chìa khóa số Tier-2',
    bool simulateBleFailure = false,
  }) async {
    final guardDecision = ref
        .read(securityGuardProvider)
        .evaluateSensitiveOperation(
          SensitiveOperationCategory.tier2DigitalKeyBle,
        );
    if (guardDecision.isHardBlocked) {
      state = state.copyWith(
        isBusy: false,
        errorMessage: guardDecision.messageVi,
      );
      return false;
    }

    final flags = ref.read(featureFlagsProvider);
    if (!flags.isTier2IotKeylessEnabled || !state.isIotTier2Certified) {
      state = state.copyWith(
        errorMessage:
            'Chìa khóa số Tier-2 đang tắt hoặc xe chưa được chứng nhận.',
      );
      return false;
    }

    state = state.copyWith(isBusy: true, clearError: true);
    final repo = ref.read(tier2DigitalKeyRepositoryProvider);

    // 1. Cổng sinh trắc học local_auth bắt buộc.
    if (!state.isBiometricVerified) {
      final bioOk = await repo.authenticateBiometricForDigitalKey(
        localizedReason: localizedBiometricReason,
      );
      if (!ref.mounted) {
        return false;
      }
      if (!bioOk) {
        state = state.copyWith(
          isBusy: false,
          errorMessage: 'Xác thực sinh trắc học không thành công — không thể phát lệnh mở/khóa xe.',
        );
        return false;
      }
      state = state.copyWith(isBiometricVerified: true);
    }

    // 2. Nạp OfflineAccessToken từ secure storage hoặc pre-fetch ngay.
    var token =
        state.offlineToken ??
        await repo.loadCachedOfflineToken(state.bookingId);
    if (token == null || !token.isValidAt(DateTime.now().toUtc())) {
      final fetched = await repo.prefetchAndStoreOfflineToken(
        bookingId: state.bookingId,
        vehicleId: state.vehicleId,
        iotBoxId: state.iotBoxId,
      );
      if (!ref.mounted) {
        return false;
      }
      token = fetched.when(success: (t) => t, failure: (_) => null);
      if (token == null) {
        state = state.copyWith(
          isBusy: false,
          errorMessage: 'Không thể nạp Offline Access Token Ed25519.',
        );
        return false;
      }
    }

    // 3. Thực thi BLE Challenge-Response qua drivo_key_access.
    final cmdRes = await repo.executeDigitalKeyCommand(
      bookingId: state.bookingId,
      vehicleId: state.vehicleId,
      iotBoxId: state.iotBoxId,
      command: command,
      token: token,
      simulateBleFailure: simulateBleFailure,
    );
    if (!ref.mounted) {
      return false;
    }

    return cmdRes.when(
      success: (result) {
        final nextSla = Tier2SlaHealthSnapshot(
          unlockSuccessRate: state.slaHealth.unlockSuccessRate,
          slaTargetRate: state.slaHealth.slaTargetRate,
          batteryVolts: result.batteryVolts,
          lowBatteryThresholdVolts: state.slaHealth.lowBatteryThresholdVolts,
        );
        state = state.copyWith(
          isBusy: false,
          offlineToken: token,
          bluetoothRationaleAcknowledged: true,
          doorLocked: result.doorLocked,
          lastCommandResult: result,
          slaHealth: nextSla,
          statusMessage: result.doorLocked
              ? 'Đã khóa cửa xe qua ${result.adapterName} (${result.latencyMs}ms · ${result.batteryVolts.toStringAsFixed(1)}V).'
              : 'Đã mở khóa cửa xe qua ${result.adapterName} (${result.latencyMs}ms · ${result.batteryVolts.toStringAsFixed(1)}V).',
        );
        return true;
      },
      failure: (err) {
        state = state.copyWith(
          isBusy: false,
          offlineToken: token,
          errorMessage: err.message,
        );
        return false;
      },
    );
  }

  /// Kích hoạt Dự phòng 3 tầng: L1 BLE/4G -> L2 Keypad OTP -> L3 Hộp khóa khẩn cấp + Kỹ thuật <= 5p.
  Future<bool> escalateFallback({
    required KeylessFallbackTier failedTier,
    String failureReason = 'BLE_LINK_UNAVAILABLE',
  }) async {
    state = state.copyWith(isBusy: true, clearError: true);
    final config = ref.read(systemConfigProvider);
    final res = await ref
        .read(tier2DigitalKeyRepositoryProvider)
        .escalateThreeTierFallback(
          bookingId: state.bookingId,
          failedTier: failedTier,
          failureReason: failureReason,
          techSlaMinutes: config.tier2TechSupportSlaMinutes,
        );
    if (!ref.mounted) {
      return false;
    }

    return res.when(
      success: (ticket) {
        state = state.copyWith(
          isBusy: false,
          activeFallbackTicket: ticket,
          statusMessage:
              'Đã kích hoạt ${ticket.tier.labelVi} (Phiếu kỹ thuật ${ticket.techSupportTicketId} · SLA <= ${ticket.techSlaMinutes}p).',
        );
        return true;
      },
      failure: (err) {
        state = state.copyWith(isBusy: false, errorMessage: err.message);
        return false;
      },
    );
  }

  /// Trả xe Offline dưới tầng hầm:
  /// Kiểm tra 16+ điểm Check-out + ODO/%SoC -> Ký phần cứng + dấu thời gian đơn điệu -> Khóa BLE + ACK -> Lưu Drift.
  Future<bool> executeOfflineBasementReturn({
    required int capturedPointCount,
    required int checkInOdoKm,
    required int checkOutOdoKm,
    double? evSocPercent,
    int? fuelLevelPercent,
    List<String> photoMediaIds = const <String>[],
  }) async {
    final config = ref.read(systemConfigProvider);
    final preCheck = _offlineReturnValidator.validatePreSign(
      capturedPointCount: capturedPointCount,
      minRequiredPoints: config.minHandoverPoints,
      checkInOdoKm: checkInOdoKm,
      checkOutOdoKm: checkOutOdoKm,
    );
    final preError = preCheck.when(
      success: (_) => null,
      failure: (f) => f.message,
    );
    if (preError != null) {
      state = state.copyWith(errorMessage: preError);
      return false;
    }

    state = state.copyWith(isBusy: true, clearError: true);
    final repo = ref.read(tier2DigitalKeyRepositoryProvider);
    var token =
        state.offlineToken ??
        await repo.loadCachedOfflineToken(state.bookingId);
    if (token == null) {
      final fetched = await repo.prefetchAndStoreOfflineToken(
        bookingId: state.bookingId,
        vehicleId: state.vehicleId,
        iotBoxId: state.iotBoxId,
      );
      if (!ref.mounted) {
        return false;
      }
      token = fetched.when(success: (t) => t, failure: (_) => null);
    }
    if (token == null) {
      state = state.copyWith(
        isBusy: false,
        errorMessage: 'Thiếu Offline Access Token để khóa xe tầng hầm.',
      );
      return false;
    }

    final signedRes = await repo.signAndLockOfflineBasementReturn(
      bookingId: state.bookingId,
      vehicleId: state.vehicleId,
      iotBoxId: state.iotBoxId,
      token: token,
      capturedPointCount: capturedPointCount,
      photoMediaIds: photoMediaIds,
      odoKm: checkOutOdoKm,
      evSocPercent: evSocPercent,
      fuelLevelPercent: fuelLevelPercent,
    );
    if (!ref.mounted) {
      return false;
    }

    return signedRes.when(
      success: (bundle) {
        final bundleCheck = _offlineReturnValidator.validateSignedBundle(
          bundle,
        );
        final bundleErr = bundleCheck.when(
          success: (_) => null,
          failure: (f) => f.message,
        );
        if (bundleErr != null) {
          state = state.copyWith(isBusy: false, errorMessage: bundleErr);
          return false;
        }
        state = state.copyWith(
          isBusy: false,
          offlineToken: token,
          doorLocked: true,
          offlineReturnBundle: bundle,
          statusMessage:
              'Đã ký phần cứng gói trả xe ($capturedPointCount điểm, ODO $checkOutOdoKm km), khóa cửa BLE & lưu SQLite chờ đồng bộ WORM.',
        );
        return true;
      },
      failure: (err) {
        state = state.copyWith(isBusy: false, errorMessage: err.message);
        return false;
      },
    );
  }

  /// Đồng bộ gói trả xe tầng hầm đã ký phần cứng từ `drift` lên WORM khi có mạng trở lại.
  Future<bool> syncOfflineBasementReturn() async {
    final existing = state.offlineReturnBundle;
    if (existing == null) {
      state = state.copyWith(
        errorMessage: 'Chưa có gói trả xe tầng hầm cần đồng bộ.',
      );
      return false;
    }
    state = state.copyWith(isBusy: true, clearError: true);
    final res = await ref
        .read(tier2DigitalKeyRepositoryProvider)
        .syncOfflineBasementReturnToWorm(existing);
    if (!ref.mounted) {
      return false;
    }

    return res.when(
      success: (synced) {
        state = state.copyWith(
          isBusy: false,
          offlineReturnBundle: synced,
          statusMessage:
              'Đã đồng bộ WORM & xác minh chữ ký phần cứng lúc ${synced.wormSyncedAtUtc?.toIso8601String()}.',
        );
        return true;
      },
      failure: (err) {
        state = state.copyWith(isBusy: false, errorMessage: err.message);
        return false;
      },
    );
  }
}

final tier2DigitalKeyNotifierProvider = NotifierProvider.autoDispose
    .family<Tier2DigitalKeyNotifier, Tier2DigitalKeyUiState, String>(
      Tier2DigitalKeyNotifier.new,
    );
