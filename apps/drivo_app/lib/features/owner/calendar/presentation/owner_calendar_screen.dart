import 'package:drivo_design_system/drivo_design_system.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../dashboard/presentation/widgets/owner_shared_widgets.dart';
import '../../fleet/application/fleet_v15_controller.dart';
import '../../fleet/domain/fleet_role.dart';
import '../application/calendar_controller.dart';
import '../domain/calendar_entities.dart';

/// Màn hình Lịch xe Gantt Mini-SaaS (`/o/calendar`).
///
/// Lưu offline bằng `drift`, hỗ trợ cấu hình thời gian đệm giữa các chuyến,
/// thao tác **nhập lịch bận ngoài sàn 2 chạm** và chỉ số `Calendar Health` / `Instant Book` (BR-12).
class OwnerCalendarScreen extends ConsumerStatefulWidget {
  const OwnerCalendarScreen({super.key});

  @override
  ConsumerState<OwnerCalendarScreen> createState() =>
      _OwnerCalendarScreenState();
}

class _OwnerCalendarScreenState extends ConsumerState<OwnerCalendarScreen> {
  int _selectedQuickDayOffset = 4;

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(ownerCalendarControllerProvider);
    final controller = ref.read(ownerCalendarControllerProvider.notifier);
    final saasPlan = ref.watch(
      ownerFleetV15ControllerProvider.select((s) => s.saasPlanStatus),
    );
    final selected = state.selectedSchedule;
    final health = selected != null
        ? state.healthByVehicleId[selected.vehicleId]
        : null;
    final isOwner = state.activeRole == FleetMemberRole.fleetOwner;

