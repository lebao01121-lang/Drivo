import 'dart:async';

import 'package:drivo_core/drivo_core.dart';
import 'package:drivo_design_system/drivo_design_system.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../shared/domain/session_state.dart';
import '../application/handover_controller.dart';
import '../domain/entities/handover_entities.dart';
import 'handover_report_card.dart';
import 'widgets/handover_visual_widgets.dart';

/// Màn hình Bàn giao Nhận xe Check-in (`READY_FOR_HANDOVER -> IN_PROGRESS`, Sprints 5 & 8).
///
/// Thiết kế chuẩn nhận diện DRIVO (`#00A9C6`, `#0F2336`, `#10B981`):
/// - Thanh tiến độ [DrivoHandoverChecklistProgress] (`captured/16 điểm`) và
///   sơ đồ bản vẽ xe tương tác [DrivoVehicleDamageMapArtwork].
/// - Chặn thư viện máy (chỉ camera trực tiếp), watermark Isolate + SHA-256 + GPS + lưu nháp Drift tầng hầm.
/// - Quét QR chuyến & Face-check, quay video 30–60s watermark native, OCR táp-lô on-device,
///   checklist giấy tờ & ký xác nhận OTP 6 chữ số.
class HandoverCheckInScreen extends ConsumerStatefulWidget {
  const HandoverCheckInScreen({
    required this.bookingId,
    this.vehicleId = 'veh_hcmc_001',
    this.bookingStatusApi = 'READY_FOR_HANDOVER',
    this.dailyBaseRate = const Money.vnd(900000),
    this.isElectricVehicle = false,
    super.key,
  });

  final String bookingId;
  final String vehicleId;
  final String bookingStatusApi;
  final Money dailyBaseRate;
  final bool isElectricVehicle;

  @override
  ConsumerState<HandoverCheckInScreen> createState() =>
      _HandoverCheckInScreenState();
}

class _HandoverCheckInScreenState extends ConsumerState<HandoverCheckInScreen> {
  final TextEditingController _qrCtrl = TextEditingController();
  final TextEditingController _odoCtrl = TextEditingController(text: '24500');
  final TextEditingController _energyCtrl = TextEditingController(text: '85');
  final TextEditingController _rangeCtrl = TextEditingController(text: '350');
  final TextEditingController _otpCtrl = TextEditingController();
  String? _selectedDamageZone;

