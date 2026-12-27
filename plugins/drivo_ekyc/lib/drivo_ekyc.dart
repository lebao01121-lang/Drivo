import 'package:flutter/services.dart';
import 'package:meta/meta.dart';

import 'src/ekyc_api.g.dart';

export 'src/ekyc_api.g.dart';

/// EventChannel phát tiến trình đọc chip NFC:
/// - CCCD: 0% -> 25% -> 60% -> 85% -> 100%
/// - ICAO 9303 e-Passport (V2.0): 0% -> 20% MRZ -> 50% BAC/PACE -> 80% Passive Auth -> 100% Liveness
const String kDrivoEkycProgressChannel = 'vn.drivo.plugins/drivo_ekyc/progress';

@immutable
class EkycProgressEvent {
  const EkycProgressEvent({
    required this.sessionId,
    required this.progressPercent,
    required this.stage,
    required this.messageVi,
    required this.timestampEpochMs,
    this.messageEn = '',
  });

  factory EkycProgressEvent.fromMap(Map<Object?, Object?> map) {
    final int stageIndex = (map['stageIndex'] as num?)?.toInt() ?? 0;
    final EkycStage resolvedStage =
        stageIndex >= 0 && stageIndex < EkycStage.values.length
        ? EkycStage.values[stageIndex]
        : EkycStage.idle;
    return EkycProgressEvent(
      sessionId: map['sessionId'] as String? ?? '',
      progressPercent: (map['progressPercent'] as num?)?.toInt() ?? 0,
      stage: resolvedStage,
      messageVi: map['messageVi'] as String? ?? '',
      messageEn: map['messageEn'] as String? ?? '',
      timestampEpochMs: (map['timestampEpochMs'] as num?)?.toInt() ?? 0,
    );
  }

  final String sessionId;
  final int progressPercent;
  final EkycStage stage;
  final String messageVi;
  final String messageEn;
  final int timestampEpochMs;
}

/// Lớp bọc Dart chuẩn cho plugin native `drivo_ekyc` (V2.0: CCCD NFC + ICAO 9303 e-Passport + GPLX OCR).
class DrivoEkyc {
  DrivoEkyc({EkycHostApi? hostApi, EventChannel? progressChannel})
    : _hostApi = hostApi ?? EkycHostApi(),
      _progressChannel =
          progressChannel ?? const EventChannel(kDrivoEkycProgressChannel);

  final EkycHostApi _hostApi;
  final EventChannel _progressChannel;

  Future<NfcHardwareStatus> checkNfcAvailability() {
    return _hostApi.checkNfcAvailability();
  }

  Future<bool> hasNfcHardware() {
    return _hostApi.isNfcSupported();
  }

  Future<bool> isNfcSupported() {
    return _hostApi.isNfcSupported();
  }

  Future<EkycSessionResult> startCccdNfcAndLiveness(EkycStartRequest request) {
    return _hostApi.startCccdNfcAndLiveness(request);
  }

  Future<PassportIcaoSessionResult> startPassportIcaoNfcAndLiveness(
    PassportIcaoStartRequest request,
  ) {
    return _hostApi.startPassportIcaoNfcAndLiveness(request);
  }

  Future<DriverLicenseOcrResult> scanDriverLicense(String sessionId) {
    return _hostApi.scanDriverLicense(sessionId);
  }

  Future<void> cancelActiveSession() {
    return _hostApi.cancelActiveSession();
  }

  Stream<EkycProgressEvent> watchProgress() {
    return _progressChannel.receiveBroadcastStream().map((Object? raw) {
      if (raw is Map<Object?, Object?>) {
        return EkycProgressEvent.fromMap(raw);
      }
      return const EkycProgressEvent(
        sessionId: '',
        progressPercent: 0,
        stage: EkycStage.idle,
        messageVi: '',
        timestampEpochMs: 0,
      );
    });
  }
}