    return ColoredBox(
      color: DrivoOwnerTokens.surfaceMuted,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 24),
        children: <Widget>[
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: <Widget>[
              const Expanded(
                child: Text(
                  'Lịch xe (Mini-SaaS · Offline Drift)',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                    color: DrivoOwnerTokens.deepNavy,
                    letterSpacing: -0.25,
                    height: 1.25,
                  ),
                ),
              ),
              if (state.pendingOfflineBlocksCount > 0) ...<Widget>[
                const SizedBox(width: 8),
                FilledButton.tonalIcon(
                  key: const Key('sync_offline_calendar_btn'),
                  style: FilledButton.styleFrom(
                    backgroundColor: DrivoOwnerTokens.iceTintBg,
                    foregroundColor: DrivoOwnerTokens.deepNavy,
                    shape: const StadiumBorder(
                      side: BorderSide(color: Color(0xFF99E2EE)),
                    ),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 8,
                    ),
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                  onPressed: state.isMutating
                      ? null
                      : controller.syncPendingBlocks,
                  icon: const Icon(
                    Icons.sync_rounded,
                    size: 16,
                    color: DrivoOwnerTokens.electricTealDark,
                  ),
                  label: Text(
                    'Đồng bộ (${state.pendingOfflineBlocksCount})',
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: 10),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: state.schedules
                  .map(
                    (schedule) => Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: ChoiceChip(
                        selected: selected?.vehicleId == schedule.vehicleId,
                        selectedColor: DrivoOwnerTokens.iceTintBg,
                        backgroundColor: DrivoOwnerTokens.surfaceWhite,
                        checkmarkColor: DrivoOwnerTokens.electricTealDark,
                        side: BorderSide(
                          color: selected?.vehicleId == schedule.vehicleId
                              ? DrivoOwnerTokens.electricTeal
                              : DrivoOwnerTokens.outlineBorder,
                        ),
                        shape: const StadiumBorder(),
                        label: Text(
                          '${schedule.licensePlate} · ${schedule.vehicleTitle}',
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight:
                                selected?.vehicleId == schedule.vehicleId
                                ? FontWeight.w700
                                : FontWeight.w500,
                            color: DrivoOwnerTokens.deepNavy,
                          ),
                        ),
                        onSelected: (_) =>
                            controller.selectVehicle(schedule.vehicleId),
                      ),
                    ),
                  )
                  .toList(growable: false),
            ),
          ),
          const SizedBox(height: 12),
          OwnerStatusMessageBanner(
            errorMessage: state.errorMessage,
            feedbackMessage: state.feedbackMessage,
          ),
          if (state.isLoading && selected == null)
            const Center(
              child: Padding(
                padding: EdgeInsets.all(32),
                child: CircularProgressIndicator(
                  color: DrivoOwnerTokens.electricTeal,
                ),
              ),
            )
          else if (selected != null) ...<Widget>[
            _CalendarHealthCard(
              schedule: selected,
              health: health,
              policy: state.policy,
              canToggleInstantBook: isOwner,
              onToggleInstantBook: (enabled) => controller.toggleInstantBook(
                vehicleId: selected.vehicleId,
                enabled: enabled,
              ),
            ),
            const SizedBox(height: 10),
            Container(
              key: const Key('calendar_freemium_status_card'),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: DrivoOwnerTokens.iceTintBg,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: const Color(0xFF99E2EE)),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  const Padding(
                    padding: EdgeInsets.only(top: 1),
                    child: Icon(
                      Icons.workspace_premium_rounded,
                      size: 18,
                      color: DrivoOwnerTokens.electricTealDark,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      '${saasPlan.tier.labelVi} · ${saasPlan.statusSummaryVi}',
                      style: const TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                        color: DrivoOwnerTokens.deepNavy,
                        height: 1.35,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            _TwoTapBusyBlockCard(
              vehicleId: selected.vehicleId,
              selectedDayOffset: _selectedQuickDayOffset,
              isMutating: state.isMutating,
              onSelectDayOffset: (offset) {
                setState(() => _selectedQuickDayOffset = offset);
              },
              onConfirmTwoTapBlock: () async {
                final now = DateTime.now().toUtc();
                final start = DateTime.utc(
                  now.year,
                  now.month,
                  now.day + _selectedQuickDayOffset,
                  2,
                );
                final end = start.add(const Duration(hours: 20));
                await controller.addTwoTapBusyBlock(
                  vehicleId: selected.vehicleId,
                  startAtUtc: start,
                  endAtUtc: end,
                  reason: CalendarBlockReason.offPlatformBooking,
                  note: 'Khách ngoài sàn (2 chạm)',
                );
              },
            ),
            const SizedBox(height: 12),
            _GanttTimelineCard(
              schedule: selected,
              onDeleteBlock: (blockId) => controller.removeBusyBlock(
                vehicleId: selected.vehicleId,
                blockId: blockId,
              ),
            ),
            const SizedBox(height: 12),
            _BufferConfigCard(
              schedule: selected,
              policy: state.policy,
              canEdit: isOwner,
              onSelectBuffer: (minutes) => controller.updateBufferMinutes(
                vehicleId: selected.vehicleId,
                bufferMinutes: minutes,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _CalendarHealthCard extends StatelessWidget {
  const _CalendarHealthCard({
    required this.schedule,
    required this.health,
    required this.policy,
    required this.canToggleInstantBook,
    required this.onToggleInstantBook,
  });

  final VehicleCalendarSchedule schedule;
  final CalendarHealthEvaluation? health;
  final CalendarPolicyConfig policy;
  final bool canToggleInstantBook;
  final ValueChanged<bool> onToggleInstantBook;

  @override
  Widget build(BuildContext context) {
    final eligible = health?.instantBookEligible ?? false;

    return DrivoSectionCard(
      title: 'Sức khỏe lịch (Calendar Health · BR-12)',
      subtitle:
          '${schedule.calendarHealthScore.toStringAsFixed(0)}/100 điểm '
          '(chuẩn Instant Book ≥ ${policy.instantBookMinHealthScore.toStringAsFixed(0)} điểm)',
      icon: Icons.favorite_rounded,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          DrivoCalendarHealthMeter(
            scorePercent: schedule.calendarHealthScore,
            minInstantBookPercent: policy.instantBookMinHealthScore,
          ),
          const Divider(height: 22, color: DrivoOwnerTokens.cardBorder),
          SwitchListTile(
            key: const Key('instant_book_switch'),
            contentPadding: EdgeInsets.zero,
            activeThumbColor: DrivoOwnerTokens.surfaceWhite,
            activeTrackColor: DrivoOwnerTokens.electricTeal,
            title: const Text(
              'Đặt xe nhanh (Instant Book)',
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w700,
                color: DrivoOwnerTokens.deepNavy,
              ),
            ),
            subtitle: Text(
              eligible
                  ? 'Khách thanh toán 30% thành công qua TGTT sẽ chốt lịch ngay.'
                  : (health?.blockingReasons.isNotEmpty ?? false)
                  ? health!.blockingReasons.first
                  : 'Cập nhật lịch đều đặn để mở Instant Book.',
              style: const TextStyle(
                fontSize: 12,
                color: DrivoOwnerTokens.bodySlate,
                height: 1.35,
              ),
            ),
            value: schedule.instantBookEnabled,
            onChanged: canToggleInstantBook ? onToggleInstantBook : null,
          ),
        ],
      ),
    );
  }
}

class _TwoTapBusyBlockCard extends StatelessWidget {
  const _TwoTapBusyBlockCard({
    required this.vehicleId,
    required this.selectedDayOffset,
    required this.isMutating,
    required this.onSelectDayOffset,
    required this.onConfirmTwoTapBlock,
  });

  final String vehicleId;
  final int selectedDayOffset;
  final bool isMutating;
  final ValueChanged<int> onSelectDayOffset;
  final VoidCallback onConfirmTwoTapBlock;

  @override
  Widget build(BuildContext context) {
    final options = <({int offset, String label})>[
      (offset: 0, label: 'Hôm nay'),
      (offset: 1, label: 'Ngày mai'),
      (offset: 4, label: 'Ngày +4'),
      (offset: 5, label: 'Ngày +5'),
      (offset: 6, label: 'Cuối tuần (+6)'),
    ];

    return DrivoSectionCard(
      title: 'Nhập lịch bận ngoài sàn 2 chạm (Offline Drift)',
      subtitle: 'Chạm 1: Chọn nhanh ngày có khách ngoài sàn · Chạm 2: Xác nhận khóa lịch chống trùng đơn.',
      icon: Icons.touch_app_rounded,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: options
                .map(
                  (opt) => ChoiceChip(
                    key: Key('two_tap_day_${opt.offset}'),
                    selected: selectedDayOffset == opt.offset,
                    selectedColor: DrivoOwnerTokens.iceTintBg,
                    backgroundColor: DrivoOwnerTokens.surfaceMuted,
                    checkmarkColor: DrivoOwnerTokens.electricTealDark,
                    side: BorderSide(
                      color: selectedDayOffset == opt.offset
                          ? DrivoOwnerTokens.electricTeal
                          : DrivoOwnerTokens.outlineBorder,
                    ),
                    shape: const StadiumBorder(),
                    label: Text(
                      opt.label,
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: selectedDayOffset == opt.offset
                            ? FontWeight.w700
                            : FontWeight.w500,
                        color: DrivoOwnerTokens.deepNavy,
                      ),
                    ),
                    onSelected: (_) => onSelectDayOffset(opt.offset),
                  ),
                )
                .toList(growable: false),
          ),
          const SizedBox(height: 12),
          DrivoGradientPillButton(
            buttonKey: const Key('two_tap_confirm_block_btn'),
            label: 'Chạm 2: Khóa lịch ngoài sàn ngay',
            icon: Icons.block_rounded,
            height: 46,
            onPressed: isMutating ? null : onConfirmTwoTapBlock,
          ),
        ],
      ),
    );
  }
}