  @override
  void initState() {
    super.initState();
    _qrCtrl.text = 'QR-${widget.bookingId.toUpperCase()}';
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final activeRole = ref.read(sessionProvider).activeRole;
      unawaited(
        ref
            .read(
              handoverControllerProvider((
                bookingId: widget.bookingId,
                handoverType: HandoverType.checkIn,
                activeRole: activeRole,
              )).notifier,
            )
            .initialize(
              vehicleId: widget.vehicleId,
              dailyBaseRate: widget.dailyBaseRate,
              bookingStatusApi: widget.bookingStatusApi,
            ),
      );
    });
  }

  @override
  void dispose() {
    _qrCtrl.dispose();
    _odoCtrl.dispose();
    _energyCtrl.dispose();
    _rangeCtrl.dispose();
    _otpCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final activeRole = ref.watch(sessionProvider).activeRole;
    final key = (
      bookingId: widget.bookingId,
      handoverType: HandoverType.checkIn,
      activeRole: activeRole,
    );
    final state = ref.watch(handoverControllerProvider(key));
    final controller = ref.read(handoverControllerProvider(key).notifier);
    final capturedCodes = state.photos.map((p) => p.checkpointCode).toSet();

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.dark.copyWith(
        statusBarColor: Colors.transparent,
      ),
      child: Scaffold(
        backgroundColor: DrivoCheckoutTokens.surfaceWhite,
        appBar: buildDrivoHandoverAppBar(
          title: 'Nhận xe Check-in 16+ điểm',
          subtitle: '#${widget.bookingId}',
          badgeLabel: state.allRequired16PointsCaptured
              ? 'Đủ 16/16 điểm'
              : '${state.capturedUniquePointCount}/16 điểm',
          badgeTone: state.allRequired16PointsCaptured
              ? DrivoNoticeTone.emerald
              : DrivoNoticeTone.info,
          badgeIcon: state.allRequired16PointsCaptured
              ? Icons.verified_rounded
              : Icons.photo_camera_outlined,
        ),
        body: SingleChildScrollView(
          key: const Key('checkin_scroll_list'),
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              // 1. Thanh tiến độ 16+ điểm chuẩn DRIVO
              DrivoHandoverChecklistProgress(
                key: const Key('checkin_checklist_progress'),
                capturedPoints: state.capturedUniquePointCount,
                requiredPoints: HandoverCheckpoint.required16Points.length,
                subtitle:
                    'Đã khóa WORM: ${state.uploadedWormCount}/${state.photos.length} ảnh · '
                    '${state.hasAnyMockedGps ? "Cảnh báo GPS giả lập" : "GPS & SHA-256 xác thực"}',
              ),
              const SizedBox(height: 12),

              // 2. Sơ đồ bản vẽ kiểm tra xe tương tác
              HandoverDamageMapSection(
                capturedCheckpointCodes: capturedCodes,
                selectedZone: _selectedDamageZone,
                onZoneToggle: (zone) =>
                    setState(() => _selectedDamageZone = zone),
                title: 'Sơ đồ góc chụp & Sổ hư hại lũy kế',
              ),
              const SizedBox(height: 12),

              // 3. Banner WORM SHA-256 + GPS & chế độ mất sóng tầng hầm
              const DrivoTrustNoticeBanner(
                key: Key('handover_camera_only_notice'),
                tone: DrivoNoticeTone.emerald,
                icon: Icons.no_photography_outlined,
                title: 'Chỉ chụp trực tiếp từ Camera · Chặn thư viện máy',
                message: 'Mọi ảnh xử lý trên Dart Isolate (<= 2048px, watermark Contract ID + giờ server + GPS + isMocked) & băm SHA-256.',
              ),
              const SizedBox(height: 10),
              DrivoSectionCard(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 6,
                ),
                child: Column(
                  children: <Widget>[
                    SwitchListTile(
                      key: const Key('handover_basement_offline_switch'),
                      contentPadding: EdgeInsets.zero,
                      activeThumbColor: DrivoCheckoutTokens.electricTeal,
                      title: const Text(
                        'Chế độ mất sóng tầng hầm (Lưu nháp Drift)',
                        style: TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w700,
                          color: DrivoCheckoutTokens.deepNavy,
                        ),
                      ),
                      subtitle: Text(
                        'Đã khóa WORM: ${state.uploadedWormCount}/${state.photos.length} ảnh',
                        style: const TextStyle(
                          fontSize: 12,
                          color: DrivoCheckoutTokens.bodySlate,
                        ),
                      ),
                      value: state.isBasementOfflineMode,
                      onChanged: (v) =>
                          unawaited(controller.setBasementOfflineMode(v)),
                    ),
                    if (state.photos.length > state.uploadedWormCount &&
                        !state.isBasementOfflineMode)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: SizedBox(
                          width: double.infinity,
                          child: OutlinedButton.icon(
                            key: const Key('handover_sync_queue_button'),
                            onPressed: state.isSyncingQueue
                                ? null
                                : () => unawaited(
                                    controller.syncPendingUploads(),
                                  ),
                            style: OutlinedButton.styleFrom(
                              foregroundColor: DrivoCheckoutTokens.deepNavy,
                              side: const BorderSide(
                                color: DrivoCheckoutTokens.electricTeal,
                              ),
                              shape: const StadiumBorder(),
                            ),
                            icon: const Icon(
                              Icons.cloud_upload_outlined,
                              size: 18,
                            ),
                            label: const Text('Đồng bộ hàng đợi WORM ngay'),
                          ),
                        ),
                      ),
                  ],
                ),
              ),

              if (state.statusBanner != null) ...<Widget>[
                const SizedBox(height: 10),
                DrivoTrustNoticeBanner(
                  tone: DrivoNoticeTone.info,
                  title: 'Trạng thái bàn giao',
                  message: state.statusBanner!,
                ),
              ],
              if (state.errorMessage != null) ...<Widget>[
                const SizedBox(height: 10),
                DrivoTrustNoticeBanner(
                  tone: DrivoNoticeTone.danger,
                  title: 'Cần kiểm tra trước khi tiếp tục',
                  message: state.errorMessage!,
                ),
              ],

              const SizedBox(height: 12),

              // 4. Thẻ Biên bản Bàn giao nguyên vẹn (Alchemist Golden)
              HandoverFramedReportCard(
                child: HandoverReportCard(
                  bookingCode: widget.bookingId,
                  handoverType: HandoverType.checkIn,
                  capturedPoints: state.capturedUniquePointCount,
                  odoKm: int.tryParse(_odoCtrl.text.trim()) ?? 0,
                  energyLabel: widget.isElectricVehicle
                      ? 'Pin EV: ${_energyCtrl.text.trim()}% SoC'
                      : 'Nhiên liệu: ${_energyCtrl.text.trim()}%',
                  sha256Preview: state.photos.isNotEmpty
                      ? '${state.photos.last.sha256Hash.substring(0, 14)}...'
                      : 'Chưa có ảnh WORM',
                  serverTimestampLabel: state.photos.isNotEmpty
                      ? state.photos.last.serverAdjustedUtc.toIso8601String()
                      : 'Đồng bộ giờ máy chủ UTC+7',
                  isMockedGps: state.hasAnyMockedGps,
                  videoSha256Preview: state.shortVideo != null
                      ? '${state.shortVideo!.sha256Hash.substring(0, 14)}...'
                      : null,
                ),
              ),

              const SizedBox(height: 12),

              // 5. Bước 1: Quét QR chuyến & Face-check trực tiếp
              DrivoSectionCard(
                key: const Key('checkin_face_check_card'),
                title: 'Bước 1: Quét QR chuyến & So khớp Face-check',
                subtitle: 'Đối chiếu trực tiếp khuôn mặt với hồ sơ eKYC NFC',
                icon: Icons.face_retouching_natural,
                trailing: state.faceCheck?.matched == true
                    ? const DrivoTripStatusPill(
                        label: 'Đạt eKYC',
                        tone: DrivoNoticeTone.emerald,
                        icon: Icons.verified_rounded,
                      )
                    : null,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    TextField(
                      key: const Key('checkin_qr_input'),
                      controller: _qrCtrl,
                      decoration: DrivoCheckoutTokens.floatingInputDecoration(
                        labelText: 'Mã QR chuyến đi',
                        hintText: 'QR-BK-...',
                        prefixIcon: const Icon(
                          Icons.qr_code_scanner_rounded,
                          size: 20,
                          color: DrivoCheckoutTokens.electricTealDark,
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                    FilledButton.tonalIcon(
                      key: const Key('checkin_verify_face_button'),
                      onPressed: state.isBusy
                          ? null
                          : () => unawaited(
                              controller.verifyQrFaceCheck(_qrCtrl.text),
                            ),
                      style: FilledButton.styleFrom(
                        backgroundColor: state.faceCheck?.matched == true
                            ? DrivoCheckoutTokens.emeraldBadgeBg
                            : DrivoCheckoutTokens.iceTintBg,
                        foregroundColor: state.faceCheck?.matched == true
                            ? DrivoCheckoutTokens.emeraldDark
                            : DrivoCheckoutTokens.deepNavy,
                        minimumSize: const Size(double.infinity, 44),
                        shape: const StadiumBorder(),
                        textStyle: const TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      icon: Icon(
                        state.faceCheck?.matched == true
                            ? Icons.verified_rounded
                            : Icons.face_retouching_natural,
                        size: 18,
                      ),
                      label: Text(
                        state.faceCheck?.matched == true
                            ? 'Face-check ĐẠT (khớp eKYC NFC)'
                            : 'Thực hiện Face-check trực tiếp',
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 14),

              // 6. Bước 2: Danh sách 16+ điểm chụp dẫn hướng & Sổ hư hại lũy kế
              Row(
                children: <Widget>[
                  const Expanded(
                    child: Text(
                      'Bước 2: Chụp đủ 16+ điểm dẫn hướng & Sổ hư hại',
                      style: TextStyle(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w800,
                        color: DrivoCheckoutTokens.deepNavy,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  DrivoTripStatusPill(
                    label: '${state.capturedUniquePointCount}/16',
                    tone: state.allRequired16PointsCaptured
                        ? DrivoNoticeTone.emerald
                        : DrivoNoticeTone.info,
                  ),
                ],
              ),
              const SizedBox(height: 8),
              for (final point in HandoverCheckpoint.required16Points)
                _buildCheckpointTile(state, controller, point),

              const SizedBox(height: 12),

              // 7. Bước 3: Video ngắn 30–60s Watermark Native (Sprint 8)
              DrivoSectionCard(
                key: const Key('checkin_sprint8_video_card'),
                title: 'Bước 3: Video ngắn 30–60s Watermark Native',
                subtitle: 'Plugin native drivo_media_watermark · Băm SHA-256 & tải kho WORM',
                icon: Icons.videocam_outlined,
                trailing: state.shortVideo != null
                    ? const DrivoTripStatusPill(
                        label: 'Đã ký SHA-256',
                        tone: DrivoNoticeTone.emerald,
                        icon: Icons.check_circle_rounded,
                      )
                    : null,
                child: SizedBox(
                  width: double.infinity,
                  child: FilledButton.tonalIcon(
                    key: const Key('checkin_record_short_video_button'),
                    onPressed: state.isBusy
                        ? null
                        : () => unawaited(
                            controller.processShortVideo(
                              inputVideoPath:
                                  'camera://walkaround_${widget.bookingId}.mp4',
                              durationSeconds: 45,
                            ),
                          ),
                    style: FilledButton.styleFrom(
                      backgroundColor: DrivoCheckoutTokens.iceTintBg,
                      foregroundColor: DrivoCheckoutTokens.deepNavy,
                      minimumSize: const Size(double.infinity, 44),
                      shape: const StadiumBorder(),
                      textStyle: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    icon: const Icon(
                      Icons.videocam_outlined,
                      size: 18,
                      color: DrivoCheckoutTokens.electricTealDark,
                    ),
                    label: Text(
                      state.shortVideo != null
                          ? 'Video ${state.shortVideo!.durationSeconds}s đã watermark (${state.shortVideo!.uploadState.labelVi})'
                          : 'Quay & Đóng Watermark Video 45 giây',
                    ),
                  ),
                ),
              ),

              const SizedBox(height: 12),

              // 8. Bước 4: OCR Táp-lô On-device, Giấy tờ & Ký OTP
              DrivoSectionCard(
                key: const Key('checkin_dashboard_ocr_card'),
                title: 'Bước 4: OCR Táp-lô, Giấy tờ & Ký OTP',
                subtitle: 'Xử lý OCR cục bộ ngay trên thiết bị · Xác nhận 1 chạm trước khi khóa biên bản',
                icon: Icons.document_scanner_outlined,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: <Widget>[
                        OutlinedButton.icon(
                          key: const Key('checkin_run_dashboard_ocr_button'),
                          onPressed: state.isRunningOcr
                              ? null
                              : () async {
                                  final suggestion = await controller
                                      .runDashboardOcr(
                                        isElectricVehicle:
                                            widget.isElectricVehicle,
                                        recognizedTextHint:
                                            widget.isElectricVehicle
                                            ? 'ODO 24520 km · SoC 84% · Range 352 km'
                                            : 'ODO 24520 km · Fuel 82%',
                                      );
                                  if (suggestion == null || !mounted) {
                                    return;
                                  }
                                  setState(() {
                                    if (suggestion.suggestedOdoKm != null) {
                                      _odoCtrl.text = suggestion.suggestedOdoKm
                                          .toString();
                                    }
                                    if (widget.isElectricVehicle &&
                                        suggestion.suggestedEvSocPercent !=
                                            null) {
                                      _energyCtrl.text = suggestion
                                          .suggestedEvSocPercent!
                                          .toStringAsFixed(0);
                                    } else if (!widget.isElectricVehicle &&
                                        suggestion.suggestedFuelPercent !=
                                            null) {
                                      _energyCtrl.text = suggestion
                                          .suggestedFuelPercent
                                          .toString();
                                    }
                                    if (suggestion.suggestedRangeKm != null) {
                                      _rangeCtrl.text = suggestion
                                          .suggestedRangeKm
                                          .toString();
                                    }
                                  });
                                },
                          style: OutlinedButton.styleFrom(
                            foregroundColor: DrivoCheckoutTokens.deepNavy,
                            side: const BorderSide(
                              color: DrivoCheckoutTokens.electricTeal,
                            ),
                            shape: const StadiumBorder(),
                          ),
                          icon: const Icon(
                            Icons.document_scanner_outlined,
                            size: 17,
                          ),
                          label: const Text('Quét OCR táp-lô (On-device)'),
                        ),
                        FilledButton.tonalIcon(
                          key: const Key('checkin_confirm_ocr_button'),
                          onPressed: () {
                            final odo =
                                int.tryParse(_odoCtrl.text.trim()) ?? -1;
                            final energy = double.tryParse(
                              _energyCtrl.text.trim(),
                            );
                            final range = int.tryParse(_rangeCtrl.text.trim());
                            controller.confirmDashboardOcrValues(
                              odoKm: odo,
                              isElectricVehicle: widget.isElectricVehicle,
                              evSocPercent: widget.isElectricVehicle
                                  ? energy
                                  : null,
                              rangeKm: widget.isElectricVehicle ? range : null,
                              fuelPercent: widget.isElectricVehicle
                                  ? null
                                  : energy?.round(),
                            );
                          },
                          style: FilledButton.styleFrom(
                            backgroundColor:
                                state.dashboardOcrSuggestion?.userConfirmed ==
                                    true
                                ? DrivoCheckoutTokens.emeraldBadgeBg
                                : DrivoCheckoutTokens.iceTintBg,
                            foregroundColor:
                                state.dashboardOcrSuggestion?.userConfirmed ==
                                    true
                                ? DrivoCheckoutTokens.emeraldDark
                                : DrivoCheckoutTokens.deepNavy,
                            shape: const StadiumBorder(),
                          ),
                          icon: Icon(
                            state.dashboardOcrSuggestion?.userConfirmed == true
                                ? Icons.check_circle_rounded
                                : Icons.touch_app_outlined,
                            size: 17,
                          ),
                          label: Text(
                            state.dashboardOcrSuggestion?.userConfirmed == true
                                ? 'Đã xác nhận chỉ số OCR'
                                : 'Xác nhận chỉ số OCR',
                          ),
                        ),
                      ],
                    ),
                    if (state.dashboardOcrSuggestion != null) ...<Widget>[
                      const SizedBox(height: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 7,
                        ),
                        decoration: BoxDecoration(
                          color: DrivoCheckoutTokens.iceTintBg,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: const Color(0xFF99E2EE)),
                        ),
                        child: Text(
                          'Gợi ý OCR (${(state.dashboardOcrSuggestion!.confidence * 100).round()}%): '
                          '${state.dashboardOcrSuggestion!.rawRecognizedText}',
                          key: const Key('checkin_ocr_suggestion_text'),
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: DrivoCheckoutTokens.electricTealDark,
                          ),
                        ),
                      ),
                    ],
                    const SizedBox(height: 12),
                    Row(
                      children: <Widget>[
                        Expanded(
                          child: TextField(
                            key: const Key('checkin_odo_field'),
                            controller: _odoCtrl,
                            keyboardType: TextInputType.number,
                            decoration:
                                DrivoCheckoutTokens.floatingInputDecoration(
                                  labelText: 'ODO nhận xe (km)',
                                ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: TextField(
                            key: const Key('checkin_energy_field'),
                            controller: _energyCtrl,
                            keyboardType: TextInputType.number,
                            decoration:
                                DrivoCheckoutTokens.floatingInputDecoration(
                                  labelText: widget.isElectricVehicle
                                      ? '%SoC pin EV'
                                      : 'Nhiên liệu (%)',
                                ),
                          ),
                        ),
                      ],
                    ),
                    if (widget.isElectricVehicle) ...<Widget>[
                      const SizedBox(height: 10),
                      TextField(
                        key: const Key('checkin_range_field'),
                        controller: _rangeCtrl,
                        keyboardType: TextInputType.number,
                        decoration: DrivoCheckoutTokens.floatingInputDecoration(
                          labelText: 'Quãng đường ước tính Range (km)',
                          prefixIcon: const Icon(
                            Icons.ev_station_outlined,
                            size: 19,
                            color: DrivoCheckoutTokens.emeraldDark,
                          ),
                        ),
                      ),
                    ],
                    const SizedBox(height: 12),
                    const Text(
                      'Checklist giấy tờ & phụ kiện bàn giao',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w800,
                        color: DrivoCheckoutTokens.deepNavy,
                      ),
                    ),
                    const SizedBox(height: 6),
                    for (final doc in state.documents)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 6),
                        child: Material(
                          color: doc.checked
                              ? DrivoCheckoutTokens.emeraldSoftBg
                              : DrivoCheckoutTokens.surfaceMuted,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10),
                            side: BorderSide(
                              color: doc.checked
                                  ? DrivoCheckoutTokens.emeraldSoftBorder
                                  : DrivoCheckoutTokens.cardBorder,
                            ),
                          ),
                          clipBehavior: Clip.antiAlias,
                          child: CheckboxListTile(
                            key: Key('checkin_doc_${doc.code}'),
                            dense: true,
                            contentPadding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 2,
                            ),
                            activeColor: DrivoCheckoutTokens.electricTeal,
                            checkColor: DrivoCheckoutTokens.surfaceWhite,
                            value: doc.checked,
                            onChanged: (_) =>
                                controller.toggleDocumentChecked(doc.code),
                            title: Text(
                              doc.labelVi,
                              style: const TextStyle(
                                fontSize: 12.2,
                                fontWeight: FontWeight.w600,
                                color: DrivoCheckoutTokens.deepNavy,
                              ),
                            ),
                          ),
                        ),
                      ),
                    const SizedBox(height: 8),
                    TextField(
                      key: const Key('checkin_otp_field'),
                      controller: _otpCtrl,
                      keyboardType: TextInputType.number,
                      maxLength: 6,
                      decoration: DrivoCheckoutTokens.floatingInputDecoration(
                        labelText: 'Mã OTP 6 số xác nhận Check-in',
                        hintText: 'Nhập 6 chữ số OTP',
                        prefixIcon: const Icon(
                          Icons.pin_outlined,
                          size: 20,
                          color: DrivoCheckoutTokens.electricTealDark,
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                    DrivoGradientPillButton(
                      buttonKey: const Key('checkin_submit_button'),
                      icon: Icons.verified_user_rounded,
                      label: 'Ký Biên bản Check-in (Bắt đầu chuyến)',
                      onPressed: state.isBusy
                          ? null
                          : () {
                              final odo =
                                  int.tryParse(_odoCtrl.text.trim()) ?? -1;
                              final energy = double.tryParse(
                                _energyCtrl.text.trim(),
                              );
                              unawaited(
                                controller.submitCheckIn(
                                  odoKm: odo,
                                  fuelPercent: widget.isElectricVehicle
                                      ? null
                                      : energy?.round(),
                                  evSocPercent: widget.isElectricVehicle
                                      ? energy
                                      : null,
                                  otpCode: _otpCtrl.text,
                                ),
                              );
                            },
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildCheckpointTile(
    HandoverUiState state,
    HandoverController controller,
    HandoverCheckpoint point,
  ) {
    final photo = state.latestPhotoFor(point.code);
    final damages = state.damagesFor(point.code);
    final zone = mapCheckpointCodeToDamageZone(point.code);
    final isHighlightedZone =
        _selectedDamageZone != null && _selectedDamageZone == zone;

    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: isHighlightedZone
              ? DrivoCheckoutTokens.iceTintBg
              : photo != null
              ? DrivoCheckoutTokens.emeraldSoftBg
              : DrivoCheckoutTokens.surfaceWhite,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: isHighlightedZone
                ? DrivoCheckoutTokens.electricTeal
                : photo != null
                ? DrivoCheckoutTokens.emeraldSoftBorder
                : DrivoCheckoutTokens.cardBorder,
            width: isHighlightedZone ? 1.4 : 1.0,
          ),
        ),
        child: Padding(
          padding: const EdgeInsets.all(11),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: <Widget>[
                  Container(
                    width: 26,
                    height: 26,
                    decoration: BoxDecoration(
                      color: photo != null
                          ? DrivoCheckoutTokens.emeraldGreen
                          : DrivoCheckoutTokens.surfaceMuted,
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: photo != null
                            ? DrivoCheckoutTokens.emeraldGreen
                            : DrivoCheckoutTokens.outlineBorder,
                      ),
                    ),
                    alignment: Alignment.center,
                    child: photo != null
                        ? const Icon(
                            Icons.check_rounded,
                            size: 15,
                            color: DrivoCheckoutTokens.surfaceWhite,
                          )
                        : Text(
                            '${point.index}',
                            style: const TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w800,
                              color: DrivoCheckoutTokens.deepNavy,
                            ),
                          ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          point.titleVi,
                          style: const TextStyle(
                            fontSize: 13.2,
                            fontWeight: FontWeight.w800,
                            color: DrivoCheckoutTokens.deepNavy,
                            height: 1.2,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          point.guidanceVi,
                          style: const TextStyle(
                            fontSize: 11.5,
                            color: DrivoCheckoutTokens.bodySlate,
                            height: 1.3,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  FilledButton.tonalIcon(
                    key: Key('checkin_capture_${point.code}'),
                    onPressed: state.isCapturing
                        ? null
                        : () => unawaited(
                            controller.capturePoint(
                              checkpointCode: point.code,
                              isElectricVehicle: widget.isElectricVehicle,
                            ),
                          ),
                    style: FilledButton.styleFrom(
                      backgroundColor: photo != null
                          ? DrivoCheckoutTokens.surfaceWhite
                          : DrivoCheckoutTokens.iceTintBg,
                      foregroundColor: photo != null
                          ? DrivoCheckoutTokens.emeraldDark
                          : DrivoCheckoutTokens.deepNavy,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 6,
                      ),
                      minimumSize: const Size(0, 34),
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      shape: StadiumBorder(
                        side: BorderSide(
                          color: photo != null
                              ? DrivoCheckoutTokens.emeraldSoftBorder
                              : const Color(0xFF99E2EE),
                        ),
                      ),
                      textStyle: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    icon: Icon(
                      photo != null
                          ? Icons.check_circle_outline
                          : Icons.photo_camera_outlined,
                      size: 16,
                    ),
                    label: Text(photo != null ? 'Chụp lại' : 'Chụp'),
                  ),
                ],
              ),
              if (damages.isNotEmpty) ...<Widget>[
                const SizedBox(height: 7),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: DrivoCheckoutTokens.warningAmberBg,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                      color: DrivoCheckoutTokens.warningAmberBorder,
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        'Sổ hư hại lũy kế (${damages.length} vết cũ):',
                        style: const TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w800,
                          color: DrivoCheckoutTokens.warningAmberText,
                        ),
                      ),
                      for (final dmg in damages)
                        Text(
                          '• ${dmg.descriptionVi}',
                          style: const TextStyle(
                            fontSize: 11.5,
                            color: DrivoCheckoutTokens.warningAmberText,
                          ),
                        ),
                    ],
                  ),
                ),
              ],
              if (photo != null) ...<Widget>[
                const SizedBox(height: 6),
                Text(
                  '${photo.uploadState.labelVi} · ${photo.width}x${photo.height}px · '
                  'SHA-256: ${photo.sha256Hash.substring(0, 12)}...',
                  style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: DrivoCheckoutTokens.emeraldDark,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
