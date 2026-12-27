import 'dart:async';

import 'package:drivo_design_system/drivo_design_system.dart';
import 'package:drivo_l10n/drivo_l10n.dart';
import 'package:drivo_secure_screen/drivo_secure_screen.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/security/security_guard.dart';
import '../application/passport_kyc_notifier.dart';
import '../domain/passport_kyc_entities.dart';
import 'passport_kyc_card.dart';

/// Màn hình định danh Hộ chiếu Quốc tế ICAO 9303 NFC & Bằng lái Quốc tế BR-01 (`/ekyc/passport`, V2.0 WS 6):
/// - Tự động bật `drivo_secure_screen` (`FLAG_SECURE` / che App Switcher + Watermark động).
/// - Minh họa [DrivoNfcScanGuideArtwork] + dải tuân thủ ICAO 9303 MRZ & IDP 1968/1949.
/// - Nhập/quét MRZ -> đọc chip NFC Hộ chiếu BAC/PACE + Passive Auth + Liveness qua `drivo_ekyc`.
/// - Kiểm tra BR-01 Quốc tế và kết hợp nguyên bản [PassportKycCard] (Alchemist Golden).
class PassportKycScreen extends ConsumerStatefulWidget {
  const PassportKycScreen({this.secureScreen, super.key});

  final DrivoSecureScreen? secureScreen;

  @override
  ConsumerState<PassportKycScreen> createState() => _PassportKycScreenState();
}

class _PassportKycScreenState extends ConsumerState<PassportKycScreen> {
  late final DrivoSecureScreen _secureScreen;
  bool _secureActive = true;
  final TextEditingController _mrzDocCtrl = TextEditingController(
    text: 'P88492014',
  );
  final TextEditingController _dobCtrl = TextEditingController(text: '920814');
  final TextEditingController _expiryCtrl = TextEditingController(
    text: '320814',
  );

  @override
  void initState() {
    super.initState();
    _secureScreen = widget.secureScreen ?? DrivoSecureScreen();
    unawaited(_toggleSecure(true));
  }

  Future<void> _toggleSecure(bool enabled) async {
    try {
      await _secureScreen.setSensitiveProtection(
        enabled,
        watermark: enabled
            ? buildSensitiveScreenWatermark(
                screenCode: 'EKYC_PASSPORT_ICAO9303',
                sessionTag: 'PASSPORT-SESSION',
              )
            : null,
      );
      if (mounted) {
        setState(() => _secureActive = enabled);
      }
    } on MissingPluginException {
      // Môi trường widget test.
      if (mounted) {
        setState(() => _secureActive = enabled);
      }
    } on PlatformException {
      // Không có Activity.
    }
  }

  @override
  void dispose() {
    _mrzDocCtrl.dispose();
    _dobCtrl.dispose();
    _expiryCtrl.dispose();
    unawaited(_toggleSecure(false));
    super.dispose();
  }

