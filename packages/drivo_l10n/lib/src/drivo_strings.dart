import 'package:flutter/widgets.dart';

import 'generated/drivo_app_localizations.dart';
import 'generated/drivo_app_localizations_en.dart';
import 'generated/drivo_app_localizations_vi.dart';

/// Danh sách locale được hỗ trợ trên Drivo (tiếng Việt là ngôn ngữ mặc định).
abstract final class DrivoLocales {
  static const Locale vi = Locale('vi', 'VN');
  static const Locale en = Locale('en', 'US');

  static const List<Locale> supported = <Locale>[vi, en];
}

/// Chuỗi tĩnh mặc định (tiếng Việt) được giữ tương thích ngược hoàn toàn từ Phase 0.
abstract final class DrivoStrings {
  static const String appTitle = 'Drivo';
  static const String renterMode = 'Khách thuê';
  static const String ownerMode = 'Chủ xe';
  static const String transparentPricingNote =
      'Giá hiển thị đã gồm phí sàn & bảo hiểm cơ bản — phụ phí phát sinh (nếu có) được công bố minh bạch trước khi đặt.';
}

/// Bộ chuỗi đa ngôn ngữ đầy đủ `vi` (mặc định) và `en` được sinh tự động từ `flutter gen-l10n`
/// (`app_vi.arb` + `app_en.arb`), bảo toàn 100% tương thích ngược MVP + V1.5 + V2.0.
///
/// Tuân thủ quy chuẩn pháp lý & truyền thông Drivo:
/// - Không dùng từ cấm ("giá cuối", "100%", "tuyệt đối", "0 rủi ro").
/// - Không dùng "Ví" / "Ví Chủ xe" / "Nạp ví" — chỉ dùng "Thu nhập chờ thanh toán" / "Số dư đối soát".
final class DrivoL10n {
  const DrivoL10n(this.locale);

  final Locale locale;

  bool get isEnglish => locale.languageCode.toLowerCase() == 'en';

  DrivoAppLocalizations get gen => isEnglish ? _enGenerated : _viGenerated;

  static final DrivoAppLocalizations _viGenerated = DrivoAppLocalizationsVi();
  static final DrivoAppLocalizations _enGenerated = DrivoAppLocalizationsEn();

  static DrivoL10n of(BuildContext context) {
    return Localizations.of<DrivoL10n>(context, DrivoL10n) ??
        const DrivoL10n(DrivoLocales.vi);
  }

  static DrivoL10n forLocale(Locale locale) => DrivoL10n(locale);

  static const LocalizationsDelegate<DrivoL10n> delegate = _DrivoL10nDelegate();

  // App & Roles
  String get appTitle => gen.appTitle;
  String get renterMode => gen.renterMode;
  String get ownerMode => gen.ownerMode;
  String get transparentPricingNote => gen.transparentPricingNote;
  String get switchToOwner => gen.switchToOwner;
  String get switchToRenter => gen.switchToRenter;
  String get languageToggleLabel => gen.languageToggleLabel;
  String get languageVietnamese => gen.languageVietnamese;
  String get languageEnglish => gen.languageEnglish;

  // Navigation labels
  String get navExplore => gen.navExplore;
  String get navTrips => gen.navTrips;
  String get navInbox => gen.navInbox;
  String get navAccount => gen.navAccount;
  String get navOverview => gen.navOverview;
  String get navCalendar => gen.navCalendar;
  String get navRequests => gen.navRequests;
  String get navFleet => gen.navFleet;
  String get navEarnings => gen.navEarnings;

  // Auth & Granular Consent (Law 91/2025 + ND 356/2025)
  String get loginTitle => gen.loginTitle;
  String get otpLoginSubtitle => gen.otpLoginSubtitle;
  String get sendOtpSms => gen.sendOtpSms;
  String get sendOtpZalo => gen.sendOtpZalo;
  String get signInWithApple => gen.signInWithApple;
  String get signInWithGoogle => gen.signInWithGoogle;
  String get consentTitle => gen.consentTitle;
  String get consentBasicTitle => gen.consentBasicTitle;
  String get consentBiometricTitle => gen.consentBiometricTitle;
  String get consentTelematicsTitle => gen.consentTelematicsTitle;
  String get consentMarketingTitle => gen.consentMarketingTitle;

  // Pricing & Insurance (BR-03, BR-04)
  String get allInDailySuffix => gen.allInDailySuffix;
  String get allInWaterfallTitle => gen.allInWaterfallTitle;
  String get rentalBaseLabel => gen.rentalBaseLabel;
  String get serviceFeeLabel => gen.serviceFeeLabel;
  String get insuranceFeeLabel => gen.insuranceFeeLabel;
  String get deliveryFeeLabel => gen.deliveryFeeLabel;
  String get totalTripLabel => gen.totalTripLabel;
  String get securityDepositLabel => gen.securityDepositLabel;
  String get fineHoldNote => gen.fineHoldNote;
  String get insuranceDeductibleNotice => gen.insuranceDeductibleNotice;
  String get surchargeCapsTitle => gen.surchargeCapsTitle;

