import 'dart:async';

import 'package:drivo_core/drivo_core.dart';
import 'package:drivo_design_system/drivo_design_system.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/config/feature_flags_provider.dart';
import '../../../../core/config/system_config_provider.dart';
import '../application/booking_notifier.dart';
import '../domain/booking_creation_entities.dart';
import 'widgets/booking_creation_widgets.dart';

/// Màn hình Tạo đơn đặt xe chuẩn nhận diện DRIVO (`/r/booking/checkout` & `/r/booking/:vehicleId`):
/// - Thanh tiến trình 3 bước (`DrivoCheckoutStepper` bước 0: Đặt xe -> Thanh toán -> Hợp đồng).
/// - Thẻ tóm tắt xe kèm minh họa vector offline-first & chế độ khớp lệnh BR-12 (`Instant Book` / `Request-to-Book`).
/// - Gói thuê linh hoạt (Ngày · 12h · Tháng · 4h/6h/8h IoT Tier-2), Voucher CM2/Anti-Fraud & Multi-Car RtB.
/// - Giao xe tận nơi, 0–2 người lái phụ eKYC+GPLX, xác nhận pháp lý & thanh hành động cố định đáy.
class BookingCreationScreen extends ConsumerWidget {
  const BookingCreationScreen({required this.vehicleId, super.key});

