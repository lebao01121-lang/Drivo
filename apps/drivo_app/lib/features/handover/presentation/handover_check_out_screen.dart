import 'dart:async';

import 'package:drivo_core/drivo_core.dart';
import 'package:drivo_design_system/drivo_design_system.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/config/feature_flags_provider.dart';
import '../../../shared/domain/session_state.dart';
import '../../ev/presentation/ev_soc_settlement_widget.dart';
import '../application/handover_controller.dart';
import '../domain/entities/handover_entities.dart';
import 'handover_report_card.dart';
import 'widgets/handover_visual_widgets.dart';

/// Màn hình Bàn giao Trả xe Check-out (`IN_PROGRESS -> SETTLEMENT_WINDOW_24H` hoặc `DISPUTED`, Sprints 5 & 8).
///
/// Thiết kế chuẩn nhận diện DRIVO (`#00A9C6`, `#0F2336`, `#10B981`):
/// - Thanh tiến độ [DrivoHandoverChecklistProgress] & bản vẽ đối chiếu [DrivoVehicleDamageMapArtwork].
/// - Đối chiếu song song 16+ điểm với ảnh Check-in và Sổ hư hại lũy kế.
/// - OCR táp-lô on-device, nhập ODO / nhiên liệu / %SoC EV / vệ sinh / ETC kèm chứng từ.
/// - Bảng kê quyết toán phụ phí có trần (`BR-03`) & hoàn cọc ngay + ký OTP 6 số.
class HandoverCheckOutScreen extends ConsumerStatefulWidget {
  const HandoverCheckOutScreen({
    required this.bookingId,
    this.vehicleId = 'veh_hcmc_001',
    this.rentalDays = 3,
    this.checkInOdoKm = 24500,
    this.checkInFuelPercent = 80,
    this.checkInEvSocPercent = 85,
    this.evBatteryCapacityKwh = 87.7,
    this.isElectricVehicle = false,
    this.dailyBaseRate = const Money.vnd(900000),
    this.depositGuarantee = const Money.vnd(15000000),
    super.key,
  });

  final String bookingId;
  final String vehicleId;
  final int rentalDays;
  final int checkInOdoKm;
  final int checkInFuelPercent;
  final double checkInEvSocPercent;
  final double evBatteryCapacityKwh;
  final bool isElectricVehicle;
  final Money dailyBaseRate;
  final Money depositGuarantee;

  @override
  ConsumerState<HandoverCheckOutScreen> createState() =>
      _HandoverCheckOutScreenState();
}

