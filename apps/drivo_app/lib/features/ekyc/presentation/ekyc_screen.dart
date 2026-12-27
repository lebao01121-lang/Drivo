import 'dart:async';

import 'package:drivo_design_system/drivo_design_system.dart';
import 'package:drivo_secure_screen/drivo_secure_screen.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/security/security_guard.dart';
import '../application/ekyc_notifier.dart';
import '../domain/ekyc_entities.dart';

/// Màn hình eKYC định danh người lái (Sprint 2):
/// - Tự động bật `drivo_secure_screen` (`FLAG_SECURE` / che App Switcher + Watermark động).
/// - Minh họa vector [DrivoNfcScanGuideArtwork] + thanh tiến trình 3 bước NFC CCCD / Liveness / GPLX OCR.
/// - Đọc chip NFC CCCD + Liveness với hướng dẫn vị trí ăng-ten + thẻ luồng dự phòng không NFC.
/// - Nộp OCR GPLX (xóa trắng bộ đệm ảnh khỏi RAM ngay sau khi gửi — không lưu máy).
/// - Quản lý 1–2 Người lái phụ đã xác minh eKYC + GPLX.
class EkycScreen extends ConsumerStatefulWidget {
  const EkycScreen({this.secureScreen, super.key});

  final DrivoSecureScreen? secureScreen;

  @override
  ConsumerState<EkycScreen> createState() => _EkycScreenState();
}

class _EkycScreenState extends ConsumerState<EkycScreen> {
  late final DrivoSecureScreen _secureScreen;
  bool _secureActive = true;
  final TextEditingController _licenseNumberCtrl = TextEditingController(
    text: '790198001234',
  );
  String _selectedClass = 'B';
  bool _isAutomaticOnly = false;

  @override
  void initState() {
    super.initState();
    _secureScreen = widget.secureScreen ?? DrivoSecureScreen();
    unawaited(_toggleSecure(true));
    Future<void>.microtask(() {
      unawaited(ref.read(ekycNotifierProvider.notifier).detectNfcHardware());
    });
  }

  Future<void> _toggleSecure(bool enabled) async {
    try {
      await _secureScreen.setSensitiveProtection(
        enabled,
        watermark: enabled
            ? buildSensitiveScreenWatermark(
                screenCode: 'EKYC_CCCD_GPLX',
                sessionTag: 'EKYC-SESSION',
              )
            : null,
      );
      if (mounted) {
        setState(() => _secureActive = enabled);
      }
    } on MissingPluginException {
      // Môi trường test.
      if (mounted) {
        setState(() => _secureActive = enabled);
      }
    } on PlatformException {
      // Không có Activity.
    }
  }

  @override
  void dispose() {
    _licenseNumberCtrl.dispose();
    unawaited(_toggleSecure(false));
    super.dispose();
  }