  // Owner Finance (NEVER "Ví")
  String get pendingEarningsTitle => gen.pendingEarningsTitle;
  String get tgttPayoutNotice => gen.tgttPayoutNotice;

  // Handover 16+ points (BR-06)
  String get handoverReportTitle => gen.handoverReportTitle;
  String get handoverCameraOnlyBadge => gen.handoverCameraOnlyBadge;
  String get gpsVerifiedLabel => gen.gpsVerifiedLabel;
  String get gpsMockWarningLabel => gen.gpsMockWarningLabel;

  // Profile & Account Deletion (Law 91/2025 & App Store)
  String get deleteAccountTitle => gen.deleteAccountTitle;
  String get deleteAccountStatutoryNote => gen.deleteAccountStatutoryNote;

  // V1.5 Smart Finance, Trust Score, Growth & Key-box
  String get guaranteeTitle => gen.guaranteeTitle;
  String get guaranteePreauthHoldLimitNote => gen.guaranteePreauthHoldLimitNote;
  String get trustProfileTitle => gen.trustProfileTitle;
  String get promoVaultTitle => gen.promoVaultTitle;
  String get referralTitle => gen.referralTitle;
  String get smartKeyboxTitle => gen.smartKeyboxTitle;
  String get ownerPnlTitle => gen.ownerPnlTitle;
  String get ownerTrackingTitle => gen.ownerTrackingTitle;
  String get noRemoteEngineCutoffNotice => gen.noRemoteEngineCutoffNotice;

  // V2.0 5-City Scale & Hourly 4h/6h/8h
  String get citySgnName => gen.citySgnName;
  String get cityHanName => gen.cityHanName;
  String get cityDadName => gen.cityDadName;
  String get cityCxrName => gen.cityCxrName;
  String get cityPqcName => gen.cityPqcName;
  String get exploreSelfDriveHeading => gen.exploreSelfDriveHeading;
  String get exploreHourlyBookingTitle => gen.exploreHourlyBookingTitle;
  String get exploreHourlyRequiresKeyless => gen.exploreHourlyRequiresKeyless;
  String get hourlyPackage4h => gen.hourlyPackage4h;
  String get hourlyPackage6h => gen.hourlyPackage6h;
  String get hourlyPackage8h => gen.hourlyPackage8h;

  // V2.0 Tier-2 Digital Key & Offline Basement Return
  String get digitalKeyTitle => gen.digitalKeyTitle;
  String get digitalKeySubtitle => gen.digitalKeySubtitle;
  String get digitalKeyBluetoothRationaleTitle =>
      gen.digitalKeyBluetoothRationaleTitle;
  String get digitalKeyBluetoothRationaleBody =>
      gen.digitalKeyBluetoothRationaleBody;
  String get digitalKeyBiometricPrompt => gen.digitalKeyBiometricPrompt;
  String get digitalKeyUnlockAction => gen.digitalKeyUnlockAction;
  String get digitalKeyLockAction => gen.digitalKeyLockAction;
  String get digitalKeyRefreshTokenAction => gen.digitalKeyRefreshTokenAction;
  String get digitalKeyTokenCachedBadge => gen.digitalKeyTokenCachedBadge;
  String get digitalKeyGeofenceReadyBadge => gen.digitalKeyGeofenceReadyBadge;
  String get digitalKeyFallbackTitle => gen.digitalKeyFallbackTitle;
  String get digitalKeyFallbackL1 => gen.digitalKeyFallbackL1;
  String get digitalKeyFallbackL2 => gen.digitalKeyFallbackL2;
  String get digitalKeyFallbackL3 => gen.digitalKeyFallbackL3;
  String get digitalKeyEmergencyTechCta => gen.digitalKeyEmergencyTechCta;
  String get digitalKeyBatteryVoltageLabel => gen.digitalKeyBatteryVoltageLabel;
  String get digitalKeyOfflineReturnTitle => gen.digitalKeyOfflineReturnTitle;
  String get digitalKeyOfflineReturnSubtitle =>
      gen.digitalKeyOfflineReturnSubtitle;
  String get digitalKeyOfflineReturnCta => gen.digitalKeyOfflineReturnCta;
  String get digitalKeyOfflineReturnSyncCta =>
      gen.digitalKeyOfflineReturnSyncCta;
  String get digitalKeyOfflineReturnQueuedBadge =>
      gen.digitalKeyOfflineReturnQueuedBadge;
  String get digitalKeyOfflineReturnSyncedBadge =>
      gen.digitalKeyOfflineReturnSyncedBadge;