class _HandoverCheckOutScreenState
    extends ConsumerState<HandoverCheckOutScreen> {
  final TextEditingController _odoOutCtrl = TextEditingController();
  final TextEditingController _energyOutCtrl = TextEditingController();
  final TextEditingController _rangeOutCtrl = TextEditingController(
    text: '290',
  );
  final TextEditingController _cleaningCtrl = TextEditingController(text: '0');
  final TextEditingController _etcCtrl = TextEditingController(text: '0');
  final TextEditingController _disputeReasonCtrl = TextEditingController();
  final TextEditingController _otpCtrl = TextEditingController();

  bool _hasSurchargeEvidence = false;
  bool _hasDispute = false;
  String? _selectedDamageZone;
  late final DateTime _scheduledReturnUtc;

  @override
  void initState() {
    super.initState();
    _scheduledReturnUtc = DateTime.now().toUtc();
    _odoOutCtrl.text = (widget.checkInOdoKm + 950).toString();
    _energyOutCtrl.text = widget.isElectricVehicle
        ? '70'
        : widget.checkInFuelPercent.toString();

    WidgetsBinding.instance.addPostFrameCallback((_) {
      final activeRole = ref.read(sessionProvider).activeRole;
      unawaited(
        ref
            .read(
              handoverControllerProvider((
                bookingId: widget.bookingId,
                handoverType: HandoverType.checkOut,
                activeRole: activeRole,
              )).notifier,
            )
            .initialize(
              vehicleId: widget.vehicleId,
              dailyBaseRate: widget.dailyBaseRate,
              bookingStatusApi: 'IN_PROGRESS',
            ),
      );
    });
  }

  @override
  void dispose() {
    _odoOutCtrl.dispose();
    _energyOutCtrl.dispose();
    _rangeOutCtrl.dispose();
    _cleaningCtrl.dispose();
    _etcCtrl.dispose();
    _disputeReasonCtrl.dispose();
    _otpCtrl.dispose();
    super.dispose();
  }

  CheckoutSettlementInput? _buildInput(HandoverUiState state) {
    final cfg = state.surchargeConfig;
    if (cfg == null) {
      return null;
    }
    final odoOut = int.tryParse(_odoOutCtrl.text.trim()) ?? widget.checkInOdoKm;
    final energyOut = double.tryParse(_energyOutCtrl.text.trim());
    final cleaning = int.tryParse(_cleaningCtrl.text.trim()) ?? 0;
    final etc = int.tryParse(_etcCtrl.text.trim()) ?? 0;

    return CheckoutSettlementInput(
      bookingId: widget.bookingId,
      rentalDays: widget.rentalDays,
      scheduledReturnAtUtc: _scheduledReturnUtc,
      actualReturnAtUtc: DateTime.now().toUtc(),
      checkInOdoKm: widget.checkInOdoKm,
      checkOutOdoKm: odoOut,
      isElectricVehicle: widget.isElectricVehicle,
      depositGuarantee: widget.depositGuarantee,
      config: cfg,
      checkInFuelPercent: widget.isElectricVehicle
          ? null
          : widget.checkInFuelPercent,
      checkOutFuelPercent: widget.isElectricVehicle ? null : energyOut?.round(),
      evBatteryCapacityKwh: widget.isElectricVehicle
          ? widget.evBatteryCapacityKwh
          : null,
      checkInEvSocPercent: widget.isElectricVehicle
          ? widget.checkInEvSocPercent
          : null,
      checkOutEvSocPercent: widget.isElectricVehicle ? energyOut : null,
      requestedCleaningFee: Money.vnd(cleaning),
      etcTolls: Money.vnd(etc),
      hasSurchargeEvidence: _hasSurchargeEvidence,
      hasDispute: _hasDispute,
      disputeReason: _hasDispute ? _disputeReasonCtrl.text.trim() : null,
    );
  }

  @override
  Widget build(BuildContext context) {
    final activeRole = ref.watch(sessionProvider).activeRole;
    final key = (
      bookingId: widget.bookingId,
      handoverType: HandoverType.checkOut,
      activeRole: activeRole,
    );
    final state = ref.watch(handoverControllerProvider(key));
    final controller = ref.read(handoverControllerProvider(key).notifier);
    final flags = ref.watch(featureFlagsProvider);
    final summary = state.settlementPreview;
    final capturedCodes = state.photos.map((p) => p.checkpointCode).toSet();

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.dark.copyWith(
        statusBarColor: Colors.transparent,
      ),
      child: Scaffold(
        backgroundColor: DrivoCheckoutTokens.surfaceWhite,
        appBar: buildDrivoHandoverAppBar(
          title: 'Trả xe Check-out đối chiếu',
          subtitle: '#${widget.bookingId}',
          badgeLabel: _hasDispute
              ? 'Bất đồng'
              : state.allRequired16PointsCaptured
              ? 'Đủ 16/16 điểm'
              : '${state.capturedUniquePointCount}/16 điểm',
          badgeTone: _hasDispute
              ? DrivoNoticeTone.danger
              : state.allRequired16PointsCaptured
              ? DrivoNoticeTone.emerald
              : DrivoNoticeTone.info,
          badgeIcon: _hasDispute
              ? Icons.gavel_rounded
              : Icons.compare_arrows_rounded,
        ),
        body: SingleChildScrollView(
          key: const Key('checkout_scroll_list'),
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              // 1. Thanh tiến độ đối chiếu 16+ điểm
              DrivoHandoverChecklistProgress(
                key: const Key('checkout_checklist_progress'),
                capturedPoints: state.capturedUniquePointCount,
                requiredPoints: HandoverCheckpoint.required16Points.length,
                subtitle:
                    'Đối chiếu WORM SHA-256 · Đã lưu: ${state.uploadedWormCount}/${state.photos.length} ảnh trả xe',
              ),
              const SizedBox(height: 12),

              // 2. Sơ đồ bản vẽ kiểm tra xe tương tác
              HandoverDamageMapSection(
                capturedCheckpointCodes: capturedCodes,
                selectedZone: _selectedDamageZone,
                onZoneToggle: (zone) =>
                    setState(() => _selectedDamageZone = zone),
                title: 'Sơ đồ đối chiếu ngoại thất & nội thất',
              ),
              const SizedBox(height: 12),

              // 3. Banner WORM + GPS minh bạch
              const DrivoTrustNoticeBanner(
                tone: DrivoNoticeTone.emerald,
                icon: Icons.verified_user_outlined,
                title: 'Chứng cứ trả xe khóa WORM SHA-256 & GPS thực tế',
                message: 'Ảnh Check-out được đối chiếu song song với bộ ảnh Check-in và Sổ hư hại lũy kế làm căn cứ quyết toán 24 giờ.',
              ),

              if (state.statusBanner != null) ...<Widget>[
                const SizedBox(height: 10),
                DrivoTrustNoticeBanner(
                  tone: DrivoNoticeTone.info,
                  title: 'Trạng thái Check-out',
                  message: state.statusBanner!,
                ),
              ],
              if (state.errorMessage != null) ...<Widget>[
                const SizedBox(height: 10),
                DrivoTrustNoticeBanner(
                  tone: DrivoNoticeTone.danger,
                  title: 'Cần bổ sung trước khi xác nhận',
                  message: state.errorMessage!,
                ),
              ],

              const SizedBox(height: 12),

              // 4. Thẻ Biên bản Bàn giao nguyên vẹn (Alchemist Golden)
              HandoverFramedReportCard(
                child: HandoverReportCard(
                  bookingCode: widget.bookingId,
                  handoverType: HandoverType.checkOut,
                  capturedPoints: state.capturedUniquePointCount,
                  odoKm:
                      int.tryParse(_odoOutCtrl.text.trim()) ??
                      widget.checkInOdoKm,
                  energyLabel: widget.isElectricVehicle
                      ? 'Pin EV: ${_energyOutCtrl.text.trim()}% SoC'
                      : 'Nhiên liệu: ${_energyOutCtrl.text.trim()}%',
                  sha256Preview: state.photos.isNotEmpty
                      ? '${state.photos.last.sha256Hash.substring(0, 14)}...'
                      : 'Chưa có ảnh trả xe',
                  serverTimestampLabel: state.photos.isNotEmpty
                      ? state.photos.last.serverAdjustedUtc.toIso8601String()
                      : 'Chờ đồng bộ WORM',
                  isMockedGps: state.hasAnyMockedGps,
                  totalSurcharge: summary?.totalSurcharge ?? Money.zero,
                  depositRefundNow: summary?.depositRefundNow,
                  fineHold30d: summary?.fineHold30d,
                ),
              ),

              if (flags.isTier2IotKeylessEnabled) ...<Widget>[
                const SizedBox(height: 12),
                DrivoSectionCard(
                  key: const Key('checkout_offline_basement_return_banner'),
                  title: 'Trả xe Offline dưới tầng hầm (Tier-2 BLE)',
                  subtitle: 'Ký phần cứng gói Check-out 16+ điểm, khóa cửa BLE & tự đồng bộ WORM khi có mạng.',
                  icon: Icons.key_outlined,
                  child: SizedBox(
                    width: double.infinity,
                    child: FilledButton.tonalIcon(
                      key: const Key('checkout_open_digital_key_btn'),
                      onPressed: () => context.push(
                        '/trips/${widget.bookingId}/digital-key',
                      ),
                      style: FilledButton.styleFrom(
                        backgroundColor: DrivoCheckoutTokens.iceTintBg,
                        foregroundColor: DrivoCheckoutTokens.deepNavy,
                        minimumSize: const Size(double.infinity, 42),
                        shape: const StadiumBorder(),
                        textStyle: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      icon: const Icon(
                        Icons.bluetooth_connected_rounded,
                        size: 18,
                        color: DrivoCheckoutTokens.electricTealDark,
                      ),
                      label: const Text('Mở Chìa khóa số'),
                    ),
                  ),
                ),
              ],

              const SizedBox(height: 14),

              // 5. Đối chiếu song song 16+ điểm Check-in ⇄ Check-out
              Row(
                children: <Widget>[
                  Expanded(
                    child: Text(
                      '1. Đối chiếu song song 16+ điểm Check-in ⇄ Check-out (${state.capturedUniquePointCount}/16)',
                      style: const TextStyle(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w800,
                        color: DrivoCheckoutTokens.deepNavy,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              for (final point in HandoverCheckpoint.required16Points)
                _buildComparisonRow(state, controller, point),

              if (widget.isElectricVehicle) ...<Widget>[
                const SizedBox(height: 12),
                EvSocSettlementWidget(bookingId: widget.bookingId),
              ],

              const SizedBox(height: 12),

              // 6. OCR Táp-lô On-device & Phụ phí có trần (BR-03)
              DrivoSectionCard(
                key: const Key('checkout_dashboard_ocr_card'),
                title: '2. OCR Táp-lô On-device & Phụ phí có trần (BR-03)',
                subtitle: 'Xác nhận chỉ số ODO, năng lượng và phụ phí phát sinh có chứng từ minh bạch',
                icon: Icons.document_scanner_outlined,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: <Widget>[
                        OutlinedButton.icon(
                          key: const Key('checkout_run_dashboard_ocr_button'),
                          onPressed: state.isRunningOcr
                              ? null
                              : () async {
                                  final targetOdo = widget.checkInOdoKm + 960;
                                  final suggestion = await controller
                                      .runDashboardOcr(
                                        isElectricVehicle:
                                            widget.isElectricVehicle,
                                        recognizedTextHint:
                                            widget.isElectricVehicle
                                            ? 'ODO $targetOdo km · SoC 69% · Range 288 km'
                                            : 'ODO $targetOdo km · Fuel 75%',
                                      );
                                  if (suggestion == null || !mounted) {
                                    return;
                                  }
                                  setState(() {
                                    if (suggestion.suggestedOdoKm != null) {
                                      _odoOutCtrl.text = suggestion
                                          .suggestedOdoKm
                                          .toString();
                                    }
                                    if (widget.isElectricVehicle &&
                                        suggestion.suggestedEvSocPercent !=
                                            null) {
                                      _energyOutCtrl.text = suggestion
                                          .suggestedEvSocPercent!
                                          .toStringAsFixed(0);
                                    } else if (!widget.isElectricVehicle &&
                                        suggestion.suggestedFuelPercent !=
                                            null) {
                                      _energyOutCtrl.text = suggestion
                                          .suggestedFuelPercent
                                          .toString();
                                    }
                                    if (suggestion.suggestedRangeKm != null) {
                                      _rangeOutCtrl.text = suggestion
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
                          key: const Key('checkout_confirm_ocr_button'),
                          onPressed: () {
                            final odo =
                                int.tryParse(_odoOutCtrl.text.trim()) ?? -1;
                            final energy = double.tryParse(
                              _energyOutCtrl.text.trim(),
                            );
                            final range = int.tryParse(
                              _rangeOutCtrl.text.trim(),
                            );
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
                                ? 'Đã xác nhận OCR trả xe'
                                : 'Xác nhận OCR trả xe',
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
                          'Gợi ý OCR: ${state.dashboardOcrSuggestion!.rawRecognizedText}',
                          key: const Key('checkout_ocr_suggestion_text'),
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
                            key: const Key('checkout_odo_field'),
                            controller: _odoOutCtrl,
                            keyboardType: TextInputType.number,
                            decoration:
                                DrivoCheckoutTokens.floatingInputDecoration(
                                  labelText:
                                      'ODO trả (nhận: ${widget.checkInOdoKm})',
                                ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: TextField(
                            key: const Key('checkout_energy_field'),
                            controller: _energyOutCtrl,
                            keyboardType: TextInputType.number,
                            decoration:
                                DrivoCheckoutTokens.floatingInputDecoration(
                                  labelText: widget.isElectricVehicle
                                      ? '%SoC trả xe'
                                      : 'Nhiên liệu trả (%)',
                                ),
                          ),
                        ),
                      ],
                    ),
                    if (widget.isElectricVehicle) ...<Widget>[
                      const SizedBox(height: 10),
                      TextField(
                        key: const Key('checkout_range_field'),
                        controller: _rangeOutCtrl,
                        keyboardType: TextInputType.number,
                        decoration: DrivoCheckoutTokens.floatingInputDecoration(
                          labelText: 'Quãng đường còn lại Range (km)',
                          prefixIcon: const Icon(
                            Icons.ev_station_outlined,
                            size: 19,
                            color: DrivoCheckoutTokens.emeraldDark,
                          ),
                        ),
                      ),
                    ],
                    const SizedBox(height: 10),
                    Row(
                      children: <Widget>[
                        Expanded(
                          child: TextField(
                            key: const Key('checkout_cleaning_field'),
                            controller: _cleaningCtrl,
                            keyboardType: TextInputType.number,
                            decoration:
                                DrivoCheckoutTokens.floatingInputDecoration(
                                  labelText: 'Phí vệ sinh (VNĐ)',
                                ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: TextField(
                            key: const Key('checkout_etc_field'),
                            controller: _etcCtrl,
                            keyboardType: TextInputType.number,
                            decoration:
                                DrivoCheckoutTokens.floatingInputDecoration(
                                  labelText: 'Cầu đường ETC (VNĐ)',
                                ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Material(
                      color: _hasSurchargeEvidence
                          ? DrivoCheckoutTokens.emeraldSoftBg
                          : DrivoCheckoutTokens.surfaceMuted,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                        side: BorderSide(
                          color: _hasSurchargeEvidence
                              ? DrivoCheckoutTokens.emeraldSoftBorder
                              : DrivoCheckoutTokens.cardBorder,
                        ),
                      ),
                      clipBehavior: Clip.antiAlias,
                      child: CheckboxListTile(
                        key: const Key('checkout_evidence_checkbox'),
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 2,
                        ),
                        dense: true,
                        activeColor: DrivoCheckoutTokens.electricTeal,
                        checkColor: DrivoCheckoutTokens.surfaceWhite,
                        title: const Text(
                          'Đã đính kèm ảnh/biên lai chứng minh phụ phí (bắt buộc khi có vệ sinh/ETC)',
                          style: TextStyle(
                            fontSize: 12.2,
                            fontWeight: FontWeight.w600,
                            color: DrivoCheckoutTokens.deepNavy,
                          ),
                        ),
                        value: _hasSurchargeEvidence,
                        onChanged: (v) =>
                            setState(() => _hasSurchargeEvidence = v ?? false),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Material(
                      color: _hasDispute
                          ? DrivoCheckoutTokens.dangerSoftBg
                          : DrivoCheckoutTokens.surfaceMuted,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                        side: BorderSide(
                          color: _hasDispute
                              ? DrivoCheckoutTokens.dangerSoftBorder
                              : DrivoCheckoutTokens.cardBorder,
                        ),
                      ),
                      clipBehavior: Clip.antiAlias,
                      child: SwitchListTile(
                        key: const Key('checkout_dispute_switch'),
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 2,
                        ),
                        activeThumbColor: DrivoCheckoutTokens.dangerRed,
                        title: const Text(
                          'Có bất đồng lúc trả xe (chuyển DISPUTED & đóng băng cọc)',
                          style: TextStyle(
                            fontSize: 12.4,
                            fontWeight: FontWeight.w700,
                            color: DrivoCheckoutTokens.deepNavy,
                          ),
                        ),
                        value: _hasDispute,
                        onChanged: (v) => setState(() => _hasDispute = v),
                      ),
                    ),
                    if (_hasDispute) ...<Widget>[
                      const SizedBox(height: 10),
                      TextField(
                        key: const Key('checkout_dispute_reason_field'),
                        controller: _disputeReasonCtrl,
                        maxLines: 2,
                        decoration: DrivoCheckoutTokens.floatingInputDecoration(
                          labelText: 'Mô tả lý do bất đồng',
                          hintText:
                              'Ghi rõ vị trí hư hại hoặc khoản chênh lệch',
                        ),
                      ),
                    ],
                    const SizedBox(height: 12),
                    FilledButton.tonalIcon(
                      key: const Key('checkout_preview_settlement_button'),
                      onPressed: () {
                        final input = _buildInput(state);
                        if (input != null) {
                          controller.previewCheckOutSettlement(input);
                        }
                      },
                      style: FilledButton.styleFrom(
                        backgroundColor: DrivoCheckoutTokens.iceTintBg,
                        foregroundColor: DrivoCheckoutTokens.deepNavy,
                        minimumSize: const Size(double.infinity, 44),
                        shape: const StadiumBorder(),
                        textStyle: const TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      icon: const Icon(
                        Icons.receipt_long_outlined,
                        size: 18,
                        color: DrivoCheckoutTokens.electricTealDark,
                      ),
                      label: const Text('Tính bảng kê quyết toán & Hoàn cọc'),
                    ),
                  ],
                ),
              ),

              if (summary != null) ...<Widget>[
                const SizedBox(height: 12),
                DrivoSectionCard(
                  key: const Key('checkout_settlement_card'),
                  title: 'Bảng kê quyết toán sau chuyến',
                  subtitle:
                      'Trạng thái tiếp theo: ${summary.resultingBookingStatusApi}',
                  icon: Icons.calculate_outlined,
                  trailing: DrivoTripStatusPill(
                    label: summary.hasDispute ? 'DISPUTED' : 'Đối soát 24h',
                    tone: summary.hasDispute
                        ? DrivoNoticeTone.danger
                        : DrivoNoticeTone.emerald,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      _settlementRow(
                        'Quãng đường thực tế (vượt ${summary.overKm} km)',
                        summary.overKmFee.format(),
                      ),
                      _settlementRow(
                        'Phí trả trễ (${summary.lateMinutes} phút)',
                        summary.lateFee.format(),
                      ),
                      _settlementRow(
                        'Phí nhiên liệu / Pin EV',
                        summary.fuelOrEvFee.format(),
                      ),
                      _settlementRow(
                        'Phí vệ sinh (có trần)',
                        summary.cleaningFeeCapped.format(),
                      ),
                      _settlementRow(
                        'Cầu đường ETC',
                        summary.etcTolls.format(),
                      ),
                      const Divider(
                        height: 16,
                        color: DrivoCheckoutTokens.cardBorder,
                      ),
                      _settlementRow(
                        'Tổng phụ phí (Total_Surcharge)',
                        summary.totalSurcharge.format(),
                        bold: true,
                      ),
                      _settlementRow(
                        'Cọc bảo đảm chuyến',
                        summary.depositGuarantee.format(),
                      ),
                      _settlementRow(
                        'Giữ lại đối soát phạt nguội <=30 ngày (Fine_Hold_30d)',
                        summary.fineHold30d.format(),
                      ),
                      const Divider(
                        height: 16,
                        color: DrivoCheckoutTokens.cardBorder,
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 8,
                        ),
                        decoration: BoxDecoration(
                          color: DrivoCheckoutTokens.emeraldSoftBg,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                            color: DrivoCheckoutTokens.emeraldSoftBorder,
                          ),
                        ),
                        child: _settlementRow(
                          'Hoàn cọc ngay (Deposit_Refund_Now)',
                          summary.depositRefundNow.format(),
                          bold: true,
                          valueColor: DrivoCheckoutTokens.emeraldDark,
                        ),
                      ),
                    ],
                  ),
                ),
              ],

              const SizedBox(height: 12),

              // 7. Ký OTP xác nhận Check-out
              DrivoSectionCard(
                title: '3. Ký OTP hoàn tất bàn giao trả xe',
                subtitle: 'Chuyển sang khung đối soát 24h hoặc đóng băng cọc nếu có tranh chấp',
                icon: Icons.verified_outlined,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    TextField(
                      key: const Key('checkout_otp_field'),
                      controller: _otpCtrl,
                      keyboardType: TextInputType.number,
                      maxLength: 6,
                      decoration: DrivoCheckoutTokens.floatingInputDecoration(
                        labelText: 'Mã OTP 6 số xác nhận Check-out',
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
                      buttonKey: const Key('checkout_submit_button'),
                      icon: _hasDispute
                          ? Icons.gavel_rounded
                          : Icons.assignment_turned_in_rounded,
                      label: _hasDispute
                          ? 'Báo cáo tranh chấp lúc Check-out (-> DISPUTED)'
                          : 'Xác nhận Check-out (-> SETTLEMENT_WINDOW_24H)',
                      onPressed: state.isBusy
                          ? null
                          : () {
                              final input = _buildInput(state);
                              if (input == null) {
                                return;
                              }
                              unawaited(
                                controller.submitCheckOut(
                                  input: input,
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

  Widget _buildComparisonRow(
    HandoverUiState state,
    HandoverController controller,
    HandoverCheckpoint point,
  ) {
    final checkInPhoto = state.checkInReferenceFor(point.code);
    final checkOutPhoto = state.latestPhotoFor(point.code);
    final zone = mapCheckpointCodeToDamageZone(point.code);
    final isHighlightedZone =
        _selectedDamageZone != null && _selectedDamageZone == zone;

    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: isHighlightedZone
              ? DrivoCheckoutTokens.iceTintBg
              : checkOutPhoto != null
              ? DrivoCheckoutTokens.emeraldSoftBg
              : DrivoCheckoutTokens.surfaceWhite,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: isHighlightedZone
                ? DrivoCheckoutTokens.electricTeal
                : checkOutPhoto != null
                ? DrivoCheckoutTokens.emeraldSoftBorder
                : DrivoCheckoutTokens.cardBorder,
            width: isHighlightedZone ? 1.4 : 1.0,
          ),
        ),
        child: Padding(
          padding: const EdgeInsets.all(11),
          child: Row(
            children: <Widget>[
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      '${point.index}. ${point.titleVi}',
                      style: const TextStyle(
                        fontSize: 13.2,
                        fontWeight: FontWeight.w800,
                        color: DrivoCheckoutTokens.deepNavy,
                        height: 1.2,
                      ),
                    ),
                    const SizedBox(height: 5),
                    Wrap(
                      spacing: 10,
                      runSpacing: 3,
                      children: <Widget>[
                        Text(
                          checkInPhoto != null
                              ? 'Check-in: ${checkInPhoto.sha256Hash.substring(0, 8)}...'
                              : 'Check-in: Mẫu đối chiếu',
                          style: const TextStyle(
                            fontSize: 11.2,
                            fontWeight: FontWeight.w500,
                            color: DrivoCheckoutTokens.bodySlate,
                          ),
                        ),
                        Text(
                          checkOutPhoto != null
                              ? 'Check-out: ${checkOutPhoto.sha256Hash.substring(0, 8)}...'
                              : 'Check-out: Chưa chụp',
                          style: TextStyle(
                            fontSize: 11.2,
                            fontWeight: FontWeight.w700,
                            color: checkOutPhoto != null
                                ? DrivoCheckoutTokens.emeraldDark
                                : DrivoCheckoutTokens.mutedGray,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              FilledButton.tonalIcon(
                key: Key('checkout_capture_${point.code}'),
                onPressed: state.isCapturing
                    ? null
                    : () => unawaited(
                        controller.capturePoint(
                          checkpointCode: point.code,
                          isElectricVehicle: widget.isElectricVehicle,
                        ),
                      ),
                style: FilledButton.styleFrom(
                  backgroundColor: checkOutPhoto != null
                      ? DrivoCheckoutTokens.surfaceWhite
                      : DrivoCheckoutTokens.iceTintBg,
                  foregroundColor: checkOutPhoto != null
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
                      color: checkOutPhoto != null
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
                  checkOutPhoto != null
                      ? Icons.check_circle_outline
                      : Icons.compare_rounded,
                  size: 16,
                ),
                label: Text(checkOutPhoto != null ? 'Chụp lại' : 'Đối chiếu'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _settlementRow(
    String label,
    String value, {
    bool bold = false,
    Color? valueColor,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Expanded(
            child: Text(
              label,
              style: TextStyle(
                fontSize: 12.4,
                fontWeight: bold ? FontWeight.w800 : FontWeight.w500,
                color: bold
                    ? DrivoCheckoutTokens.deepNavy
                    : DrivoCheckoutTokens.bodySlate,
              ),
            ),
          ),
          const SizedBox(width: 8),
          Text(
            value,
            style: TextStyle(
              fontSize: bold ? 13 : 12.4,
              fontWeight: bold ? FontWeight.w800 : FontWeight.w700,
              color: valueColor ?? DrivoCheckoutTokens.deepNavy,
            ),
          ),
        ],
      ),
    );
  }
}
