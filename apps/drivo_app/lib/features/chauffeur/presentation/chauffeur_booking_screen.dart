import 'package:drivo_design_system/drivo_design_system.dart';
import 'package:drivo_l10n/drivo_l10n.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../application/chauffeur_controller.dart';
import '../domain/chauffeur_entities.dart';

/// Màn hình Đặt xe Có tài xế biển vàng theo NĐ 158/2024 (`/r/chauffeur` — WS 3).
///
/// Thiết kế đồng bộ nhận diện thương hiệu DRIVO (`#00A9C6`, `#0F2336`, `#10B981`):
/// - Tách biệt rõ ràng với Thuê xe Tự lái: dải tuân thủ NĐ 158/2024 biển vàng & GPKD vận tải.
/// - Chọn xe biển vàng (`51B-...`), Phù hiệu xe hợp đồng, Đơn vị KDVT & chỉ báo giờ lái `≤ 4h` / `≤ 10h`.
/// - Lộ trình đón/trả nổi nhãn (`DrivoCheckoutTokens.floatingInputDecoration`) & Passenger Manifest bắt buộc.
/// - Tóm tắt chi phí minh bạch All-in + Hợp đồng vận chuyển điện tử song ngữ VI/EN + nút CTA TGTT.
class ChauffeurBookingScreen extends ConsumerStatefulWidget {
  const ChauffeurBookingScreen({super.key});

  @override
  ConsumerState<ChauffeurBookingScreen> createState() =>
      _ChauffeurBookingScreenState();
}

