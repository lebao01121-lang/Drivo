import 'package:drivo_core/drivo_core.dart';
import 'package:drivo_design_system/drivo_design_system.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../dashboard/presentation/widgets/owner_shared_widgets.dart';
import '../application/pricing_controller.dart';
import '../domain/pricing_entities.dart';

/// Màn hình Giá Preset (Ngày thường / Cuối tuần / Lễ Tết trong trần `SystemConfig`)
/// & Cài đặt Phụ phí BR-03 (`/o/pricing`). Khóa truy cập đối với `FLEET_STAFF`.
class OwnerPricingScreen extends ConsumerStatefulWidget {
  const OwnerPricingScreen({super.key});

  @override
  ConsumerState<OwnerPricingScreen> createState() => _OwnerPricingScreenState();
}

class _OwnerPricingScreenState extends ConsumerState<OwnerPricingScreen> {
  final TextEditingController _weekdayCtrl = TextEditingController();
  final TextEditingController _weekendCtrl = TextEditingController();
  final TextEditingController _holidayCtrl = TextEditingController();
  final TextEditingController _kmLimitCtrl = TextEditingController();
  final TextEditingController _overKmCtrl = TextEditingController();
  final TextEditingController _lateHourCtrl = TextEditingController();
  final TextEditingController _cleaningCtrl = TextEditingController();
  final TextEditingController _deliveryKmCtrl = TextEditingController();

  String? _loadedVehicleId;

  @override
  void dispose() {
    _weekdayCtrl.dispose();
    _weekendCtrl.dispose();
    _holidayCtrl.dispose();
    _kmLimitCtrl.dispose();
    _overKmCtrl.dispose();
    _lateHourCtrl.dispose();
    _cleaningCtrl.dispose();
    _deliveryKmCtrl.dispose();
    super.dispose();
  }

  void _syncControllersIfNeeded(OwnerPricingState state) {
    final profile = state.selectedProfile;
    if (profile == null || _loadedVehicleId == profile.preset.vehicleId) {
      return;
    }
    _loadedVehicleId = profile.preset.vehicleId;
    _weekdayCtrl.text = profile.preset.weekdayRate.amount.toString();
    _weekendCtrl.text = profile.preset.weekendRate.amount.toString();
    _holidayCtrl.text = profile.preset.holidayRate.amount.toString();
    _kmLimitCtrl.text = profile.surcharges.dailyKmLimit.toString();
    _overKmCtrl.text = profile.surcharges.overKmRate.amount.toString();
    _lateHourCtrl.text = profile.surcharges.lateHourlyRate.amount.toString();
    _cleaningCtrl.text = profile.surcharges.cleaningFee.amount.toString();
    _deliveryKmCtrl.text = profile.surcharges.deliveryFeePerKm.amount
        .toString();
  }

