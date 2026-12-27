import 'package:drivo_design_system/drivo_design_system.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../owner/dashboard/presentation/widgets/owner_shared_widgets.dart';
import '../application/chauffeur_controller.dart';
import '../domain/chauffeur_entities.dart';

/// Màn hình Điều phối Lệnh chạy xe cho Tài xế đối tác Biển vàng (`/o/driver-dispatch` — WS 3).
///
/// Thực thi nghiêm Luật Trật tự ATGT Đường bộ 2024 & NĐ 158/2024:
/// - Kiểm tra tự động giới hạn 4h lái xe liên tục & 10h lái xe trong ngày trước khi nhận/bắt đầu chuyến.
/// - Quy trình rõ ràng: Nhận lệnh -> Tới điểm đón (Pickup) -> Bắt đầu chuyến (Start Trip) -> Hoàn thành (Complete Trip).
class ChauffeurDriverDispatchScreen extends ConsumerWidget {
  const ChauffeurDriverDispatchScreen({super.key});

  DrivoNoticeTone _statusTone(DriverDispatchStatus status) {
    return switch (status) {
      DriverDispatchStatus.completed => DrivoNoticeTone.emerald,
      DriverDispatchStatus.inTrip ||
      DriverDispatchStatus.arrivedPickup ||
      DriverDispatchStatus.accepted => DrivoNoticeTone.info,
      DriverDispatchStatus.assigned => DrivoNoticeTone.warning,
    };
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(chauffeurDriverDispatchControllerProvider);
    final controller = ref.read(
      chauffeurDriverDispatchControllerProvider.notifier,
    );
    final completedCount = state.orders
        .where((o) => o.status == DriverDispatchStatus.completed)
        .length;

    return Scaffold(
      backgroundColor: DrivoOwnerTokens.surfaceMuted,
      appBar: AppBar(
        backgroundColor: DrivoOwnerTokens.surfaceWhite,
        surfaceTintColor: Colors.transparent,
        foregroundColor: DrivoOwnerTokens.deepNavy,
        elevation: 0,
        scrolledUnderElevation: 0,
        title: const Text(
          'Điều phối Tài xế Biển vàng',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontSize: 16.5,
            fontWeight: FontWeight.w800,
            color: DrivoOwnerTokens.deepNavy,
          ),
        ),
        bottom: const PreferredSize(
          preferredSize: Size.fromHeight(1),
          child: Divider(
            height: 1,
            thickness: 1,
            color: DrivoOwnerTokens.cardBorder,
          ),
        ),
      ),
      body: state.isLoading && state.orders.isEmpty
          ? const Center(
              child: CircularProgressIndicator(
                color: DrivoOwnerTokens.electricTeal,
              ),
            )
          : ListView(
              padding: const EdgeInsets.all(16),
              children: <Widget>[
                DrivoTrustNoticeBanner(
                  key: const Key('dispatch_nd158_yellow_plate_banner'),
                  tone: DrivoNoticeTone.info,
                  icon: Icons.directions_car_filled_outlined,
                  title: 'Điều phối Biển vàng KDVT · NĐ 158/2024 & ATGT 2024',
                  message:
                      'Hệ thống tự động kiểm tra giới hạn lái xe liên tục ≤ '
                      '${state.policy.maxContinuousDrivingHours} giờ và tổng thời gian lái trong ngày ≤ '
                      '${state.policy.maxDailyDrivingHours} giờ trước mỗi lệnh điều phối.',
                ),
                const SizedBox(height: 12),
                Row(
                  children: <Widget>[
                    Expanded(
                      child: DrivoOwnerKpiTile(
                        label: 'Lệnh điều phối',
                        value: '${state.orders.length} chuyến',
                        subtitle: 'Biển vàng hợp đồng',
                        icon: Icons.assignment_outlined,
                        accentColor: DrivoOwnerTokens.electricTeal,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: DrivoOwnerKpiTile(
                        label: 'Hoàn thành',
                        value: '$completedCount/${state.orders.length}',
                        subtitle: 'An toàn ≤ 4h/10h',
                        icon: Icons.verified_outlined,
                        accentColor: DrivoOwnerTokens.emeraldGreen,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                OwnerStatusMessageBanner(
                  errorMessage: state.errorMessage,
                  feedbackMessage: state.feedbackMessage,
                ),
                ...state.orders.map((order) {
                  final hoursReport = controller.evaluateOrderDriverHours(
                    order,
                  );
                  final nextStep = _nextActionFor(order.status);
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: DrivoSectionCard(
                      key: Key('dispatch_card_${order.dispatchId}'),
                      padding: const EdgeInsets.all(14),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Wrap(
                            spacing: 6,
                            runSpacing: 6,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: <Widget>[
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 9,
                                  vertical: 4,
                                ),
                                decoration: BoxDecoration(
                                  color: const Color(0xFFFFD54F),
                                  borderRadius: BorderRadius.circular(6),
                                  border: Border.all(
                                    color: const Color(0xFF1A1A1A),
                                    width: 1.2,
                                  ),
                                ),
                                child: Text(
                                  order.vehicle.licensePlate,
                                  style: const TextStyle(
                                    fontSize: 11.5,
                                    color: Color(0xFF1A1A1A),
                                    fontWeight: FontWeight.w800,
                                    letterSpacing: 0.3,
                                  ),
                                ),
                              ),
                              DrivoTripStatusPill(
                                label: order.status.labelVi,
                                tone: _statusTone(order.status),
                              ),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 4,
                                ),
                                decoration: BoxDecoration(
                                  color: DrivoOwnerTokens.deepNavy,
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: Text(
                                  order.bookingCode,
                                  style: const TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w700,
                                    color: DrivoOwnerTokens.surfaceWhite,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 10),
                          Text(
                            order.serviceLabelVi,
                            style: const TextStyle(
                              fontSize: 14.5,
                              fontWeight: FontWeight.w800,
                              color: DrivoOwnerTokens.deepNavy,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Container(
                            width: double.infinity,
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              color: DrivoOwnerTokens.surfaceMuted,
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(
                                color: DrivoOwnerTokens.cardBorder,
                              ),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: <Widget>[
                                _RouteStopLine(
                                  dotColor: DrivoOwnerTokens.electricTeal,
                                  prefix: 'Đón',
                                  address: order.pickupAddress,
                                ),
                                const SizedBox(height: 5),
                                _RouteStopLine(
                                  dotColor: DrivoOwnerTokens.emeraldGreen,
                                  prefix: 'Trả',
                                  address: order.dropoffAddress,
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            'Giờ đón: ${formatVietnamDateTime(order.pickupAtUtc)} · '
                            '${order.passengerCount} hành khách · Dự kiến ${order.estimatedTripMinutes} phút',
                            style: const TextStyle(
                              fontSize: 12,
                              color: DrivoOwnerTokens.bodySlate,
                            ),
                          ),
                          const SizedBox(height: 10),
                          _DriverRestMetersBox(
                            key: Key('dispatch_hours_${order.dispatchId}'),
                            driverName: order.driver.fullName,
                            report: hoursReport,
                          ),
                          const SizedBox(height: 12),
                          if (nextStep != null)
                            DrivoGradientPillButton(
                              buttonKey: Key(
                                'dispatch_action_${order.dispatchId}_${nextStep.status.apiValue}',
                              ),
                              height: 46,
                              onPressed: state.isUpdating
                                  ? null
                                  : () => controller.advanceOrder(
                                      dispatchId: order.dispatchId,
                                      nextStatus: nextStep.status,
                                    ),
                              icon: nextStep.icon,
                              label: nextStep.labelVi,
                            )
                          else
                            const DrivoTripStatusPill(
                              label: 'Chuyến đã hoàn thành',
                              tone: DrivoNoticeTone.emerald,
                              icon: Icons.check_circle_outline,
                            ),
                        ],
                      ),
                    ),
                  );
                }),
              ],
            ),
    );
  }

  ({DriverDispatchStatus status, String labelVi, IconData icon})?
  _nextActionFor(DriverDispatchStatus current) {
    return switch (current) {
      DriverDispatchStatus.assigned => (
        status: DriverDispatchStatus.accepted,
        labelVi: 'Nhận lệnh (Kiểm tra giới hạn 4h/10h)',
        icon: Icons.assignment_turned_in_outlined,
      ),
      DriverDispatchStatus.accepted => (
        status: DriverDispatchStatus.arrivedPickup,
        labelVi: 'Đã tới điểm đón (Pickup)',
        icon: Icons.pin_drop_outlined,
      ),
      DriverDispatchStatus.arrivedPickup => (
        status: DriverDispatchStatus.inTrip,
        labelVi: 'Bắt đầu hành trình (Start Trip)',
        icon: Icons.play_arrow_outlined,
      ),
      DriverDispatchStatus.inTrip => (
        status: DriverDispatchStatus.completed,
        labelVi: 'Hoàn thành chuyến (Complete Trip)',
        icon: Icons.flag_outlined,
      ),
      DriverDispatchStatus.completed => null,
    };
  }
}

class _RouteStopLine extends StatelessWidget {
  const _RouteStopLine({
    required this.dotColor,
    required this.prefix,
    required this.address,
  });

  final Color dotColor;
  final String prefix;
  final String address;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Padding(
          padding: const EdgeInsets.only(top: 5),
          child: Container(
            width: 8,
            height: 8,
            decoration: BoxDecoration(color: dotColor, shape: BoxShape.circle),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            '$prefix: $address',
            style: const TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w600,
              color: DrivoOwnerTokens.bodyDark,
            ),
          ),
        ),
      ],
    );
  }
}

class _DriverRestMetersBox extends StatelessWidget {
  const _DriverRestMetersBox({
    required this.driverName,
    required this.report,
    super.key,
  });