  final String vehicleId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final config = ref.watch(systemConfigProvider);
    final flags = ref.watch(featureFlagsProvider);
    final state = ref.watch(bookingCreationNotifierProvider(vehicleId));
    final notifier = ref.read(
      bookingCreationNotifierProvider(vehicleId).notifier,
    );
    final vehicle = state.vehicle;
    final minHealth = config.instantBookMinCalendarHealth > 0
        ? config.instantBookMinCalendarHealth
        : 85.0;
    final instantEligible = vehicle.calendarHealthScore >= minHealth;
    final vehicleCode = resolveBookingVehicleCode(vehicle);
    final modeSubtitle = instantEligible ? 'Instant Book' : 'Request-to-Book';
    final depositRatePercent = (config.bookingDepositRate * 100).round();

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
          title: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              const Text(
                'Xác nhận yêu cầu đặt xe',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 16.5,
                  fontWeight: FontWeight.w800,
                  color: DrivoCheckoutTokens.deepNavy,
                  height: 1.15,
                ),
              ),
              Text(
                '$vehicleCode · $modeSubtitle',
                key: const Key('booking_header_subtitle'),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w500,
                  color: DrivoCheckoutTokens.mutedGray,
                  height: 1.25,
                ),
              ),
            ],
          ),
        ),
        body: ListView(
          key: const Key('booking_creation_scroll'),
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
          children: <Widget>[
            const DrivoCheckoutStepper(currentStep: 0),
            const SizedBox(height: 14),
            BookingVehicleHeroCard(
              vehicle: vehicle,
              instantEligible: instantEligible,
              minCalendarHealth: minHealth,
              ownerApprovalMinutes: config.ownerApprovalMinutes,
              bookingHoldTtlMinutes: config.bookingHoldTtlMinutes,
              bookingDepositRatePercent: depositRatePercent,
            ),
            const SizedBox(height: 12),
            DrivoSectionCard(
              title: 'Gói thuê linh hoạt',
              subtitle: 'Ngày · 12h · Tháng · 4h/6h/8h IoT Tier-2',
              icon: Icons.schedule_rounded,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color:
                          vehicle.isHourly4h8hEligible &&
                              flags.isHourly4h8hEnabled
                          ? DrivoCheckoutTokens.iceTintBg
                          : DrivoCheckoutTokens.surfaceMuted,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: DrivoCheckoutTokens.cardBorder),
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Padding(
                          padding: const EdgeInsets.only(top: 1),
                          child: Icon(
                            Icons.info_outline_rounded,
                            size: 15,
                            color:
                                vehicle.isHourly4h8hEligible &&
                                    flags.isHourly4h8hEnabled
                                ? DrivoCheckoutTokens.electricTealDark
                                : DrivoCheckoutTokens.mutedGray,
                          ),
                        ),
                        const SizedBox(width: 7),
                        Expanded(
                          child: Text(
                            vehicle.isHourly4h8hEligible &&
                                    flags.isHourly4h8hEnabled
                                ? 'Xe đạt chuẩn IoT Tier-2 Keyless & CM1 > 0 — hỗ trợ gói 4h/6h/8h '
                                      '(tự chèn đệm vệ sinh/sạc ${config.hourlyTurnaroundBufferMinutes} phút).'
                                : 'Gói 4h/6h/8h chỉ mở cho xe lắp IoT Tier-2 Keyless ổn định và có biên CM1 dương.',
                            key: const Key('booking_hourly_eligibility_note'),
                            style: const TextStyle(
                              fontSize: 11.8,
                              fontWeight: FontWeight.w500,
                              color: DrivoCheckoutTokens.bodySlate,
                              height: 1.35,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: <Widget>[
                      for (final pkg in RentalPackageType.values)
                        _buildPackageChip(
                          pkg: pkg,
                          selected: state.packageType == pkg,
                          enabled:
                              !pkg.isHourlyTier2 ||
                              (flags.isHourly4h8hEnabled &&
                                  vehicle.isHourly4h8hEligible),
                          onSelected: () => notifier.selectPackageType(pkg),
                        ),
                    ],
                  ),
                ],
              ),
            ),
            if (flags.isVoucherReferralEnabled ||
                flags.isMultiCarRtbEnabled) ...<Widget>[
              const SizedBox(height: 12),
              DrivoSectionCard(
                title: 'Ưu đãi & Phương án dự phòng',
                subtitle: 'Kiểm soát CM2 & Anti-Fraud · Multi-Car RtB',
                icon: Icons.local_offer_outlined,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    if (flags.isVoucherReferralEnabled)
                      _buildVoucherBlock(state: state, notifier: notifier),
                    if (flags.isVoucherReferralEnabled &&
                        flags.isMultiCarRtbEnabled)
                      const Divider(
                        height: 22,
                        color: DrivoCheckoutTokens.cardBorder,
                      ),
                    if (flags.isMultiCarRtbEnabled) ...<Widget>[
                      Text(
                        'Request-to-Book đa xe (tối đa ${config.multiCarRtbMaxCount} xe — '
                        'tự hủy ngay các xe còn lại khi có 1 chủ xe duyệt)',
                        style: const TextStyle(
                          fontSize: 12.2,
                          fontWeight: FontWeight.w700,
                          color: DrivoCheckoutTokens.deepNavy,
                          height: 1.35,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8,
                        runSpacing: 6,
                        children: <Widget>[
                          for (final alt in const <(String, String)>[
                            ('veh_hcmc_vf8_02', 'Dự phòng: VF 8 Eco'),
                            ('veh_hcmc_carnival_lux_04', 'Dự phòng: Carnival'),
                          ])
                            if (alt.$1 != vehicle.id)
                              _buildBrandedFilterChip(
                                chipKey: Key('booking_multirtb_${alt.$1}'),
                                label: alt.$2,
                                selected: state.multiCarRtbVehicleIds.contains(
                                  alt.$1,
                                ),
                                onSelected: (_) =>
                                    notifier.toggleBackupRtbVehicle(alt.$1),
                              ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
            ],
            const SizedBox(height: 12),
            DrivoSectionCard(
              title: 'Giao nhận & Người lái phụ',
              subtitle: 'Xác minh eKYC NFC & GPLX hợp lệ',
              icon: Icons.directions_car_outlined,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Material(
                    type: MaterialType.transparency,
                    child: SwitchListTile(
                      key: const Key('booking_delivery_switch'),
                      contentPadding: EdgeInsets.zero,
                      activeThumbColor: DrivoCheckoutTokens.emeraldGreen,
                      activeTrackColor: DrivoCheckoutTokens.emeraldBadgeBg,
                      title: const Text(
                        'Giao xe tận nơi theo bán kính GPS',
                        style: TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w700,
                          color: DrivoCheckoutTokens.deepNavy,
                        ),
                      ),
                      subtitle: Text(
                        vehicle.deliveryAvailable
                            ? 'Chủ xe hỗ trợ giao nhận tận nơi (phí giao xe tính vào Owner_Gross chịu thuế NĐ 117).'
                            : 'Xe này nhận trực tiếp tại điểm hẹn sau khi đặt cọc.',
                        style: const TextStyle(
                          fontSize: 12,
                          color: DrivoCheckoutTokens.bodySlate,
                          height: 1.35,
                        ),
                      ),
                      value:
                          state.deliveryRequested && vehicle.deliveryAvailable,
                      onChanged: vehicle.deliveryAvailable
                          ? notifier.setDeliveryRequested
                          : null,
                    ),
                  ),
                  const Divider(
                    height: 18,
                    color: DrivoCheckoutTokens.cardBorder,
                  ),
                  Row(
                    children: <Widget>[
                      const Expanded(
                        child: Text(
                          'Người lái phụ đã xác minh',
                          style: TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w700,
                            color: DrivoCheckoutTokens.deepNavy,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Container(
                        key: const Key('booking_secondary_driver_counter'),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 9,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: state.secondaryDriverIds.isNotEmpty
                              ? DrivoCheckoutTokens.emeraldBadgeBg
                              : DrivoCheckoutTokens.iceTintBg,
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Text(
                          '${state.secondaryDriverIds.length}/2',
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w800,
                            color: state.secondaryDriverIds.isNotEmpty
                                ? DrivoCheckoutTokens.emeraldDark
                                : DrivoCheckoutTokens.electricTealDark,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 3),
                  const Text(
                    'Chỉ chọn người lái đã hoàn tất eKYC NFC & GPLX hợp lệ.',
                    style: TextStyle(
                      fontSize: 12,
                      color: DrivoCheckoutTokens.mutedGray,
                      height: 1.3,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    children: <Widget>[
                      for (final driver in const <(String, String)>[
                        ('usr_co_driver_1', 'Trần Minh Quân (B2 · eKYC OK)'),
                        ('usr_co_driver_2', 'Lê Thu Hà (B · eKYC OK)'),
                      ])
                        _buildBrandedFilterChip(
                          label: driver.$2,
                          selected: state.secondaryDriverIds.contains(
                            driver.$1,
                          ),
                          onSelected: (_) =>
                              notifier.toggleSecondaryDriver(driver.$1),
                        ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            Material(
              color: state.acceptedExclusions
                  ? DrivoCheckoutTokens.emeraldSoftBg
                  : DrivoCheckoutTokens.surfaceMuted,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
                side: BorderSide(
                  color: state.acceptedExclusions
                      ? DrivoCheckoutTokens.emeraldSoftBorder
                      : DrivoCheckoutTokens.cardBorder,
                ),
              ),
              clipBehavior: Clip.antiAlias,
              child: CheckboxListTile(
                key: const Key('booking_accept_exclusions_checkbox'),
                value: state.acceptedExclusions,
                activeColor: DrivoCheckoutTokens.electricTeal,
                checkColor: DrivoCheckoutTokens.surfaceWhite,
                controlAffinity: ListTileControlAffinity.leading,
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 4,
                ),
                onChanged: (v) => notifier.setAcceptedExclusions(v ?? false),
                title: const Text(
                  'Tôi đồng ý Hợp đồng điện tử (Luật GDĐT 2023), điều khoản đặt cọc BLDS Điều 328 & loại trừ bảo hiểm.',
                  style: TextStyle(
                    fontSize: 12.6,
                    fontWeight: FontWeight.w600,
                    color: DrivoCheckoutTokens.deepNavy,
                    height: 1.35,
                  ),
                ),
              ),
            ),
            if (state.errorMessage != null) ...<Widget>[
              const SizedBox(height: 10),
              DrivoTrustNoticeBanner(
                tone: DrivoNoticeTone.danger,
                title: 'Không thể tạo yêu cầu đặt xe',
                message: state.errorMessage!,
              ),
            ],
            if (state.receipt != null) ...<Widget>[
              const SizedBox(height: 10),
              DrivoTrustNoticeBanner(
                tone: DrivoNoticeTone.emerald,
                title:
                    'Đã tạo đơn ${state.receipt!.bookingId} (${state.receipt!.statusApiValue})',
                message:
                    'Tổng ${Money.vnd(state.receipt!.totalCustomerVnd).format()} · '
                    'Vui lòng tiếp tục thanh toán trực tuyến qua đối tác TGTT.',
              ),
            ],
          ],
        ),
        bottomNavigationBar: BookingStickyBottomBar(
          dailyAllInVnd: vehicle.dailyAllInVnd,
          packageType: state.packageType,
          voucherDiscountVnd: state.voucherDiscountVnd,
          isSubmitting: state.isSubmitting,
          onSubmit: () {
            unawaited(
              notifier.submitBooking().then((receipt) {
                if (receipt != null && context.mounted) {
                  final router = GoRouter.maybeOf(context);
                  if (router != null) {
                    unawaited(
                      router.push('/trips/${receipt.bookingId}/payment'),
                    );
                  }
                }
              }),
            );
          },
        ),
      ),
    );
  }

  Widget _buildPackageChip({
    required RentalPackageType pkg,
    required bool selected,
    required bool enabled,
    required VoidCallback onSelected,
  }) {
    return ChoiceChip(
      key: Key('booking_pkg_${pkg.apiValue}'),
      showCheckmark: false,
      label: Text(
        pkg.labelVi,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          fontSize: 12,
          fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
          color: !enabled
              ? DrivoCheckoutTokens.mutedGray
              : selected
              ? DrivoCheckoutTokens.electricTealDark
              : DrivoCheckoutTokens.bodyDark,
        ),
      ),
      selected: selected,
      selectedColor: DrivoCheckoutTokens.iceTintBg,
      backgroundColor: DrivoCheckoutTokens.surfaceWhite,
      disabledColor: DrivoCheckoutTokens.surfaceMuted,
      materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
      visualDensity: VisualDensity.compact,
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      shape: StadiumBorder(
        side: BorderSide(
          color: !enabled
              ? DrivoCheckoutTokens.cardBorder
              : selected
              ? DrivoCheckoutTokens.electricTeal
              : DrivoCheckoutTokens.outlineBorder,
          width: selected ? 1.4 : 1.0,
        ),
      ),
      onSelected: enabled ? (_) => onSelected() : null,
    );
  }

  Widget _buildVoucherBlock({
    required BookingCreationState state,
    required BookingCreationNotifier notifier,
  }) {
    final isApplied = state.appliedVoucherCode != null;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(11),
      decoration: BoxDecoration(
        color: isApplied
            ? DrivoCheckoutTokens.emeraldSoftBg
            : DrivoCheckoutTokens.surfaceMuted,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: isApplied
              ? DrivoCheckoutTokens.emeraldSoftBorder
              : DrivoCheckoutTokens.cardBorder,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Container(
                width: 28,
                height: 28,
                decoration: BoxDecoration(
                  color: DrivoCheckoutTokens.emeraldBadgeBg,
                  borderRadius: BorderRadius.circular(8),
                ),
                alignment: Alignment.center,
                child: const Icon(
                  Icons.confirmation_number_outlined,
                  size: 16,
                  color: DrivoCheckoutTokens.emeraldDark,
                ),
              ),
              const SizedBox(width: 9),
              Expanded(
                child: Text(
                  isApplied
                      ? 'Mã ưu đãi: ${state.appliedVoucherCode} '
                            '(-${Money.vnd(state.voucherDiscountVnd).format()})'
                      : 'Kho ưu đãi: áp dụng mã DRIVO150K (CM2 & Anti-Fraud)',
                  key: const Key('booking_voucher_status_text'),
                  style: TextStyle(
                    fontSize: 12.4,
                    fontWeight: FontWeight.w700,
                    color: isApplied
                        ? DrivoCheckoutTokens.emeraldDark
                        : DrivoCheckoutTokens.deepNavy,
                    height: 1.35,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: <Widget>[
              Expanded(
                child: Text(
                  isApplied
                      ? 'Đã xác thực điều kiện ưu đãi'
                      : 'Kiểm tra tự động chống đặt chéo',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 11.2,
                    fontWeight: FontWeight.w500,
                    color: DrivoCheckoutTokens.mutedGray,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              OutlinedButton(
                key: const Key('booking_apply_voucher_quick_btn'),
                onPressed: () => unawaited(notifier.applyVoucher('DRIVO150K')),
                style: OutlinedButton.styleFrom(
                  foregroundColor: isApplied
                      ? DrivoCheckoutTokens.emeraldDark
                      : DrivoCheckoutTokens.electricTealDark,
                  backgroundColor: DrivoCheckoutTokens.surfaceWhite,
                  side: BorderSide(
                    color: isApplied
                        ? DrivoCheckoutTokens.emeraldGreen
                        : DrivoCheckoutTokens.electricTeal,
                    width: 1.2,
                  ),
                  shape: const StadiumBorder(),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 8,
                  ),
                  minimumSize: const Size(0, 36),
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  textStyle: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                child: const Text('Áp dụng DRIVO150K'),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildBrandedFilterChip({
    required String label,
    required bool selected,
    required ValueChanged<bool> onSelected,
    Key? chipKey,
  }) {
    return FilterChip(
      key: chipKey,
      label: Text(
        label,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          fontSize: 12,
          fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
          color: selected
              ? DrivoCheckoutTokens.electricTealDark
              : DrivoCheckoutTokens.bodyDark,
        ),
      ),
      selected: selected,
      selectedColor: DrivoCheckoutTokens.iceTintBg,
      backgroundColor: DrivoCheckoutTokens.surfaceWhite,
      checkmarkColor: DrivoCheckoutTokens.electricTealDark,
      materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
      visualDensity: VisualDensity.compact,
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
      shape: StadiumBorder(
        side: BorderSide(
          color: selected
              ? DrivoCheckoutTokens.electricTeal
              : DrivoCheckoutTokens.outlineBorder,
          width: selected ? 1.4 : 1.0,
        ),
      ),
      onSelected: onSelected,
    );
  }
}