class _ChauffeurBookingScreenState
    extends ConsumerState<ChauffeurBookingScreen> {
  final TextEditingController _pickupCtrl = TextEditingController();
  final TextEditingController _dropoffCtrl = TextEditingController();
  final TextEditingController _paxNameCtrl = TextEditingController();
  final TextEditingController _paxDocCtrl = TextEditingController();
  final TextEditingController _paxPhoneCtrl = TextEditingController();
  bool _showContractEn = false;

  @override
  void initState() {
    super.initState();
    final initial = ref.read(chauffeurBookingControllerProvider);
    _pickupCtrl.text = initial.pickupAddress;
    _dropoffCtrl.text = initial.dropoffAddress;
  }

  @override
  void dispose() {
    _pickupCtrl.dispose();
    _dropoffCtrl.dispose();
    _paxNameCtrl.dispose();
    _paxDocCtrl.dispose();
    _paxPhoneCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = DrivoL10n.of(context);
    final state = ref.watch(chauffeurBookingControllerProvider);
    final controller = ref.read(chauffeurBookingControllerProvider.notifier);
    final selected = state.selectedOffering;
    final hoursReport = controller.evaluateSelectedDriverHours();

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
              Text(
                l10n.chauffeurServiceTitle,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                  color: DrivoCheckoutTokens.deepNavy,
                  height: 1.15,
                ),
              ),
              const Text(
                'NĐ 158/2024 · Xe hợp đồng biển vàng & GPKD',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w500,
                  color: DrivoCheckoutTokens.mutedGray,
                  height: 1.25,
                ),
              ),
            ],
          ),
        ),
        body: !state.featureEnabled
            ? const Center(
                child: Padding(
                  padding: EdgeInsets.all(24),
                  child: DrivoEmptyStateCard(
                    icon: Icons.directions_car_outlined,
                    title: 'Dịch vụ Có tài xế biển vàng đang tạm khóa',
                    message: 'Dịch vụ Có tài xế biển vàng đang tạm khóa bởi cấu hình flag_v20_chauffeur_yellow_plate.',
                  ),
                ),
              )
            : state.isLoading && selected == null
            ? const Center(
                child: CircularProgressIndicator(
                  color: DrivoCheckoutTokens.electricTeal,
                ),
              )
            : ListView(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
                children: <Widget>[
                  const DrivoTrustNoticeBanner(
                    key: Key('chauffeur_nd158_banner'),
                    tone: DrivoNoticeTone.emerald,
                    icon: Icons.verified_user_rounded,
                    title: 'Xe hợp đồng Biển vàng · Chuẩn NĐ 158/2024',
                    message:
                        'Phân hệ Vận chuyển Có tài xế Biển vàng tách biệt riêng khỏi Thuê xe Tự lái. '
                        'Chỉ sử dụng ô tô biển vàng kinh doanh vận tải có GPKD & phù hiệu xe hợp đồng còn hạn.',
                  ),
                  const SizedBox(height: 12),
                  if (state.errorMessage != null) ...<Widget>[
                    DrivoTrustNoticeBanner(
                      tone: DrivoNoticeTone.danger,
                      title: 'Cần kiểm tra thông tin đặt chuyến',
                      message: state.errorMessage,
                    ),
                    const SizedBox(height: 12),
                  ],
                  if (state.feedbackMessage != null) ...<Widget>[
                    DrivoTrustNoticeBanner(
                      tone: DrivoNoticeTone.emerald,
                      icon: Icons.check_circle_rounded,
                      title: 'Cập nhật chuyến Có tài xế',
                      message: state.feedbackMessage,
                    ),
                    const SizedBox(height: 12),
                  ],
                  DrivoSectionCard(
                    title: 'Chọn xe Biển vàng & Hạng chỗ',
                    subtitle:
                        'Đơn vị KDVT có GPKD, phù hiệu & bảo hiểm hành khách',
                    icon: Icons.directions_car_filled_rounded,
                    trailing: selected == null
                        ? null
                        : const DrivoTripStatusPill(
                            label: 'Biển vàng',
                            tone: DrivoNoticeTone.warning,
                            icon: Icons.verified_outlined,
                          ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        SingleChildScrollView(
                          scrollDirection: Axis.horizontal,
                          child: Row(
                            children: state.offerings
                                .map((item) {
                                  final isSelected = selected?.id == item.id;
                                  return Padding(
                                    padding: const EdgeInsets.only(right: 8),
                                    child: ChoiceChip(
                                      key: Key('chauffeur_offering_${item.id}'),
                                      selected: isSelected,
                                      showCheckmark: false,
                                      selectedColor:
                                          DrivoCheckoutTokens.iceTintBg,
                                      backgroundColor:
                                          DrivoCheckoutTokens.surfaceMuted,
                                      side: BorderSide(
                                        color: isSelected
                                            ? DrivoCheckoutTokens.electricTeal
                                            : DrivoCheckoutTokens.cardBorder,
                                        width: isSelected ? 1.4 : 1.0,
                                      ),
                                      shape: const StadiumBorder(),
                                      label: Text(
                                        '${item.vehicle.licensePlate} · ${item.vehicle.seatClass} chỗ',
                                        style: TextStyle(
                                          fontSize: 12.5,
                                          fontWeight: isSelected
                                              ? FontWeight.w800
                                              : FontWeight.w600,
                                          color: isSelected
                                              ? DrivoCheckoutTokens
                                                    .electricTealDark
                                              : DrivoCheckoutTokens.bodyDark,
                                        ),
                                      ),
                                      onSelected: (_) =>
                                          controller.selectOffering(item.id),
                                    ),
                                  );
                                })
                                .toList(growable: false),
                          ),
                        ),
                        if (selected != null) ...<Widget>[
                          const SizedBox(height: 12),
                          _SelectedChauffeurVehicleSummary(
                            selected: selected,
                            hoursReport: hoursReport,
                          ),
                        ],
                      ],
                    ),
                  ),
                  if (selected != null) ...<Widget>[
                    const SizedBox(height: 12),
                    DrivoSectionCard(
                      title: 'Lộ trình đón & trả khách',
                      subtitle:
                          'Nhập địa chỉ cụ thể để lập Hợp đồng vận chuyển',
                      icon: Icons.route_rounded,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          TextField(
                            key: const Key('chauffeur_pickup_field'),
                            controller: _pickupCtrl,
                            decoration:
                                DrivoCheckoutTokens.floatingInputDecoration(
                                  labelText: 'Điểm đón khách',
                                  hintText: 'VD: Ga Quốc tế Tân Sơn Nhất',
                                  prefixIcon: const Icon(
                                    Icons.my_location_rounded,
                                    size: 18,
                                    color: DrivoCheckoutTokens.electricTealDark,
                                  ),
                                ),
                            onChanged: (v) =>
                                controller.updateRoute(pickupAddress: v),
                          ),
                          const SizedBox(height: 10),
                          TextField(
                            key: const Key('chauffeur_dropoff_field'),
                            controller: _dropoffCtrl,
                            decoration:
                                DrivoCheckoutTokens.floatingInputDecoration(
                                  labelText: 'Điểm trả khách',
                                  hintText: 'VD: Quận 1, TP.HCM',
                                  prefixIcon: const Icon(
                                    Icons.place_rounded,
                                    size: 18,
                                    color: DrivoCheckoutTokens.emeraldGreen,
                                  ),
                                ),
                            onChanged: (v) =>
                                controller.updateRoute(dropoffAddress: v),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),
                    DrivoSectionCard(
                      key: const Key('chauffeur_manifest_card'),
                      title: 'Danh sách hành khách bắt buộc',
                      subtitle:
                          'Passenger Manifest (${state.passengers.length}/${selected.vehicle.seatClass - 1} chỗ khách)',
                      icon: Icons.groups_rounded,
                      trailing: DrivoTripStatusPill(
                        label:
                            '${state.passengers.length}/${selected.vehicle.seatClass - 1}',
                        tone: state.passengers.isNotEmpty
                            ? DrivoNoticeTone.emerald
                            : DrivoNoticeTone.warning,
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          ...state.passengers.map(
                            (p) => _PassengerManifestTile(
                              entry: p,
                              onRemove: () => controller.removePassenger(p.id),
                            ),
                          ),
                          const Divider(
                            height: 18,
                            color: DrivoCheckoutTokens.cardBorder,
                          ),
                          TextField(
                            key: const Key('manifest_pax_name_field'),
                            controller: _paxNameCtrl,
                            decoration:
                                DrivoCheckoutTokens.floatingInputDecoration(
                                  labelText: 'Họ tên hành khách mới',
                                  prefixIcon: const Icon(
                                    Icons.person_outline_rounded,
                                    size: 18,
                                    color: DrivoCheckoutTokens.electricTealDark,
                                  ),
                                ),
                          ),
                          const SizedBox(height: 10),
                          TextField(
                            key: const Key('manifest_pax_doc_field'),
                            controller: _paxDocCtrl,
                            decoration:
                                DrivoCheckoutTokens.floatingInputDecoration(
                                  labelText:
                                      'Số CCCD / Hộ chiếu (che một phần)',
                                  prefixIcon: const Icon(
                                    Icons.badge_outlined,
                                    size: 18,
                                    color: DrivoCheckoutTokens.electricTealDark,
                                  ),
                                ),
                          ),
                          const SizedBox(height: 10),
                          TextField(
                            key: const Key('manifest_pax_phone_field'),
                            controller: _paxPhoneCtrl,
                            decoration:
                                DrivoCheckoutTokens.floatingInputDecoration(
                                  labelText: 'Số điện thoại liên hệ',
                                  prefixIcon: const Icon(
                                    Icons.phone_outlined,
                                    size: 18,
                                    color: DrivoCheckoutTokens.electricTealDark,
                                  ),
                                ),
                          ),
                          const SizedBox(height: 10),
                          SizedBox(
                            width: double.infinity,
                            child: OutlinedButton.icon(
                              key: const Key('manifest_add_pax_btn'),
                              style: OutlinedButton.styleFrom(
                                foregroundColor:
                                    DrivoCheckoutTokens.electricTealDark,
                                side: const BorderSide(
                                  color: DrivoCheckoutTokens.electricTeal,
                                ),
                                shape: const StadiumBorder(),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 16,
                                  vertical: 11,
                                ),
                                textStyle: const TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              onPressed: () {
                                controller.addPassenger(
                                  fullName: _paxNameCtrl.text,
                                  idDocumentMasked: _paxDocCtrl.text,
                                  phoneMasked: _paxPhoneCtrl.text,
                                );
                                _paxNameCtrl.clear();
                                _paxDocCtrl.clear();
                                _paxPhoneCtrl.clear();
                              },
                              icon: const Icon(
                                Icons.person_add_outlined,
                                size: 18,
                              ),
                              label: const Text(
                                'Thêm hành khách vào danh sách',
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),
                    DrivoSectionCard(
                      key: const Key('chauffeur_fare_summary_card'),
                      title: 'Tóm tắt giá trọn gói minh bạch',
                      subtitle: 'Giá All-in đã gồm tài xế chuyên nghiệp & bảo hiểm hành khách',
                      icon: Icons.receipt_long_rounded,
                      trailing: const DrivoTripStatusPill(
                        label: 'TGTT',
                        tone: DrivoNoticeTone.emerald,
                        icon: Icons.lock_outline_rounded,
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          _FareSummaryRow(
                            label: 'Giá trọn gói All-in',
                            value: selected.vehicle.allInTripRate.format(),
                            emphasize: true,
                          ),
                          const SizedBox(height: 6),
                          _FareSummaryRow(
                            label: 'Quãng đường bao gồm',
                            value: '${selected.vehicle.kmIncluded} km',
                          ),
                          const SizedBox(height: 6),
                          _FareSummaryRow(
                            label: 'Phụ trội ngoài giờ (nếu phát sinh)',
                            value:
                                '${selected.vehicle.overtimeHourlyRate.format()}/giờ',
                          ),
                          const SizedBox(height: 6),
                          const _FareSummaryRow(
                            label: 'Kênh thanh toán & đối soát',
                            value: 'Trung gian Thanh toán (TGTT)',
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),
                    if (state.contractPreview != null)
                      DrivoSectionCard(
                        key: const Key('chauffeur_bilingual_contract_card'),
                        title: _showContractEn
                            ? 'Electronic Passenger Transport Contract (EN)'
                            : 'Hợp đồng Vận chuyển Điện tử (VI · NĐ 158/2024)',
                        subtitle:
                            'Mã HĐ: ${state.contractPreview!.contractCode}',
                        icon: Icons.description_outlined,
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: <Widget>[
                            const DrivoOfficialSealArtwork(size: 28),
                            const SizedBox(width: 6),
                            ChoiceChip(
                              key: const Key('contract_lang_toggle_chip'),
                              selected: _showContractEn,
                              showCheckmark: false,
                              selectedColor: DrivoCheckoutTokens.iceTintBg,
                              backgroundColor: DrivoCheckoutTokens.surfaceMuted,
                              side: BorderSide(
                                color: _showContractEn
                                    ? DrivoCheckoutTokens.electricTeal
                                    : DrivoCheckoutTokens.cardBorder,
                              ),
                              shape: const StadiumBorder(),
                              label: Text(
                                _showContractEn ? 'EN' : 'VI',
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w800,
                                  color: _showContractEn
                                      ? DrivoCheckoutTokens.electricTealDark
                                      : DrivoCheckoutTokens.deepNavy,
                                ),
                              ),
                              onSelected: (v) =>
                                  setState(() => _showContractEn = v),
                            ),
                          ],
                        ),
                        child: Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: DrivoCheckoutTokens.surfaceMuted,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: DrivoCheckoutTokens.cardBorder,
                            ),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children:
                                (_showContractEn
                                        ? state.contractPreview!.clausesEn
                                        : state.contractPreview!.clausesVi)
                                    .map(
                                      (clause) => Padding(
                                        padding: const EdgeInsets.only(
                                          bottom: 5,
                                        ),
                                        child: Text(
                                          clause,
                                          style: const TextStyle(
                                            fontSize: 12,
                                            color: DrivoCheckoutTokens.bodyDark,
                                            height: 1.38,
                                          ),
                                        ),
                                      ),
                                    )
                                    .toList(growable: false),
                          ),
                        ),
                      ),
                    const SizedBox(height: 16),
                    DrivoGradientPillButton(
                      buttonKey: const Key('chauffeur_submit_booking_btn'),
                      icon: Icons.verified_user_outlined,
                      label: state.isSubmitting
                          ? 'Đang tạo đơn TGTT...'
                          : 'Đặt xe Có tài xế biển vàng (Thanh toán TGTT)',
                      onPressed: state.isSubmitting
                          ? null
                          : controller.submitChauffeurBooking,
                    ),
                  ],
                ],
              ),
      ),
    );
  }
}