  final String driverName;
  final DrivingHoursComplianceReport report;

  Color _meterColor(double ratio, bool compliant) {
    if (!compliant || ratio >= 1.0) {
      return DrivoOwnerTokens.dangerRed;
    }
    if (ratio >= 0.8) {
      return const Color(0xFFD97706);
    }
    return DrivoOwnerTokens.emeraldGreen;
  }

  @override
  Widget build(BuildContext context) {
    final continuousRatio = report.maxContinuousMinutes <= 0
        ? 0.0
        : (report.continuousMinutes / report.maxContinuousMinutes).clamp(
            0.0,
            1.0,
          );
    final dailyRatio = report.maxDailyMinutes <= 0
        ? 0.0
        : (report.dailyMinutes / report.maxDailyMinutes).clamp(0.0, 1.0);
    final compliant = report.isCompliant;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(11),
      decoration: BoxDecoration(
        color: compliant
            ? DrivoOwnerTokens.emeraldSoftBg
            : DrivoOwnerTokens.dangerSoftBg,
        borderRadius: BorderRadius.circular(11),
        border: Border.all(
          color: compliant
              ? DrivoOwnerTokens.emeraldSoftBorder
              : DrivoOwnerTokens.dangerSoftBorder,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            compliant
                ? 'Tài xế $driverName: Đạt chuẩn giờ lái '
                      '(${report.continuousMinutes}/${report.maxContinuousMinutes}p liên tục · '
                      '${report.dailyMinutes}/${report.maxDailyMinutes}p ngày).'
                : (report.blockingReasonVi ??
                      'Chặn điều phối do vượt giới hạn 4h/10h.'),
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: compliant
                  ? DrivoOwnerTokens.emeraldDark
                  : DrivoOwnerTokens.dangerRed,
              height: 1.35,
            ),
          ),
          const SizedBox(height: 8),
          _SingleRestMeterBar(
            label:
                'Lái liên tục (≤ ${report.maxContinuousMinutes ~/ 60}h): ${report.continuousMinutes}/${report.maxContinuousMinutes}p',
            ratio: continuousRatio,
            color: _meterColor(continuousRatio, compliant),
          ),
          const SizedBox(height: 6),
          _SingleRestMeterBar(
            label:
                'Tổng trong ngày (≤ ${report.maxDailyMinutes ~/ 60}h): ${report.dailyMinutes}/${report.maxDailyMinutes}p',
            ratio: dailyRatio,
            color: _meterColor(dailyRatio, compliant),
          ),
        ],
      ),
    );
  }
}

class _SingleRestMeterBar extends StatelessWidget {
  const _SingleRestMeterBar({
    required this.label,
    required this.ratio,
    required this.color,
  });

  final String label;
  final double ratio;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(
          label,
          style: const TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w600,
            color: DrivoOwnerTokens.bodySlate,
          ),
        ),
        const SizedBox(height: 3),
        ClipRRect(
          borderRadius: BorderRadius.circular(4),
          child: LinearProgressIndicator(
            value: ratio,
            minHeight: 6,
            color: color,
            backgroundColor: DrivoOwnerTokens.cardBorder,
          ),
        ),
      ],
    );
  }
}