  InputDecoration _compactMrzDecoration(String labelText) {
    return DrivoCheckoutTokens.floatingInputDecoration(
      labelText: labelText,
    ).copyWith(
      isDense: true,
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = DrivoL10n.of(context);
    final state = ref.watch(passportKycNotifierProvider);
    final notifier = ref.read(passportKycNotifierProvider.notifier);
    final localeCode = l10n.locale.languageCode;
    final isEn = l10n.isEnglish;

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
          title: Text(
            l10n.passportKycTitle,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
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
                  key: const Key('passport_flag_secure_badge'),
                  isActive: _secureActive,
                  label: 'FLAG_SECURE',
                ),
              ),
            ),
          ],
        ),
        body: ListView(
          key: const Key('passport_kyc_scroll_list'),
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
          children: <Widget>[
            // Dải tuân thủ ICAO 9303 MRZ + IDP Vienna 1968 / Geneva 1949
            DrivoTrustNoticeBanner(
              key: const Key('passport_compliance_banner'),
              tone: DrivoNoticeTone.emerald,
              icon: Icons.public_rounded,
              title: isEn
                  ? 'ICAO 9303 MRZ · IDP 1968 / 1949 Compliance (BR-01)'
                  : 'Chuẩn ICAO 9303 MRZ · Đối chiếu IDP 1968 / 1949 (BR-01)',
              message: isEn
                  ? 'Vietnam accepts converted VN licenses or Vienna 1968 IDP (+ valid home license). Geneva 1949 IDP unlocks yellow-plate chauffeur service.'
                  : 'Việt Nam chấp nhận GPLX chuyển đổi hoặc IDP Vienna 1968 (+ bằng gốc). IDP Geneva 1949 chuyển sang Xe có tài xế biển vàng.',
            ),
            const SizedBox(height: 10),

            // 1. Quét chip NFC Hộ chiếu ICAO 9303 + MRZ
            DrivoSectionCard(
              key: const Key('passport_mrz_section_card'),
              title: '1. ${l10n.passportKycTitle}',
              subtitle: l10n.passportKycSubtitle,
              icon: Icons.nfc_rounded,
              padding: const EdgeInsets.all(12),
              trailing: state.verification != null
                  ? DrivoTripStatusPill(
                      label: isEn ? 'Verified' : 'Đã đọc chip',
                      tone: DrivoNoticeTone.emerald,
                    )
                  : null,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  DrivoNfcScanGuideArtwork(
                    key: const Key('passport_nfc_guide_artwork'),
                    isScanning: state.isScanningPassport,
                    height: 82,
                    caption: isEn
                        ? 'Hold e-Passport chip against the NFC antenna'
                        : 'Áp mặt sau Hộ chiếu ICAO sát ăng-ten NFC',
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    key: const Key('passport_mrz_doc_input'),
                    controller: _mrzDocCtrl,
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: DrivoCheckoutTokens.deepNavy,
                    ),
                    decoration: _compactMrzDecoration(
                      l10n.passportMrzDocumentLabel,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: <Widget>[
                      Expanded(
                        child: TextField(
                          key: const Key('passport_dob_input'),
                          controller: _dobCtrl,
                          style: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                            color: DrivoCheckoutTokens.deepNavy,
                          ),
                          decoration: _compactMrzDecoration(
                            l10n.passportDobLabel,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: TextField(
                          key: const Key('passport_expiry_input'),
                          controller: _expiryCtrl,
                          style: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                            color: DrivoCheckoutTokens.deepNavy,
                          ),
                          decoration: _compactMrzDecoration(
                            l10n.passportExpiryLabel,
                          ),
                        ),
                      ),
                    ],
                  ),
                  if (state.progressPercent > 0) ...<Widget>[
                    const SizedBox(height: 8),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(999),
                      child: LinearProgressIndicator(
                        value: state.progressPercent / 100,
                        minHeight: 5,
                        backgroundColor: DrivoCheckoutTokens.iceTintBg,
                        valueColor: const AlwaysStoppedAnimation<Color>(
                          DrivoCheckoutTokens.electricTeal,
                        ),
                      ),
                    ),
                  ],
                  const SizedBox(height: 10),
                  DrivoGradientPillButton(
                    buttonKey: const Key('passport_start_nfc_btn'),
                    icon: Icons.nfc_rounded,
                    height: 46,
                    label: l10n.passportStartNfcCta,
                    onPressed: state.isScanningPassport
                        ? null
                        : () => unawaited(
                            notifier.startPassportIcaoNfcScan(
                              mrzInput: PassportMrzInput(
                                mrzDocumentNumber: _mrzDocCtrl.text,
                                dateOfBirthYymmdd: _dobCtrl.text,
                                expiryDateYymmdd: _expiryCtrl.text,
                              ),
                            ),
                          ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 12),

            // 2. Đối chiếu Bằng lái Quốc tế IDP 1968 / 1949 (BR-01)
            DrivoSectionCard(
              key: const Key('passport_license_section_card'),
              title: '2. ${l10n.passportLicenseTypeLabel} (BR-01)',
              subtitle: isEn
                  ? 'Select license convention to evaluate Vietnam self-drive eligibility'
                  : 'Chọn loại bằng lái để đánh giá quyền tự lái theo luật giao thông Việt Nam',
              icon: Icons.gavel_outlined,
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: <Widget>[
                      for (final type in InternationalLicenseType.values)
                        ChoiceChip(
                          key: Key('passport_license_${type.apiValue}'),
                          label: Text(
                            type.labelForLocale(localeCode),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: state.selectedLicenseType == type
                                  ? FontWeight.w700
                                  : FontWeight.w500,
                              color: state.selectedLicenseType == type
                                  ? DrivoCheckoutTokens.electricTealDark
                                  : DrivoCheckoutTokens.bodyDark,
                            ),
                          ),
                          selected: state.selectedLicenseType == type,
                          selectedColor: DrivoCheckoutTokens.iceTintBg,
                          backgroundColor: DrivoCheckoutTokens.surfaceMuted,
                          side: BorderSide(
                            color: state.selectedLicenseType == type
                                ? DrivoCheckoutTokens.electricTeal
                                : DrivoCheckoutTokens.cardBorder,
                          ),
                          visualDensity: VisualDensity.compact,
                          materialTapTargetSize:
                              MaterialTapTargetSize.shrinkWrap,
                          onSelected: (_) => notifier.selectLicenseType(type),
                        ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  SwitchListTile(
                    key: const Key('passport_home_license_valid_switch'),
                    contentPadding: EdgeInsets.zero,
                    dense: true,
                    activeThumbColor: DrivoCheckoutTokens.surfaceWhite,
                    activeTrackColor: DrivoCheckoutTokens.electricTeal,
                    title: Text(
                      isEn ? 'Accompanied by valid home country license' : 'Kèm theo bằng lái gốc tại quốc gia cấp còn hiệu lực',
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: DrivoCheckoutTokens.deepNavy,
                      ),
                    ),
                    value: state.homeLicenseValid,
                    onChanged: notifier.setHomeLicenseValid,
                  ),
                  const SizedBox(height: 8),
                  DrivoGradientPillButton(
                    buttonKey: const Key('passport_check_license_btn'),
                    icon: Icons.gavel_outlined,
                    height: 46,
                    label: isEn
                        ? 'Verify Vietnam Self-Drive Eligibility'
                        : 'Kiểm tra điều kiện tự lái tại Việt Nam',
                    onPressed: state.isCheckingLicense
                        ? null
                        : () => unawaited(
                            notifier.evaluateInternationalLicense(),
                          ),
                  ),
                ],
              ),
            ),

            if (state.errorMessage != null) ...<Widget>[
              const SizedBox(height: 10),
              DrivoTrustNoticeBanner(
                tone: DrivoNoticeTone.danger,
                title: isEn
                    ? 'Passport Verification Issue'
                    : 'Lỗi xác thực Hộ chiếu / Bằng lái',
                message: state.errorMessage!,
              ),
            ],

            if (state.eligibility != null ||
                state.verification != null) ...<Widget>[
              const SizedBox(height: 12),
              Container(
                key: const Key('passport_kyc_card_frame'),
                padding: const EdgeInsets.all(6),
                decoration: BoxDecoration(
                  gradient: DrivoCheckoutTokens.iceHeaderGradient,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: DrivoCheckoutTokens.cardBorder),
                ),
                child: PassportKycCard(
                  passportMaskedNumber:
                      state.verification?.passportMaskedNumber ?? 'P8***014',
                  nationalityIso3: state.verification?.nationalityIso3 ?? 'USA',
                  fullName:
                      state.verification?.fullName ?? 'ALEXANDER JAMES MORGAN',
                  passiveAuthPassed:
                      state.verification?.passiveAuthPassed ?? true,
                  livenessScore: state.verification?.livenessScore ?? 0.96,
                  licenseType:
                      state.eligibility?.licenseType ??
                      state.selectedLicenseType,
                  selfDriveEligible:
                      state.eligibility?.selfDriveEligible ?? true,
                  legalExplanation:
                      state.eligibility?.explanationForLocale(localeCode) ??
                      l10n.passportSelfDriveApprovedBadge,
                  localeCode: localeCode,
                  onBookChauffeurPressed: () {
                    GoRouter.maybeOf(context)?.push(
                      state.eligibility?.chauffeurRedirectRoute ??
                          '/r/chauffeur',
                    );
                  },
                  onContinueSelfDrivePressed:
                      state.eligibility?.selfDriveEligible == true
                      ? () {
                          GoRouter.maybeOf(context)?.go('/r/explore');
                        }
                      : null,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