class _SelectedChauffeurVehicleSummary extends StatelessWidget {
  const _SelectedChauffeurVehicleSummary({
    required this.selected,
    required this.hoursReport,
  });

  final ChauffeurOffering selected;
  final DrivingHoursComplianceReport? hoursReport;

  @override
  Widget build(BuildContext context) {
    final bool isDriverCompliant = hoursReport?.isCompliant ?? true;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: DrivoCheckoutTokens.surfaceMuted,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: DrivoCheckoutTokens.cardBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Wrap(
            spacing: 6,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: <Widget>[
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: const Color(0xFFFFD54F),
                  borderRadius: BorderRadius.circular(6),
                  border: Border.all(
                    color: const Color(0xFF1A1A1A),
                    width: 1.2,
                  ),
                ),
                child: Text(
                  selected.vehicle.licensePlate,
                  key: const Key('chauffeur_yellow_plate_badge'),
                  style: const TextStyle(
                    fontSize: 12,
                    color: Color(0xFF1A1A1A),
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.3,
                  ),
                ),
              ),
              DrivoTripStatusPill(
                label: 'GPKD: ${selected.vehicle.enterprise.gpkdNumber}',
                tone: DrivoNoticeTone.emerald,
              ),
              DrivoTripStatusPill(
                label: 'Phù hiệu: ${selected.vehicle.contractBadgeCode}',
                tone: DrivoNoticeTone.info,
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            selected.vehicle.vehicleTitle,
            style: const TextStyle(
              fontSize: 14.5,
              fontWeight: FontWeight.w800,
              color: DrivoCheckoutTokens.deepNavy,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            'Đơn vị KDVT: ${selected.vehicle.enterprise.companyName} '
            '(MST ${selected.vehicle.enterprise.taxCode})',
            style: const TextStyle(
              fontSize: 12,
              color: DrivoCheckoutTokens.bodySlate,
              height: 1.35,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            'Giá trọn gói All-in: ${selected.vehicle.allInTripRate.format()} '
            '(gồm ${selected.vehicle.kmIncluded} km · thanh toán TGTT)',
            style: const TextStyle(
              fontSize: 13.5,
              color: DrivoCheckoutTokens.electricTealDark,
              fontWeight: FontWeight.w800,
            ),
          ),
          const Divider(height: 16, color: DrivoCheckoutTokens.cardBorder),
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: <Widget>[
              Container(
                width: 30,
                height: 30,
                decoration: BoxDecoration(
                  color: DrivoCheckoutTokens.iceTintBg,
                  borderRadius: BorderRadius.circular(9),
                ),
                alignment: Alignment.center,
                child: const Icon(
                  Icons.badge_rounded,
                  size: 16,
                  color: DrivoCheckoutTokens.electricTealDark,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Tài xế chuyên nghiệp: ${selected.driver.fullName} '
                  '(GPLX hạng ${selected.driver.licenseClass} · ★ ${selected.driver.rating.toStringAsFixed(2)})',
                  style: const TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    color: DrivoCheckoutTokens.deepNavy,
                    height: 1.3,
                  ),
                ),
              ),
            ],
          ),
          if (hoursReport != null) ...<Widget>[
            const SizedBox(height: 8),
            Container(
              key: const Key('chauffeur_driver_hours_indicator'),
              width: double.infinity,
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: isDriverCompliant
                    ? DrivoCheckoutTokens.emeraldSoftBg
                    : DrivoCheckoutTokens.dangerSoftBg,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(
                  color: isDriverCompliant
                      ? DrivoCheckoutTokens.emeraldSoftBorder
                      : DrivoCheckoutTokens.dangerSoftBorder,
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  DrivoTripStatusPill(
                    label: isDriverCompliant
                        ? 'Giới hạn nghỉ lái đạt chuẩn ≤ 4h / ≤ 10h'
                        : 'Cảnh báo vượt giới hạn giờ lái',
                    tone: isDriverCompliant
                        ? DrivoNoticeTone.emerald
                        : DrivoNoticeTone.danger,
                    icon: isDriverCompliant
                        ? Icons.verified_user_rounded
                        : Icons.warning_amber_rounded,
                  ),
                  const SizedBox(height: 5),
                  Text(
                    isDriverCompliant
                        ? 'Tuân thủ Luật TTATGT 2024: Đã lái liên tục ${hoursReport!.continuousMinutes}/${hoursReport!.maxContinuousMinutes} phút (≤ 4h) · '
                              'Trong ngày ${hoursReport!.dailyMinutes}/${hoursReport!.maxDailyMinutes} phút (≤ 10h).'
                        : (hoursReport!.blockingReasonVi ??
                              'Vượt giới hạn giờ lái xe.'),
                    style: TextStyle(
                      fontSize: 11.8,
                      fontWeight: FontWeight.w600,
                      color: isDriverCompliant
                          ? DrivoCheckoutTokens.emeraldDark
                          : DrivoCheckoutTokens.dangerRed,
                      height: 1.35,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _PassengerManifestTile extends StatelessWidget {
  const _PassengerManifestTile({required this.entry, required this.onRemove});

  final PassengerManifestEntry entry;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: DrivoCheckoutTokens.surfaceMuted,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: DrivoCheckoutTokens.cardBorder),
      ),
      child: Row(
        children: <Widget>[
          Container(
            width: 32,
            height: 32,
            decoration: const BoxDecoration(
              color: DrivoCheckoutTokens.iceTintBg,
              shape: BoxShape.circle,
            ),
            alignment: Alignment.center,
            child: const Icon(
              Icons.person_outline_rounded,
              size: 18,
              color: DrivoCheckoutTokens.electricTealDark,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  entry.fullName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700,
                    color: DrivoCheckoutTokens.deepNavy,
                  ),
                ),
                const SizedBox(height: 1),
                Text(
                  'CCCD/Hộ chiếu: ${entry.idDocumentMasked} · SĐT: ${entry.phoneMasked}',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 11.5,
                    color: DrivoCheckoutTokens.bodySlate,
                  ),
                ),
              ],
            ),
          ),
          IconButton(
            key: Key('remove_pax_${entry.id}'),
            tooltip: 'Xóa hành khách',
            onPressed: onRemove,
            visualDensity: VisualDensity.compact,
            icon: const Icon(
              Icons.close_rounded,
              size: 18,
              color: DrivoCheckoutTokens.mutedGray,
            ),
          ),
        ],
      ),
    );
  }
}

class _FareSummaryRow extends StatelessWidget {
  const _FareSummaryRow({
    required this.label,
    required this.value,
    this.emphasize = false,
  });

  final String label;
  final String value;
  final bool emphasize;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Expanded(
          child: Text(
            label,
            style: TextStyle(
              fontSize: emphasize ? 13 : 12.2,
              fontWeight: emphasize ? FontWeight.w700 : FontWeight.w500,
              color: emphasize
                  ? DrivoCheckoutTokens.deepNavy
                  : DrivoCheckoutTokens.bodySlate,
            ),
          ),
        ),
        const SizedBox(width: 8),
        Flexible(
          child: Text(
            value,
            textAlign: TextAlign.right,
            style: TextStyle(
              fontSize: emphasize ? 14.5 : 12.5,
              fontWeight: emphasize ? FontWeight.w800 : FontWeight.w700,
              color: emphasize
                  ? DrivoCheckoutTokens.electricTealDark
                  : DrivoCheckoutTokens.deepNavy,
            ),
          ),
        ),
      ],
    );
  }
}