  int _resolveCurrentStep(EkycFlowState state) {
    if (state.verification != null && state.licenseReceipt != null) {
      return 3;
    }
    if (state.verification != null) {
      return 2;
    }
    if (state.isRunningNfc && state.progressPercent >= 50) {
      return 1;
    }
    return 0;
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(ekycNotifierProvider);
    final notifier = ref.read(ekycNotifierProvider.notifier);
    final currentStep = _resolveCurrentStep(state);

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
          title: const Text(
            'Định danh eKYC · GPLX · Người lái phụ',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 15.5,
              fontWeight: FontWeight.w800,
              color: DrivoCheckoutTokens.deepNavy,
            ),
          ),
          actions: <Widget>[
            Padding(
              padding: const EdgeInsets.only(right: 12),
              child: Center(
                child: DrivoSecureScreenBadge(
                  key: const Key('ekyc_flag_secure_badge'),
                  isActive: _secureActive,
                  label: 'FLAG_SECURE',
                ),
              ),
            ),
          ],
        ),
        body: ListView(
          key: const Key('ekyc_scroll_list'),
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
          children: <Widget>[
            // Thanh tiến trình 3 bước NFC CCCD / Liveness / GPLX OCR
            DrivoCheckoutStepper(
              key: const Key('ekyc_three_step_strip'),
              currentStep: currentStep,
              steps: const <String>['NFC CCCD', 'Liveness', 'GPLX OCR'],
            ),
            const SizedBox(height: 12),

            // 1. Đọc chip NFC CCCD + Liveness
            DrivoSectionCard(
              key: const Key('ekyc_nfc_section_card'),
              title: '1. Đọc chip NFC CCCD + Liveness',
              subtitle: 'Xác thực sinh trắc học & chip CCCD chuẩn BAC/PACE không lưu ảnh gốc',
              icon: Icons.nfc_rounded,
              trailing: state.verification != null
                  ? DrivoTripStatusPill(
                      label: state.verification!.fallbackRequired
                          ? 'Dự phòng'
                          : 'Đã xác minh',
                      tone: state.verification!.fallbackRequired
                          ? DrivoNoticeTone.warning
                          : DrivoNoticeTone.emerald,
                    )
                  : null,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  DrivoNfcScanGuideArtwork(
                    key: const Key('ekyc_nfc_guide_artwork'),
                    isScanning: state.isRunningNfc,
                    height: 92,
                    caption:
                        '${state.selectedBrand.brandName}: ${state.selectedBrand.zoneDescriptionVi}',
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: <Widget>[
                      for (final preset in EkycAntennaProfile.presets)
                        ChoiceChip(
                          label: Text(
                            preset.brandName,
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight:
                                  state.selectedBrand.brandId == preset.brandId
                                  ? FontWeight.w700
                                  : FontWeight.w500,
                              color:
                                  state.selectedBrand.brandId == preset.brandId
                                  ? DrivoCheckoutTokens.electricTealDark
                                  : DrivoCheckoutTokens.bodyDark,
                            ),
                          ),
                          selected:
                              state.selectedBrand.brandId == preset.brandId,
                          selectedColor: DrivoCheckoutTokens.iceTintBg,
                          backgroundColor: DrivoCheckoutTokens.surfaceMuted,
                          side: BorderSide(
                            color: state.selectedBrand.brandId == preset.brandId
                                ? DrivoCheckoutTokens.electricTeal
                                : DrivoCheckoutTokens.cardBorder,
                          ),
                          visualDensity: VisualDensity.compact,
                          materialTapTargetSize:
                              MaterialTapTargetSize.shrinkWrap,
                          onSelected: (_) => notifier.selectBrand(preset),
                        ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: DrivoCheckoutTokens.surfaceMuted,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: DrivoCheckoutTokens.cardBorder),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          '${state.selectedBrand.zoneDescriptionVi}: ${state.selectedBrand.instructionVi}',
                          style: const TextStyle(
                            fontSize: 12.2,
                            fontWeight: FontWeight.w500,
                            color: DrivoCheckoutTokens.deepNavy,
                            height: 1.35,
                          ),
                        ),
                        const SizedBox(height: 4),
                        const Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Padding(
                              padding: EdgeInsets.only(top: 1),
                              child: Icon(
                                Icons.info_outline_rounded,
                                size: 14,
                                color: DrivoCheckoutTokens.dangerRed,
                              ),
                            ),
                            SizedBox(width: 5),
                            Expanded(
                              child: Text(
                                EkycAntennaProfile.metalCaseWarningVi,
                                style: TextStyle(
                                  fontSize: 11.6,
                                  fontWeight: FontWeight.w600,
                                  color: DrivoCheckoutTokens.dangerRed,
                                  height: 1.3,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 6),
                  SwitchListTile(
                    key: const Key('ekyc_has_nfc_switch'),
                    contentPadding: EdgeInsets.zero,
                    dense: true,
                    activeThumbColor: DrivoCheckoutTokens.surfaceWhite,
                    activeTrackColor: DrivoCheckoutTokens.electricTeal,
                    title: const Text(
                      'Thiết bị có phần cứng NFC',
                      style: TextStyle(
                        fontSize: 13.2,
                        fontWeight: FontWeight.w700,
                        color: DrivoCheckoutTokens.deepNavy,
                      ),
                    ),
                    subtitle: Text(
                      state.hardwareHasNfc ? 'Đọc chip BAC/PACE trực tiếp.' : 'Không có NFC -> Luồng dự phòng hậu kiểm tăng cường & giới hạn trần giá trị xe.',
                      style: const TextStyle(
                        fontSize: 11.8,
                        color: DrivoCheckoutTokens.bodySlate,
                      ),
                    ),
                    value: state.hardwareHasNfc,
                    onChanged: notifier.setHardwareHasNfc,
                  ),
                  if (!state.hardwareHasNfc) ...<Widget>[
                    const SizedBox(height: 6),
                    const DrivoTrustNoticeBanner(
                      key: Key('ekyc_non_nfc_fallback_card'),
                      tone: DrivoNoticeTone.warning,
                      icon: Icons.phonelink_erase_outlined,
                      title: 'Luồng dự phòng thiết bị không có NFC',
                      message: 'Bạn vẫn có thể định danh qua ảnh CCCD + Liveness. Hệ thống áp dụng hậu kiểm tăng cường và giới hạn trần giá trị xe thuê cho đến khi hoàn tất đọc chip NFC.',
                    ),
                  ],
                  if (state.progressPercent > 0) ...<Widget>[
                    const SizedBox(height: 8),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(999),
                      child: LinearProgressIndicator(
                        value: state.progressPercent / 100,
                        minHeight: 6,
                        backgroundColor: DrivoCheckoutTokens.iceTintBg,
                        valueColor: const AlwaysStoppedAnimation<Color>(
                          DrivoCheckoutTokens.electricTeal,
                        ),
                      ),
                    ),
                  ],
                  const SizedBox(height: 10),
                  DrivoGradientPillButton(
                    buttonKey: const Key('ekyc_start_btn'),
                    icon: Icons.nfc_rounded,
                    height: 46,
                    label: state.hardwareHasNfc
                        ? 'Đọc chip NFC CCCD + Liveness'
                        : 'Kích hoạt luồng dự phòng không NFC',
                    onPressed: state.isRunningNfc
                        ? null
                        : () => unawaited(notifier.startNfcAndLiveness()),
                  ),
                  if (state.verification != null) ...<Widget>[
                    const SizedBox(height: 10),
                    DrivoTrustNoticeBanner(
                      tone: state.verification!.fallbackRequired
                          ? DrivoNoticeTone.warning
                          : DrivoNoticeTone.emerald,
                      title: state.verification!.fallbackRequired
                          ? 'Đã ghi nhận luồng dự phòng không NFC'
                          : 'Xác minh NFC CCCD & Liveness thành công',
                      message: state.verification!.fallbackRequired
                          ? 'Luồng dự phòng: ${state.verification!.fallbackInstruction}'
                          : 'Xác minh thành công: ${state.verification!.kycLevelCode} · CCCD ${state.verification!.maskedCccd}',
                      messageKey: const Key('ekyc_result_text'),
                    ),
                  ],
                ],
              ),
            ),

            const SizedBox(height: 12),

            // 2. Nộp OCR GPLX + Huy hiệu xóa trắng bộ đệm ảnh khỏi RAM
            DrivoSectionCard(
              key: const Key('ekyc_license_section_card'),
              title: '2. Nộp OCR GPLX (Hậu kiểm SLA ≤ 2h · BR-01)',
              subtitle: 'Xác thực hạng bằng lái tương thích hộp số xe & tự động xóa ảnh tạm khỏi bộ nhớ',
              icon: Icons.badge_outlined,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  const DrivoTrustNoticeBanner(
                    key: Key('ekyc_buffer_wipe_badge'),
                    tone: DrivoNoticeTone.emerald,
                    icon: Icons.cleaning_services_outlined,
                    title: 'Bảo vệ bộ đệm RAM · Không lưu ảnh gốc trên máy',
                    message: 'Ảnh GPLX chỉ truyền mã hóa để hậu kiểm BR-01 và tự động ghi đè 0x00 xóa trắng khỏi RAM ngay sau khi gửi.',
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    key: const Key('ekyc_license_input'),
                    controller: _licenseNumberCtrl,
                    style: const TextStyle(
                      fontSize: 14.5,
                      fontWeight: FontWeight.w600,
                      color: DrivoCheckoutTokens.deepNavy,
                    ),
                    decoration: DrivoCheckoutTokens.floatingInputDecoration(
                      labelText:
                          'Số GPLX (chỉ gửi mã hóa, xóa ảnh khỏi RAM ngay)',
                      hintText: 'Nhập 12 chữ số GPLX',
                      prefixIcon: const Icon(
                        Icons.credit_card_outlined,
                        size: 20,
                        color: DrivoCheckoutTokens.electricTealDark,
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: <Widget>[
                      for (final cls in const <String>[
                        'B',
                        'B1_AT',
                        'B2',
                        'C1',
                        'C',
                      ])
                        ChoiceChip(
                          label: Text(
                            'Hạng $cls',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: _selectedClass == cls
                                  ? FontWeight.w700
                                  : FontWeight.w500,
                              color: _selectedClass == cls
                                  ? DrivoCheckoutTokens.electricTealDark
                                  : DrivoCheckoutTokens.bodyDark,
                            ),
                          ),
                          selected: _selectedClass == cls,
                          selectedColor: DrivoCheckoutTokens.iceTintBg,
                          backgroundColor: DrivoCheckoutTokens.surfaceMuted,
                          side: BorderSide(
                            color: _selectedClass == cls
                                ? DrivoCheckoutTokens.electricTeal
                                : DrivoCheckoutTokens.cardBorder,
                          ),
                          visualDensity: VisualDensity.compact,
                          materialTapTargetSize:
                              MaterialTapTargetSize.shrinkWrap,
                          onSelected: (_) {
                            setState(() {
                              _selectedClass = cls;
                              if (cls == 'B1_AT') {
                                _isAutomaticOnly = true;
                              }
                            });
                          },
                        ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    dense: true,
                    activeThumbColor: DrivoCheckoutTokens.surfaceWhite,
                    activeTrackColor: DrivoCheckoutTokens.electricTeal,
                    title: const Text(
                      'Hạng B chỉ số tự động (AT-only sau 01/01/2025)',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: DrivoCheckoutTokens.deepNavy,
                      ),
                    ),
                    value: _isAutomaticOnly,
                    onChanged: (v) {
                      setState(() {
                        _isAutomaticOnly = v;
                      });
                    },
                  ),
                  const SizedBox(height: 8),
                  DrivoGradientPillButton(
                    buttonKey: const Key('ekyc_submit_license_btn'),
                    icon: Icons.badge_outlined,
                    height: 46,
                    label: state.isSubmittingLicense
                        ? 'Đang mã hóa & gửi GPLX...'
                        : 'Gửi GPLX & Xóa ảnh tạm khỏi máy',
                    onPressed: state.isSubmittingLicense
                        ? null
                        : () {
                            unawaited(
                              notifier.submitDriverLicense(
                                submission: DriverLicenseSubmission(
                                  licenseNumber: _licenseNumberCtrl.text,
                                  licenseClass: _selectedClass,
                                  isAutomaticOnly: _isAutomaticOnly,
                                  issuedAtIso: '2020-06-01',
                                  expiresAtIso: '2030-06-01',
                                  holderBirthDateIso: '1995-04-15',
                                ),
                              ),
                            );
                          },
                  ),
                  if (state.licenseReceipt != null) ...<Widget>[
                    const SizedBox(height: 10),
                    DrivoTrustNoticeBanner(
                      key: const Key('ekyc_license_receipt_banner'),
                      tone: DrivoNoticeTone.emerald,
                      icon: Icons.check_circle_rounded,
                      title: 'Hồ sơ GPLX đã tiếp nhận hậu kiểm BR-01',
                      message:
                          'GPLX ${state.licenseReceipt!.maskedLicenseNumber} '
                          '(Hạng ${state.licenseReceipt!.licenseClass}) · '
                          '${state.licenseReceipt!.status} · Đã xóa ${state.buffersWipedCount} bộ đệm ảnh.',
                    ),
                  ],
                ],
              ),
            ),

            const SizedBox(height: 12),

            // 3. Quản lý Người lái phụ (0/2 -> 2/2)
            DrivoSectionCard(
              key: const Key('ekyc_secondary_drivers_card'),
              title:
                  '3. Người lái phụ được ủy quyền (${state.secondaryDrivers.length}/2)',
              subtitle:
                  'Mọi người cầm lái đều cần hoàn tất eKYC NFC & GPLX hợp lệ',
              icon: Icons.group_outlined,
              trailing: DrivoTripStatusPill(
                key: const Key('ekyc_secondary_driver_count_pill'),
                label: '${state.secondaryDrivers.length}/2',
                tone: state.secondaryDrivers.isEmpty
                    ? DrivoNoticeTone.info
                    : DrivoNoticeTone.emerald,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  const Text(
                    'Mọi người cầm lái bắt buộc đã eKYC NFC và có GPLX hợp lệ để được ghi vào hợp đồng & bảo hiểm chuyến.',
                    style: TextStyle(
                      fontSize: 12.2,
                      color: DrivoCheckoutTokens.bodySlate,
                      height: 1.4,
                    ),
                  ),
                  const SizedBox(height: 10),
                  if (state.secondaryDrivers.isEmpty)
                    Container(
                      padding: const EdgeInsets.all(11),
                      decoration: BoxDecoration(
                        color: DrivoCheckoutTokens.surfaceMuted,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                          color: DrivoCheckoutTokens.cardBorder,
                        ),
                      ),
                      child: const Row(
                        children: <Widget>[
                          Icon(
                            Icons.person_outline_rounded,
                            size: 18,
                            color: DrivoCheckoutTokens.mutedGray,
                          ),
                          SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              'Chưa có người lái phụ nào trong chuyến. Bạn có thể thêm tối đa 2 người đã xác minh.',
                              style: TextStyle(
                                fontSize: 12,
                                color: DrivoCheckoutTokens.bodySlate,
                              ),
                            ),
                          ),
                        ],
                      ),
                    )
                  else
                    for (final driver in state.secondaryDrivers) ...<Widget>[
                      Container(
                        margin: const EdgeInsets.only(bottom: 8),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 11,
                          vertical: 9,
                        ),
                        decoration: BoxDecoration(
                          color: DrivoCheckoutTokens.emeraldSoftBg,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: DrivoCheckoutTokens.emeraldSoftBorder,
                          ),
                        ),
                        child: Row(
                          children: <Widget>[
                            Container(
                              width: 34,
                              height: 34,
                              decoration: BoxDecoration(
                                color: DrivoCheckoutTokens.surfaceWhite,
                                borderRadius: BorderRadius.circular(10),
                              ),
                              alignment: Alignment.center,
                              child: const Icon(
                                Icons.verified_user_rounded,
                                size: 18,
                                color: DrivoCheckoutTokens.emeraldGreen,
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: <Widget>[
                                  Text(
                                    driver.displayName,
                                    style: const TextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w800,
                                      color: DrivoCheckoutTokens.deepNavy,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    'CCCD ${driver.maskedCccd} · GPLX hạng ${driver.licenseClass}',
                                    style: const TextStyle(
                                      fontSize: 11.8,
                                      color: DrivoCheckoutTokens.bodySlate,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const DrivoTripStatusPill(
                              label: 'Hợp lệ',
                              tone: DrivoNoticeTone.emerald,
                            ),
                          ],
                        ),
                      ),
                    ],
                  const SizedBox(height: 10),
                  SizedBox(
                    height: 46,
                    child: OutlinedButton.icon(
                      key: const Key('ekyc_add_secondary_driver_btn'),
                      onPressed: () {
                        final idx = state.secondaryDrivers.length + 1;
                        notifier.addSecondaryDriver(
                          SecondaryDriverProfile(
                            driverUserId: 'usr_co_driver_$idx',
                            displayName: 'Người lái phụ #$idx (Đã eKYC)',
                            maskedCccd: '079***000$idx',
                            licenseClass: 'B2',
                            ekycVerified: true,
                            licenseVerified: true,
                          ),
                        );
                      },
                      style: OutlinedButton.styleFrom(
                        foregroundColor: DrivoCheckoutTokens.deepNavy,
                        backgroundColor: DrivoCheckoutTokens.surfaceWhite,
                        side: const BorderSide(
                          color: DrivoCheckoutTokens.electricTeal,
                          width: 1.2,
                        ),
                        shape: const StadiumBorder(),
                        textStyle: const TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      icon: const Icon(
                        Icons.person_add_alt_1_outlined,
                        size: 18,
                        color: DrivoCheckoutTokens.electricTealDark,
                      ),
                      label: const Text('Thêm người lái phụ đã xác minh'),
                    ),
                  ),
                  if (state.errorMessage != null) ...<Widget>[
                    const SizedBox(height: 10),
                    DrivoTrustNoticeBanner(
                      tone: DrivoNoticeTone.danger,
                      title: 'Không thể cập nhật eKYC / người lái phụ',
                      message: state.errorMessage!,
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
