import 'dart:async';

import 'package:drivo_design_system/drivo_design_system.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../shared/domain/session_state.dart';
import '../application/trip_support_controller.dart';
import '../domain/entities/trip_support_entities.dart';
import 'renter_gps_privacy_card.dart';

/// Màn hình Nút SOS Khẩn cấp 24/7 trong chuyến (`IN_PROGRESS`, Sprint 6).
///
/// Bất biến:
/// - Chỉ thu GPS foreground ngay tại thời điểm bấm nút (KHÔNG vị trí nền).
/// - KHÔNG có tính năng ngắt máy xe từ xa (`SosAlertEntity.remoteEngineCutoffSupported == false`).
class TripSosScreen extends ConsumerStatefulWidget {
  const TripSosScreen({
    required this.bookingId,
    this.bookingStatusApi = 'IN_PROGRESS',
    super.key,
  });

  final String bookingId;
  final String bookingStatusApi;

  @override
  ConsumerState<TripSosScreen> createState() => _TripSosScreenState();
}

class _TripSosScreenState extends ConsumerState<TripSosScreen> {
  final TextEditingController _notesCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final activeRole = ref.read(sessionProvider).activeRole;
      final notifier = ref.read(
        tripSupportControllerProvider((
          bookingId: widget.bookingId,
          activeRole: activeRole,
        )).notifier,
      );
      unawaited(notifier.loadPolicy());
      unawaited(notifier.loadGpsPrivacyState());
    });
  }

  @override
  void dispose() {
    _notesCtrl.dispose();
    super.dispose();
  }

  IconData _iconForIncident(SosIncidentType type) => switch (type) {
    SosIncidentType.breakdownFlatTire => Icons.build_circle_outlined,
    SosIncidentType.minorScrape => Icons.minor_crash_outlined,
    SosIncidentType.majorAccident => Icons.car_crash_outlined,
    SosIncidentType.policeImpound => Icons.local_police_outlined,
  };

  @override
  Widget build(BuildContext context) {
    final activeRole = ref.watch(sessionProvider).activeRole;
    final key = (bookingId: widget.bookingId, activeRole: activeRole);
    final state = ref.watch(tripSupportControllerProvider(key));
    final controller = ref.read(tripSupportControllerProvider(key).notifier);
    final hotline = state.policy?.hotline247Number ?? '1900-636-899';

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.dark.copyWith(
        statusBarColor: Colors.transparent,
      ),
      child: Scaffold(
        backgroundColor: DrivoCheckoutTokens.surfaceWhite,
        appBar: AppBar(
          backgroundColor: DrivoCheckoutTokens.surfaceWhite,
          foregroundColor: DrivoCheckoutTokens.deepNavy,
          surfaceTintColor: Colors.transparent,
          elevation: 0,
          scrolledUnderElevation: 0,
          centerTitle: false,
          iconTheme: const IconThemeData(color: DrivoCheckoutTokens.deepNavy),
          bottom: const PreferredSize(
            preferredSize: Size.fromHeight(1),
            child: Divider(
              height: 1,
              thickness: 1,
              color: DrivoCheckoutTokens.cardBorder,
            ),
          ),
          title: Text(
            'SOS Khẩn cấp 24/7 · ${widget.bookingId}',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 15.5,
              fontWeight: FontWeight.w800,
              color: DrivoCheckoutTokens.deepNavy,
            ),
          ),
          actions: const <Widget>[
            Padding(
              padding: EdgeInsets.only(right: 12),
              child: DrivoTripStatusPill(
                label: '24/7',
                tone: DrivoNoticeTone.danger,
                icon: Icons.emergency_outlined,
              ),
            ),
          ],
        ),
        body: ListView(
          key: const Key('sos_screen_scroll'),
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
          children: <Widget>[
            _buildEmergencyHeroCard(context, hotline),
            const SizedBox(height: 14),
            DrivoSectionCard(
              title: '1. Chọn loại sự cố',
              subtitle: 'Phân loại chính xác giúp trung tâm điều phối cứu hộ & DNBH nhanh hơn',
              icon: Icons.report_problem_outlined,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  for (final type in SosIncidentType.values)
                    _buildIncidentOption(
                      type: type,
                      selected: state.selectedIncidentType == type,
                      onTap: () => controller.selectIncidentType(type),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            const DrivoSectionCard(
              key: Key('sos_safety_guidance_card'),
              title: 'Hướng dẫn an toàn hiện trường',
              icon: Icons.health_and_safety_outlined,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  _SafetyStepRow(
                    stepNumber: '1',
                    text: 'Đưa xe vào vị trí an toàn, bật đèn cảnh báo khẩn cấp và đặt vật cảnh báo phản quang.',
                  ),
                  SizedBox(height: 8),
                  _SafetyStepRow(
                    stepNumber: '2',
                    text: 'Chụp ảnh hiện trường rõ biển số, vị trí xung quanh và điểm va chạm (nếu có).',
                  ),
                  SizedBox(height: 8),
                  _SafetyStepRow(
                    stepNumber: '3',
                    text: 'Bấm gửi SOS 24/7 để chia sẻ GPS foreground tức thời tới Chủ xe và Trung tâm điều phối Drivo.',
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            DrivoSectionCard(
              title: '2. Mô tả tình trạng & Ảnh hiện trường',
              icon: Icons.camera_alt_outlined,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  TextField(
                    key: const Key('sos_description_field'),
                    controller: _notesCtrl,
                    maxLines: 3,
                    style: const TextStyle(
                      fontSize: 13.5,
                      color: DrivoCheckoutTokens.bodyDark,
                    ),
                    decoration: DrivoCheckoutTokens.floatingInputDecoration(
                      labelText:
                          'Mô tả nhanh tình trạng xe & vị trí hiện trường',
                      hintText: 'VD: Xe thủng lốp sau bên phải tại làn dừng khẩn cấp...',
                    ),
                  ),
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: <Widget>[
                      OutlinedButton.icon(
                        key: const Key('sos_attach_photo_button'),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: DrivoCheckoutTokens.deepNavy,
                          side: const BorderSide(
                            color: DrivoCheckoutTokens.electricTeal,
                          ),
                          backgroundColor: DrivoCheckoutTokens.iceTintBg,
                          shape: const StadiumBorder(),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 10,
                          ),
                          textStyle: const TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        onPressed: () {
                          final nextIdx = state.scenePhotoPaths.length + 1;
                          controller.attachScenePhoto(
                            'camera://sos_scene_${widget.bookingId}_$nextIdx.jpg',
                          );
                        },
                        icon: const Icon(
                          Icons.add_a_photo_outlined,
                          size: 17,
                          color: DrivoCheckoutTokens.electricTealDark,
                        ),
                        label: Text(
                          'Đính kèm ảnh hiện trường (${state.scenePhotoPaths.length})',
                        ),
                      ),
                    ],
                  ),
                  if (state.scenePhotoPaths.isNotEmpty) ...<Widget>[
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: <Widget>[
                        for (var i = 0; i < state.scenePhotoPaths.length; i++)
                          DrivoTripStatusPill(
                            label: 'Ảnh hiện trường #${i + 1}',
                            tone: DrivoNoticeTone.emerald,
                            icon: Icons.photo_camera_back_outlined,
                          ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 16),
            DecoratedBox(
              decoration: ShapeDecoration(
                shape: const StadiumBorder(),
                color: state.isBusy
                    ? DrivoCheckoutTokens.mutedGray
                    : DrivoCheckoutTokens.dangerRed,
                shadows: state.isBusy
                    ? null
                    : const <BoxShadow>[
                        BoxShadow(
                          color: Color(0x38DC2626),
                          blurRadius: 14,
                          offset: Offset(0, 5),
                        ),
                      ],
              ),
              child: FilledButton.icon(
                key: const Key('sos_trigger_button'),
                style: FilledButton.styleFrom(
                  backgroundColor: Colors.transparent,
                  disabledBackgroundColor: Colors.transparent,
                  foregroundColor: DrivoCheckoutTokens.surfaceWhite,
                  disabledForegroundColor: DrivoCheckoutTokens.surfaceWhite
                      .withValues(alpha: 0.9),
                  elevation: 0,
                  shadowColor: Colors.transparent,
                  minimumSize: const Size(double.infinity, 52),
                  shape: const StadiumBorder(),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 20,
                    vertical: 14,
                  ),
                  textStyle: const TextStyle(
                    fontSize: 14.5,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.3,
                  ),
                ),
                onPressed: state.isBusy
                    ? null
                    : () => unawaited(
                        controller.triggerSos(
                          bookingStatusApi: widget.bookingStatusApi,
                          description: _notesCtrl.text,
                        ),
                      ),
                icon: const Icon(Icons.sos_rounded, size: 22),
                label: Text(
                  state.isBusy
                      ? 'Đang gửi cảnh báo khẩn cấp...'
                      : 'GỬI CẢNH BÁO SOS 24/7 NGAY',
                ),
              ),
            ),
            if (state.errorMessage != null) ...<Widget>[
              const SizedBox(height: 12),
              DrivoTrustNoticeBanner(
                tone: DrivoNoticeTone.danger,
                title: 'Không thể gửi cảnh báo SOS',
                message: state.errorMessage!,
              ),
            ],
            if (state.lastSosAlert != null) ...<Widget>[
              const SizedBox(height: 14),
              _buildAlertConfirmationCard(state.lastSosAlert!),
            ],
            const SizedBox(height: 16),
            RenterGpsPrivacySection(bookingId: widget.bookingId),
          ],
        ),
      ),
    );
  }

  Widget _buildEmergencyHeroCard(BuildContext context, String hotline) {
    return Container(
      key: const Key('sos_emergency_hero_card'),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: DrivoCheckoutTokens.dangerSoftBg,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: DrivoCheckoutTokens.dangerSoftBorder,
          width: 1.4,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: const Color(0xFFFEE2E2),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: DrivoCheckoutTokens.dangerSoftBorder,
                  ),
                ),
                alignment: Alignment.center,
                child: const Icon(
                  Icons.shield_rounded,
                  size: 24,
                  color: DrivoCheckoutTokens.dangerRed,
                ),
              ),
              const SizedBox(width: 12),
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      'Hỗ trợ khẩn cấp 24/7 & Cứu hộ',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                        color: Color(0xFF991B1B),
                        height: 1.25,
                      ),
                    ),
                    SizedBox(height: 4),
                    Text(
                      'Khi bấm SOS, ứng dụng ghi nhận GPS foreground tại thời điểm bấm, đính kèm ảnh hiện trường và gửi cảnh báo tức thời tới Chủ xe & Trung tâm vận hành Drivo.',
                      style: TextStyle(
                        fontSize: 12.5,
                        color: DrivoCheckoutTokens.bodyDark,
                        height: 1.4,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              key: const Key('sos_hotline_button'),
              style: FilledButton.styleFrom(
                backgroundColor: DrivoCheckoutTokens.surfaceWhite,
                foregroundColor: DrivoCheckoutTokens.dangerRed,
                elevation: 0,
                side: const BorderSide(
                  color: DrivoCheckoutTokens.dangerSoftBorder,
                  width: 1.2,
                ),
                shape: const StadiumBorder(),
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 11,
                ),
                textStyle: const TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w800,
                ),
              ),
              onPressed: () {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text(
                      'Đang kết nối Hotline khẩn cấp 24/7: $hotline',
                    ),
                  ),
                );
              },
              icon: const Icon(Icons.call_rounded, size: 18),
              label: Text('Gọi $hotline · Điều phối cứu hộ 24/7'),
            ),
          ),
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            decoration: BoxDecoration(
              color: DrivoCheckoutTokens.surfaceWhite.withValues(alpha: 0.78),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: DrivoCheckoutTokens.dangerSoftBorder),
            ),
            child: const Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Padding(
                  padding: EdgeInsets.only(top: 1),
                  child: Icon(
                    Icons.verified_user_outlined,
                    size: 16,
                    color: DrivoCheckoutTokens.dangerRed,
                  ),
                ),
                SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Quy chuẩn an toàn: Hệ thống không hỗ trợ và nghiêm cấm ngắt động cơ từ xa khi xe đang vận hành.',
                    key: Key('sos_no_remote_cutoff_notice'),
                    style: TextStyle(
                      fontSize: 11.8,
                      fontWeight: FontWeight.w700,
                      color: Color(0xFF991B1B),
                      height: 1.35,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildIncidentOption({
    required SosIncidentType type,
    required bool selected,
    required VoidCallback onTap,
  }) {
    final borderColor = selected
        ? DrivoCheckoutTokens.dangerRed
        : DrivoCheckoutTokens.cardBorder;
    final bgColor = selected
        ? DrivoCheckoutTokens.dangerSoftBg
        : DrivoCheckoutTokens.surfaceWhite;

    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Material(
        color: bgColor,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: BorderSide(color: borderColor, width: selected ? 1.5 : 1),
        ),
        child: InkWell(
          key: Key('sos_incident_${type.apiValue}'),
          borderRadius: BorderRadius.circular(12),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Padding(
                  padding: const EdgeInsets.only(top: 1),
                  child: Icon(
                    _iconForIncident(type),
                    size: 20,
                    color: selected
                        ? DrivoCheckoutTokens.dangerRed
                        : DrivoCheckoutTokens.bodySlate,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        type.labelVi,
                        style: TextStyle(
                          fontSize: 13.5,
                          fontWeight: selected
                              ? FontWeight.w800
                              : FontWeight.w600,
                          color: selected
                              ? const Color(0xFF991B1B)
                              : DrivoCheckoutTokens.deepNavy,
                        ),
                      ),
                      if (type.triggersImpoundStatus) ...<Widget>[
                        const SizedBox(height: 5),
                        const DrivoTripStatusPill(
                          label: 'SOP tạm giữ / DNBH (ACCIDENT_IMPOUNDED) & đóng băng cọc',
                          tone: DrivoNoticeTone.warning,
                          icon: Icons.gavel_outlined,
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Icon(
                  selected
                      ? Icons.radio_button_checked_rounded
                      : Icons.radio_button_off_rounded,
                  size: 20,
                  color: selected
                      ? DrivoCheckoutTokens.dangerRed
                      : DrivoCheckoutTokens.outlineBorder,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildAlertConfirmationCard(SosAlertEntity alert) {
    final isImpounded = alert.resultingBookingStatusApi == 'ACCIDENT_IMPOUNDED';
    return DrivoSectionCard(
      key: const Key('sos_alert_confirmation_card'),
      title: 'Cảnh báo SOS đã phát · ${alert.alertId}',
      subtitle: 'Đã thông báo realtime cho Chủ xe & Trung tâm vận hành 24/7',
      icon: Icons.check_circle_outline_rounded,
      trailing: DrivoTripStatusPill(
        label: alert.resultingBookingStatusApi,
        tone: isImpounded ? DrivoNoticeTone.danger : DrivoNoticeTone.emerald,
      ),
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: DrivoCheckoutTokens.emeraldSoftBg,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: DrivoCheckoutTokens.emeraldSoftBorder),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(
              'GPS foreground: ${alert.latitude.toStringAsFixed(5)}, '
              '${alert.longitude.toStringAsFixed(5)}',
              style: const TextStyle(
                fontSize: 12.8,
                fontWeight: FontWeight.w700,
                color: DrivoCheckoutTokens.deepNavy,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              'Trạng thái chuyến: ${alert.resultingBookingStatusApi}',
              style: const TextStyle(
                fontSize: 12.5,
                color: DrivoCheckoutTokens.bodyDark,
              ),
            ),
            const SizedBox(height: 4),
            const Text(
              'Đã thông báo realtime cho Chủ xe & Admin 24/7.',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: DrivoCheckoutTokens.emeraldDark,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SafetyStepRow extends StatelessWidget {
  const _SafetyStepRow({required this.stepNumber, required this.text});

  final String stepNumber;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Container(
          width: 22,
          height: 22,
          decoration: const BoxDecoration(
            color: DrivoCheckoutTokens.iceTintBg,
            shape: BoxShape.circle,
          ),
          alignment: Alignment.center,
          child: Text(
            stepNumber,
            style: const TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w800,
              color: DrivoCheckoutTokens.electricTealDark,
            ),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            text,
            style: const TextStyle(
              fontSize: 12.5,
              color: DrivoCheckoutTokens.bodyDark,
              height: 1.38,
            ),
          ),
        ),
      ],
    );
  }
}