class _GanttTimelineCard extends StatelessWidget {
  const _GanttTimelineCard({
    required this.schedule,
    required this.onDeleteBlock,
  });

  final VehicleCalendarSchedule schedule;
  final ValueChanged<String> onDeleteBlock;

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now().toUtc();
    final days = List<DateTime>.generate(
      7,
      (i) => DateTime.utc(now.year, now.month, now.day + i),
    );

    return RepaintBoundary(
      child: DrivoSectionCard(
        title: 'Biểu đồ Gantt 7 ngày tới (${schedule.licensePlate})',
        subtitle: 'Tự động ngăn trùng lịch giữa đơn Drivo và khách ngoài sàn',
        icon: Icons.view_timeline_rounded,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            RepaintBoundary(
              child: Row(
                children: days
                    .map((day) {
                      final dayEnd = day.add(const Duration(days: 1));
                      final hasBlock = schedule.blocks.any(
                        (b) =>
                            b.startAtUtc.isBefore(dayEnd) &&
                            day.isBefore(b.endAtUtc),
                      );
                      return Expanded(
                        child: Container(
                          margin: const EdgeInsets.symmetric(horizontal: 2),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 2,
                            vertical: 8,
                          ),
                          decoration: BoxDecoration(
                            color: hasBlock
                                ? DrivoOwnerTokens.iceTintBg
                                : DrivoOwnerTokens.surfaceMuted,
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(
                              color: hasBlock
                                  ? DrivoOwnerTokens.electricTeal
                                  : DrivoOwnerTokens.cardBorder,
                            ),
                          ),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: <Widget>[
                              FittedBox(
                                fit: BoxFit.scaleDown,
                                child: Text(
                                  '${day.day}/${day.month}',
                                  maxLines: 1,
                                  style: const TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w800,
                                    color: DrivoOwnerTokens.deepNavy,
                                  ),
                                ),
                              ),
                              const SizedBox(height: 4),
                              FittedBox(
                                fit: BoxFit.scaleDown,
                                child: Text(
                                  hasBlock ? 'Bận' : 'Trống',
                                  maxLines: 1,
                                  style: TextStyle(
                                    fontSize: 10.5,
                                    fontWeight: hasBlock
                                        ? FontWeight.w700
                                        : FontWeight.w500,
                                    color: hasBlock
                                        ? DrivoOwnerTokens.electricTealDark
                                        : DrivoOwnerTokens.mutedGray,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    })
                    .toList(growable: false),
              ),
            ),
            const Divider(height: 22, color: DrivoOwnerTokens.cardBorder),
            if (schedule.blocks.isEmpty)
              const Text(
                'Chưa có khung lịch bận nào trong tuần.',
                style: TextStyle(
                  fontSize: 13,
                  color: DrivoOwnerTokens.bodySlate,
                ),
              )
            else
              ...schedule.blocks.map(
                (block) => RepaintBoundary(
                  child: Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: DrivoOwnerTokens.surfaceMuted,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: DrivoOwnerTokens.cardBorder),
                      ),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Container(
                            width: 34,
                            height: 34,
                            decoration: BoxDecoration(
                              color: block.isPlatformBooking
                                  ? DrivoOwnerTokens.emeraldSoftBg
                                  : DrivoOwnerTokens.iceTintBg,
                              borderRadius: BorderRadius.circular(10),
                            ),
                            alignment: Alignment.center,
                            child: Icon(
                              block.isPlatformBooking
                                  ? Icons.verified_rounded
                                  : Icons.event_busy_rounded,
                              size: 18,
                              color: block.isPlatformBooking
                                  ? DrivoOwnerTokens.emeraldDark
                                  : DrivoOwnerTokens.electricTealDark,
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: <Widget>[
                                Text(
                                  '${block.reason.labelVi} · ${block.note}',
                                  style: const TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w700,
                                    color: DrivoOwnerTokens.deepNavy,
                                  ),
                                ),
                                const SizedBox(height: 3),
                                Text(
                                  '${formatVietnamDateTime(block.startAtUtc)} → ${formatVietnamDateTime(block.endAtUtc)}',
                                  style: const TextStyle(
                                    fontSize: 11.5,
                                    color: DrivoOwnerTokens.bodySlate,
                                  ),
                                ),
                                const SizedBox(height: 5),
                                DecoratedBox(
                                  decoration: ShapeDecoration(
                                    color:
                                        block.syncStatus ==
                                            CalendarSyncStatus.synced
                                        ? DrivoOwnerTokens.emeraldSoftBg
                                        : DrivoOwnerTokens.warningAmberBg,
                                    shape: StadiumBorder(
                                      side: BorderSide(
                                        color:
                                            block.syncStatus ==
                                                CalendarSyncStatus.synced
                                            ? DrivoOwnerTokens.emeraldSoftBorder
                                            : DrivoOwnerTokens
                                                  .warningAmberBorder,
                                      ),
                                    ),
                                  ),
                                  child: Padding(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 8,
                                      vertical: 3,
                                    ),
                                    child: Text(
                                      block.syncStatus.labelVi,
                                      style: TextStyle(
                                        fontSize: 10.5,
                                        fontWeight: FontWeight.w700,
                                        color:
                                            block.syncStatus ==
                                                CalendarSyncStatus.synced
                                            ? DrivoOwnerTokens.emeraldDark
                                            : DrivoOwnerTokens.warningAmberText,
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 6),
                          if (block.isPlatformBooking)
                            const DecoratedBox(
                              decoration: ShapeDecoration(
                                color: DrivoOwnerTokens.emeraldSoftBg,
                                shape: StadiumBorder(
                                  side: BorderSide(
                                    color: DrivoOwnerTokens.emeraldSoftBorder,
                                  ),
                                ),
                              ),
                              child: Padding(
                                padding: EdgeInsets.symmetric(
                                  horizontal: 9,
                                  vertical: 4,
                                ),
                                child: Text(
                                  'Khóa cứng',
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w700,
                                    color: DrivoOwnerTokens.emeraldDark,
                                  ),
                                ),
                              ),
                            )
                          else
                            IconButton(
                              tooltip: 'Xóa khung lịch bận',
                              icon: const Icon(
                                Icons.delete_outline_rounded,
                                size: 20,
                                color: DrivoOwnerTokens.mutedGray,
                              ),
                              onPressed: () => onDeleteBlock(block.id),
                            ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _BufferConfigCard extends StatelessWidget {
  const _BufferConfigCard({
    required this.schedule,
    required this.policy,
    required this.canEdit,
    required this.onSelectBuffer,
  });

  final VehicleCalendarSchedule schedule;
  final CalendarPolicyConfig policy;
  final bool canEdit;
  final ValueChanged<int> onSelectBuffer;

  @override
  Widget build(BuildContext context) {
    final presets = <int>[60, 120, 180, 240];
    return DrivoSectionCard(
      title: 'Thời gian đệm vệ sinh & bàn giao giữa 2 chuyến',
      subtitle:
          'Hiện tại: ${schedule.bufferMinutes} phút '
          '(khung cấu hình ${policy.minBufferMinutes}–${policy.maxBufferMinutes} phút).',
      icon: Icons.cleaning_services_rounded,
      child: Wrap(
        spacing: 8,
        runSpacing: 8,
        children: presets
            .where(
              (m) =>
                  m >= policy.minBufferMinutes && m <= policy.maxBufferMinutes,
            )
            .map(
              (minutes) => ChoiceChip(
                selected: schedule.bufferMinutes == minutes,
                selectedColor: DrivoOwnerTokens.iceTintBg,
                backgroundColor: DrivoOwnerTokens.surfaceMuted,
                checkmarkColor: DrivoOwnerTokens.electricTealDark,
                side: BorderSide(
                  color: schedule.bufferMinutes == minutes
                      ? DrivoOwnerTokens.electricTeal
                      : DrivoOwnerTokens.outlineBorder,
                ),
                shape: const StadiumBorder(),
                label: Text(
                  '$minutes phút',
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: schedule.bufferMinutes == minutes
                        ? FontWeight.w700
                        : FontWeight.w500,
                    color: DrivoOwnerTokens.deepNavy,
                  ),
                ),
                onSelected: canEdit ? (_) => onSelectBuffer(minutes) : null,
              ),
            )
            .toList(growable: false),
      ),
    );
  }
}