  // V2.0 International Passport ICAO 9303 NFC & IDP BR-01
  String get passportKycTitle => gen.passportKycTitle;
  String get passportKycSubtitle => gen.passportKycSubtitle;
  String get passportMrzDocumentLabel => gen.passportMrzDocumentLabel;
  String get passportDobLabel => gen.passportDobLabel;
  String get passportExpiryLabel => gen.passportExpiryLabel;
  String get passportStartNfcCta => gen.passportStartNfcCta;
  String get passportLicenseTypeLabel => gen.passportLicenseTypeLabel;
  String get passportLicenseVnConverted => gen.passportLicenseVnConverted;
  String get passportLicenseVienna1968 => gen.passportLicenseVienna1968;
  String get passportLicenseGeneva1949 => gen.passportLicenseGeneva1949;
  String get passportLicenseForeignRaw => gen.passportLicenseForeignRaw;
  String get passportSelfDriveApprovedBadge =>
      gen.passportSelfDriveApprovedBadge;
  String get passportSelfDriveBlockedTitle => gen.passportSelfDriveBlockedTitle;
  String get passportSelfDriveBlockedBody => gen.passportSelfDriveBlockedBody;
  String get passportBookChauffeurCta => gen.passportBookChauffeurCta;

  // V2.0 Yellow-Plate Chauffeur, Empty-Leg, RFQ & B2B Driver
  String get chauffeurServiceTitle => gen.chauffeurServiceTitle;
  String get emptyLegServiceTitle => gen.emptyLegServiceTitle;
  String get rfqEventsServiceTitle => gen.rfqEventsServiceTitle;
  String get b2bDriverPortalTitle => gen.b2bDriverPortalTitle;
  String get chauffeurWholeVehicleOnlyNotice =>
      gen.chauffeurWholeVehicleOnlyNotice;
  String get chauffeurDrivingHoursLimitNotice =>
      gen.chauffeurDrivingHoursLimitNotice;

  // V2.0 Dual-GPS SOC 24/7
  String get dualGpsTitle => gen.dualGpsTitle;
  String get dualGpsPrimaryWiredLabel => gen.dualGpsPrimaryWiredLabel;
  String get dualGpsSecondaryHiddenLabel => gen.dualGpsSecondaryHiddenLabel;
  String get dualGpsSocSlaNotice => gen.dualGpsSocSlaNotice;

  // V2.0 Trust Score ML v2, Dynamic Pricing & EV OEM
  String get trustMlV2BadgeShadow => gen.trustMlV2BadgeShadow;
  String get trustMlV2BadgeActive => gen.trustMlV2BadgeActive;
  String get trustMlV2TripsGateLabel => gen.trustMlV2TripsGateLabel;
  String get trustMlV2TopReasonsTitle => gen.trustMlV2TopReasonsTitle;
  String get trustMlV2AppealCta => gen.trustMlV2AppealCta;
  String get dynamicPricingTitle => gen.dynamicPricingTitle;
  String get dynamicPricingFreezeNotice => gen.dynamicPricingFreezeNotice;
  String get evOemConsentTitle => gen.evOemConsentTitle;
  String get evOemConsentSubtitle => gen.evOemConsentSubtitle;
  String get evOemConnectCta => gen.evOemConnectCta;
  String get evOemFallbackOcrNotice => gen.evOemFallbackOcrNotice;
  String get evOemLiveSocLabel => gen.evOemLiveSocLabel;
  String get evOemEstimatedRangeLabel => gen.evOemEstimatedRangeLabel;
  String get evOemChargingStatusLabel => gen.evOemChargingStatusLabel;
  String get evOemPartnerInvoiceSyncLabel => gen.evOemPartnerInvoiceSyncLabel;

  // V2.0 Bilingual Legal Document Templates
  String get contractTemplateTitle => gen.contractTemplateTitle;
  String get contractTemplateHeader => gen.contractTemplateHeader;
  String get contractTemplateDepositClause => gen.contractTemplateDepositClause;
  String get contractTemplateLiabilityClause =>
      gen.contractTemplateLiabilityClause;
  String get contractTemplateElectronicSignClause =>
      gen.contractTemplateElectronicSignClause;
  String get handoverTemplateTitle => gen.handoverTemplateTitle;
  String get handoverTemplateChecklistClause =>
      gen.handoverTemplateChecklistClause;
  String get handoverTemplateOfflineBasementClause =>
      gen.handoverTemplateOfflineBasementClause;
  String get handoverTemplateWormIntegrityClause =>
      gen.handoverTemplateWormIntegrityClause;
  String get insuranceExclusionsTemplateTitle =>
      gen.insuranceExclusionsTemplateTitle;
  String get insuranceExclusionsDeductibleClause =>
      gen.insuranceExclusionsDeductibleClause;
  String get insuranceExclusionsAlcoholDrugClause =>
      gen.insuranceExclusionsAlcoholDrugClause;
  String get insuranceExclusionsUnauthorizedDriverClause =>
      gen.insuranceExclusionsUnauthorizedDriverClause;
  String get insuranceExclusionsOffroadWaterClause =>
      gen.insuranceExclusionsOffroadWaterClause;
  String get insuranceExclusionsAdasSensorClause =>
      gen.insuranceExclusionsAdasSensorClause;
}

final class _DrivoL10nDelegate extends LocalizationsDelegate<DrivoL10n> {
  const _DrivoL10nDelegate();

  @override
  bool isSupported(Locale locale) =>
      locale.languageCode == 'vi' || locale.languageCode == 'en';

  @override
  Future<DrivoL10n> load(Locale locale) async => DrivoL10n(locale);

  @override
  bool shouldReload(covariant LocalizationsDelegate<DrivoL10n> old) => false;
}