  PreferredSizeWidget _buildAppBar() {
    return AppBar(
      backgroundColor: DrivoOwnerTokens.surfaceWhite,
      surfaceTintColor: Colors.transparent,
      foregroundColor: DrivoOwnerTokens.deepNavy,
      elevation: 0,
      scrolledUnderElevation: 0,
      title: const Text(
        'Giá Preset & Phụ phí BR-03',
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
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(ownerPricingControllerProvider);
    final controller = ref.read(ownerPricingControllerProvider.notifier);

    if (!state.canManagePricing) {
      return Scaffold(
        backgroundColor: DrivoOwnerTokens.surfaceMuted,
        appBar: _buildAppBar(),
        body: const FleetStaffRestrictedCard(
          moduleName: 'Cấu hình Giá thuê & Phụ phí',
        ),
      );
    }

    _syncControllersIfNeeded(state);
    final profile = state.selectedProfile;
    final weekdayPreview = Money.vnd(
      int.tryParse(_weekdayCtrl.text.trim()) ??
          profile?.preset.weekdayRate.amount ??
          0,
    );
    final weekendCap = state.policy.maxWeekendRateFor(weekdayPreview);
    final holidayCap = state.policy.maxHolidayRateFor(weekdayPreview);

    return Scaffold(
      backgroundColor: DrivoOwnerTokens.surfaceMuted,
      appBar: _buildAppBar(),
      body: state.isLoading && profile == null
          ? const Center(
              child: CircularProgressIndicator(
                color: DrivoOwnerTokens.electricTeal,
              ),
            )
          : ListView(
              padding: const EdgeInsets.all(16),
              children: <Widget>[
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: state.profiles
                        .map((item) {
                          final isSelected =
                              profile?.preset.vehicleId ==
                              item.preset.vehicleId;
                          return Padding(
                            padding: const EdgeInsets.only(right: 8),
                            child: ChoiceChip(
                              selected: isSelected,
                              selectedColor: DrivoOwnerTokens.iceTintBg,
                              backgroundColor: DrivoOwnerTokens.surfaceWhite,
                              checkmarkColor: DrivoOwnerTokens.electricTealDark,
                              side: BorderSide(
                                color: isSelected
                                    ? DrivoOwnerTokens.electricTeal
                                    : DrivoOwnerTokens.cardBorder,
                              ),
                              labelStyle: TextStyle(
                                fontSize: 12.5,
                                fontWeight: isSelected
                                    ? FontWeight.w700
                                    : FontWeight.w500,
                                color: isSelected
                                    ? DrivoOwnerTokens.electricTealDark
                                    : DrivoOwnerTokens.deepNavy,
                              ),
                              label: Text(
                                '${item.preset.licensePlate} · ${item.preset.vehicleTitle}',
                              ),
                              onSelected: (_) {
                                _loadedVehicleId = null;
                                controller.selectVehicle(item.preset.vehicleId);
                              },
                            ),
                          );
                        })
                        .toList(growable: false),
                  ),
                ),
                const SizedBox(height: 12),
                OwnerStatusMessageBanner(
                  errorMessage: state.errorMessage,
                  feedbackMessage: state.feedbackMessage,
                ),
                if (profile != null) ...<Widget>[
                  if (profile.preset.hasLockedBookings) ...<Widget>[
                    DrivoTrustNoticeBanner(
                      tone: DrivoNoticeTone.info,
                      icon: Icons.lock_outline_rounded,
                      title:
                          'Khóa giá sau khi đặt (${profile.preset.lockedActiveBookingsCount} đơn hiệu lực)',
                      message:
                          'Các đơn (${profile.preset.lockedBookingIds.join(', ')}) giữ nguyên '
                          'mức giá đã chốt. Thay đổi chỉ áp dụng cho đơn đặt mới.',
                    ),
                    const SizedBox(height: 12),
                  ],
                  DrivoSectionCard(
                    title: '1. Bảng giá Preset (Trần SystemConfig)',
                    subtitle:
                        'Khung sàn: ${state.policy.minDailyRate.format()} – ${state.policy.maxDailyRate.format()}/ngày',
                    icon: Icons.sell_outlined,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Wrap(
                          spacing: 8,
                          runSpacing: 6,
                          children: <Widget>[
                            _TealCapPill(
                              label:
                                  'Trần cuối tuần (×${state.policy.weekendMaxMultiplier}): ${weekendCap.format()}',
                            ),
                            _TealCapPill(
                              label:
                                  'Trần Lễ Tết (×${state.policy.holidayMaxMultiplier}): ${holidayCap.format()}',
                            ),
                          ],
                        ),
                        const SizedBox(height: 14),
                        TextField(
                          key: const Key('pricing_weekday_field'),
                          controller: _weekdayCtrl,
                          keyboardType: TextInputType.number,
                          decoration: DrivoCheckoutTokens.floatingInputDecoration(
                            labelText: 'Giá ngày thường (VND/ngày)',
                            helperText:
                                'Khung ${state.policy.minDailyRate.format()} – ${state.policy.maxDailyRate.format()}',
                            prefixIcon: const Icon(
                              Icons.calendar_today_outlined,
                              size: 18,
                              color: DrivoOwnerTokens.electricTealDark,
                            ),
                          ),
                          onChanged: (_) => setState(() {}),
                        ),
                        const SizedBox(height: 14),
                        TextField(
                          key: const Key('pricing_weekend_field'),
                          controller: _weekendCtrl,
                          keyboardType: TextInputType.number,
                          decoration: DrivoCheckoutTokens.floatingInputDecoration(
                            labelText: 'Đơn giá Thứ 7 – Chủ nhật (VND/ngày)',
                            helperText:
                                'Trần cuối tuần (×${state.policy.weekendMaxMultiplier}): ${weekendCap.format()}',
                            prefixIcon: const Icon(
                              Icons.weekend_outlined,
                              size: 18,
                              color: DrivoOwnerTokens.electricTealDark,
                            ),
                          ),
                        ),
                        const SizedBox(height: 14),
                        TextField(
                          key: const Key('pricing_holiday_field'),
                          controller: _holidayCtrl,
                          keyboardType: TextInputType.number,
                          decoration: DrivoCheckoutTokens.floatingInputDecoration(
                            labelText: 'Giá Lễ Tết (VND/ngày)',
                            helperText:
                                'Trần Lễ Tết (×${state.policy.holidayMaxMultiplier}): ${holidayCap.format()}',
                            prefixIcon: const Icon(
                              Icons.celebration_outlined,
                              size: 18,
                              color: DrivoOwnerTokens.electricTealDark,
                            ),
                          ),
                        ),
                        const SizedBox(height: 16),
                        DrivoGradientPillButton(
                          buttonKey: const Key('save_preset_pricing_btn'),
                          onPressed: state.isSaving
                              ? null
                              : () async {
                                  await controller.savePresetPricing(
                                    profile.preset.copyWith(
                                      weekdayRate: Money.vnd(
                                        int.tryParse(
                                              _weekdayCtrl.text.trim(),
                                            ) ??
                                            0,
                                      ),
                                      weekendRate: Money.vnd(
                                        int.tryParse(
                                              _weekendCtrl.text.trim(),
                                            ) ??
                                            0,
                                      ),
                                      holidayRate: Money.vnd(
                                        int.tryParse(
                                              _holidayCtrl.text.trim(),
                                            ) ??
                                            0,
                                      ),
                                    ),
                                  );
                                },
                          icon: Icons.save_outlined,
                          label: 'Lưu bảng giá Preset',
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  DrivoSectionCard(
                    title: '2. Bảng phụ phí chuẩn có trần (BR-03)',
                    subtitle:
                        'Trả trễ miễn phí ≤ ${state.policy.lateGraceMinutes} phút · trễ > ${state.policy.lateFullDayThresholdHours}h tính 1 ngày',
                    icon: Icons.tune_rounded,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Container(
                          key: const Key('pricing_surcharge_caps_summary'),
                          width: double.infinity,
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: DrivoOwnerTokens.surfaceMuted,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: DrivoOwnerTokens.cardBorder,
                            ),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: <Widget>[
                              const Text(
                                'Tóm tắt trần phụ phí động (SystemConfig · BR-03)',
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w800,
                                  color: DrivoOwnerTokens.deepNavy,
                                ),
                              ),
                              const SizedBox(height: 8),
                              Wrap(
                                spacing: 6,
                                runSpacing: 6,
                                children: <Widget>[
                                  _TealCapPill(
                                    label:
                                        'Định mức ${state.policy.kmLimitMinPerDay}–${state.policy.kmLimitMaxPerDay} km/ngày',
                                  ),
                                  _TealCapPill(
                                    label:
                                        'Vượt km ≤ ${state.policy.overKmRateCap.format()}/km',
                                  ),
                                  _TealCapPill(
                                    label:
                                        'Trả trễ ≤ ${state.policy.lateHourlyRateCap.format()}/giờ',
                                  ),
                                  _TealCapPill(
                                    label:
                                        'Vệ sinh ≤ ${state.policy.cleaningFeeCap.format()}',
                                  ),
                                  _TealCapPill(
                                    label:
                                        'Giao xe ≤ ${state.policy.maxDeliveryFeePerKm.format()}/km',
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 10),
                        const Text(
                          'Phụ phí phát sinh yêu cầu đối soát minh bạch kèm bằng chứng biên bản bàn giao WORM.',
                          style: TextStyle(
                            fontSize: 12,
                            color: DrivoOwnerTokens.bodySlate,
                            height: 1.35,
                          ),
                        ),
                        const SizedBox(height: 14),
                        TextField(
                          key: const Key('surcharge_km_limit_field'),
                          controller: _kmLimitCtrl,
                          keyboardType: TextInputType.number,
                          decoration: DrivoCheckoutTokens.floatingInputDecoration(
                            labelText: 'Định mức km/ngày',
                            helperText:
                                'Trong khung ${state.policy.kmLimitMinPerDay} – ${state.policy.kmLimitMaxPerDay} km/ngày',
                          ),
                        ),
                        const SizedBox(height: 12),
                        TextField(
                          key: const Key('surcharge_over_km_field'),
                          controller: _overKmCtrl,
                          keyboardType: TextInputType.number,
                          decoration: DrivoCheckoutTokens.floatingInputDecoration(
                            labelText: 'Phí vượt km (VND/km)',
                            helperText:
                                'Trần BR-03: ≤ ${state.policy.overKmRateCap.format()}/km',
                          ),
                        ),
                        const SizedBox(height: 12),
                        TextField(
                          key: const Key('surcharge_late_hour_field'),
                          controller: _lateHourCtrl,
                          keyboardType: TextInputType.number,
                          decoration: DrivoCheckoutTokens.floatingInputDecoration(
                            labelText: 'Phí trả trễ theo giờ (VND/giờ)',
                            helperText:
                                'Trần BR-03: ≤ ${state.policy.lateHourlyRateCap.format()}/giờ',
                          ),
                        ),
                        const SizedBox(height: 12),
                        TextField(
                          key: const Key('surcharge_cleaning_field'),
                          controller: _cleaningCtrl,
                          keyboardType: TextInputType.number,
                          decoration: DrivoCheckoutTokens.floatingInputDecoration(
                            labelText: 'Phí vệ sinh / khử mùi (VND)',
                            helperText:
                                'Trần BR-03: ≤ ${state.policy.cleaningFeeCap.format()}',
                          ),
                        ),
                        const SizedBox(height: 12),
                        TextField(
                          key: const Key('surcharge_delivery_km_field'),
                          controller: _deliveryKmCtrl,
                          keyboardType: TextInputType.number,
                          decoration: DrivoCheckoutTokens.floatingInputDecoration(
                            labelText: 'Phí giao xe tận nơi (VND/km)',
                            helperText:
                                'Trần sàn: ≤ ${state.policy.maxDeliveryFeePerKm.format()}/km',
                          ),
                        ),
                        const SizedBox(height: 16),
                        SizedBox(
                          width: double.infinity,
                          child: OutlinedButton.icon(
                            key: const Key('save_surcharge_settings_btn'),
                            style: OutlinedButton.styleFrom(
                              foregroundColor: DrivoOwnerTokens.deepNavy,
                              side: const BorderSide(
                                color: DrivoOwnerTokens.electricTeal,
                                width: 1.4,
                              ),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 16,
                                vertical: 13,
                              ),
                              shape: const StadiumBorder(),
                            ),
                            onPressed: state.isSaving
                                ? null
                                : () async {
                                    await controller.saveSurchargeSettings(
                                      profile.surcharges.copyWith(
                                        dailyKmLimit:
                                            int.tryParse(
                                              _kmLimitCtrl.text.trim(),
                                            ) ??
                                            0,
                                        overKmRate: Money.vnd(
                                          int.tryParse(
                                                _overKmCtrl.text.trim(),
                                              ) ??
                                              0,
                                        ),
                                        lateHourlyRate: Money.vnd(
                                          int.tryParse(
                                                _lateHourCtrl.text.trim(),
                                              ) ??
                                              0,
                                        ),
                                        cleaningFee: Money.vnd(
                                          int.tryParse(
                                                _cleaningCtrl.text.trim(),
                                              ) ??
                                              0,
                                        ),
                                        deliveryFeePerKm: Money.vnd(
                                          int.tryParse(
                                                _deliveryKmCtrl.text.trim(),
                                              ) ??
                                              0,
                                        ),
                                      ),
                                    );
                                  },
                            icon: const Icon(Icons.tune_rounded, size: 18),
                            label: const Text(
                              'Lưu cài đặt Phụ phí BR-03',
                              style: TextStyle(fontWeight: FontWeight.w700),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (state.dynamicPricingEnabled &&
                      state.selectedDynamicSuggestion != null) ...<Widget>[
                    const SizedBox(height: 12),
                    _DynamicPricingSuggestionCard(
                      suggestion: state.selectedDynamicSuggestion!,
                      isSaving: state.isSaving,
                      onApply: () async {
                        final res = await controller
                            .applySelectedDynamicSuggestion();
                        if (res.isSuccess && mounted) {
                          _loadedVehicleId = null;
                        }
                      },
                      onToggleAutoAdjust: (enabled) async {
                        final s = state.selectedDynamicSuggestion!;
                        await controller.updateDynamicPricingBounds(
                          minFloorRate: s.bounds.minFloorRate,
                          maxCeilingRate: s.bounds.maxCeilingRate,
                          autoAdjustEnabled: enabled,
                        );
                      },
                    ),
                  ],
                ],
              ],
            ),
    );
  }
}

class _TealCapPill extends StatelessWidget {
  const _TealCapPill({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: const ShapeDecoration(
        color: DrivoOwnerTokens.iceTintBg,
        shape: StadiumBorder(side: BorderSide(color: Color(0xFF99E2EE))),
      ),
      child: Text(
        label,
        style: const TextStyle(
          fontSize: 11.5,
          fontWeight: FontWeight.w700,
          color: DrivoOwnerTokens.electricTealDark,
        ),
      ),
    );
  }
}

/// Thẻ "Giá gợi ý tối ưu doanh thu" V2.0 (WS 5) kẹp chặt trong `[min_floor, max_ceiling]`.
class _DynamicPricingSuggestionCard extends StatelessWidget {
  const _DynamicPricingSuggestionCard({
    required this.suggestion,
    required this.isSaving,
    required this.onApply,
    required this.onToggleAutoAdjust,
  });

  final DynamicPricingSuggestion suggestion;
  final bool isSaving;
  final VoidCallback onApply;
  final ValueChanged<bool> onToggleAutoAdjust;

  @override
  Widget build(BuildContext context) {
    return DrivoSectionCard(
      key: const Key('dynamic_pricing_suggestion_card'),
      title: '3. Giá gợi ý tối ưu doanh thu',
      subtitle: 'Gợi ý động kẹp chặt trong khung sàn–trần Chủ xe',
      icon: Icons.auto_graph_rounded,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: <Widget>[
              DrivoTripStatusPill(
                label:
                    '+${suggestion.projectedBookingUpliftPercent.toStringAsFixed(1)}% lượt đặt dự kiến',
                tone: DrivoNoticeTone.emerald,
                icon: Icons.trending_up_rounded,
              ),
              _TealCapPill(label: suggestion.zoneLabel),
              _TealCapPill(label: suggestion.holidayLabel),
              _TealCapPill(
                label:
                    'Lấp đầy ${suggestion.marketOccupancyPercent.toStringAsFixed(0)}% · Cầu ×${suggestion.demandMultiplier.toStringAsFixed(2)}',
              ),
            ],
          ),
          const SizedBox(height: 12),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: DrivoOwnerTokens.iceTintBg,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: const Color(0xFF99E2EE)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  'Đề xuất áp dụng: ${suggestion.clampedSuggestedDailyRate.format()}/ngày',
                  key: const Key('dynamic_pricing_clamped_rate_text'),
                  style: const TextStyle(
                    fontSize: 16,
                    color: DrivoOwnerTokens.deepNavy,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Khung khóa chủ xe [min_floor, max_ceiling]: '
                  '${suggestion.bounds.minFloorRate.format()} – ${suggestion.bounds.maxCeilingRate.format()}/ngày'
                  '${suggestion.wasClampedToBounds ? " (đã kẹp chặt vào trần/sàn)" : ""}',
                  style: const TextStyle(
                    fontSize: 12,
                    color: DrivoOwnerTokens.electricTealDark,
                    fontWeight: FontWeight.w600,
                    height: 1.35,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          SwitchListTile(
            key: const Key('dynamic_pricing_auto_adjust_switch'),
            contentPadding: EdgeInsets.zero,
            activeThumbColor: DrivoOwnerTokens.electricTeal,
            title: const Text(
              'Tự động điều chỉnh trong khung [min, max]',
              style: TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.w700,
                color: DrivoOwnerTokens.deepNavy,
              ),
            ),
            subtitle: const Text(
              'Không bao giờ vượt quá khoảng sàn–trần đã khóa; giá đơn đã đặt luôn được đóng băng.',
              style: TextStyle(fontSize: 12, color: DrivoOwnerTokens.bodySlate),
            ),
            value: suggestion.bounds.autoAdjustEnabled,
            onChanged: isSaving ? null : onToggleAutoAdjust,
          ),
          const SizedBox(height: 6),
          Text(
            'Cam kết đóng băng giá: Các đơn đã đặt trước đó (${suggestion.lockedActiveBookingsCount} đơn) '
            'giữ nguyên mức giá đã chốt tại thời điểm xác nhận.',
            key: const Key('dynamic_pricing_freeze_notice'),
            style: const TextStyle(
              fontSize: 12,
              color: DrivoOwnerTokens.mutedGray,
              height: 1.35,
            ),
          ),
          const SizedBox(height: 12),
          DrivoGradientPillButton(
            buttonKey: const Key('apply_dynamic_pricing_btn'),
            onPressed: isSaving ? null : onApply,
            icon: Icons.auto_graph_outlined,
            label: suggestion.applied
                ? 'Đã áp dụng giá gợi ý · Áp dụng lại'
                : 'Áp dụng 1 chạm (${suggestion.clampedSuggestedDailyRate.format()})',
          ),
        ],
      ),
    );
  }
}
