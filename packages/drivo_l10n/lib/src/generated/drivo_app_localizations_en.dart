// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'drivo_app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class DrivoAppLocalizationsEn extends DrivoAppLocalizations {
  DrivoAppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get appTitle => 'Drivo';

  @override
  String get renterMode => 'Renter';

  @override
  String get ownerMode => 'Owner';

  @override
  String get transparentPricingNote =>
      'Displayed price includes platform fee & basic trip insurance — any post-trip surcharges are disclosed upfront with caps.';

  @override
  String get switchToOwner => 'Switch to Owner';

  @override
  String get switchToRenter => 'Switch to Renter';

  @override
  String get languageToggleLabel => 'Language';

  @override
  String get languageVietnamese => 'Tiếng Việt (VI)';

  @override
  String get languageEnglish => 'English (EN)';

  @override
  String get navExplore => 'Explore';

  @override
  String get navTrips => 'Trips';

  @override
  String get navInbox => 'Inbox';

  @override
  String get navAccount => 'Account';

  @override
  String get navOverview => 'Overview';

  @override
  String get navCalendar => 'Calendar';

  @override
  String get navRequests => 'Requests';

  @override
  String get navFleet => 'Fleet';

  @override
  String get navEarnings => 'Earnings';

  @override
  String get loginTitle => 'Sign in to Drivo';

  @override
  String get otpLoginSubtitle =>
      'Transparent daily self-drive car rental with TGTT-secured payments.';

  @override
  String get sendOtpSms => 'Send SMS OTP';

  @override
  String get sendOtpZalo => 'Send Zalo OTP';

  @override
  String get signInWithApple => 'Sign in with Apple';

  @override
  String get signInWithGoogle => 'Continue with Google';

  @override
  String get consentTitle => 'Personal Data Consent (Law 91/2025)';

  @override
  String get consentBasicTitle => '1. Basic contract & booking data (Required)';

  @override
  String get consentBiometricTitle =>
      '2. Biometric & ID data — CCCD NFC, Passport NFC, Liveness, Driver License, VNeID (Required to rent)';

  @override
  String get consentTelematicsTitle =>
      '3. Vehicle GPS & telematics safety disclosure (Separate consent)';

  @override
  String get consentMarketingTitle =>
      '4. Promotions & product updates (Optional — OFF by default)';

  @override
  String get allInDailySuffix => '/day';

  @override
  String get allInWaterfallTitle => '2-Layer All-in Price Breakdown';

  @override
  String get rentalBaseLabel => 'Owner rental rate (R)';

  @override
  String get serviceFeeLabel => 'Platform service fee (c_r)';

  @override
  String get insuranceFeeLabel => 'Trip material insurance (I)';

  @override
  String get deliveryFeeLabel => 'Delivery fee (D)';

  @override
  String get totalTripLabel => 'Standard trip total';

  @override
  String get securityDepositLabel =>
      'Trip guarantee deposit (held at licensed PSP/Bank)';

  @override
  String get fineHoldNote =>
      'A small deposit portion may remain held at PSP/Bank up to 30 days for traffic fine verification.';

  @override
  String get insuranceDeductibleNotice =>
      'Up to 2,000,000 VND/incident for claims accepted by the insurer; excluded cases are indemnified under the rental contract.';

  @override
  String get surchargeCapsTitle =>
      'Standard Capped Post-Trip Surcharges (BR-03)';

  @override
  String get pendingEarningsTitle =>
      'Pending Earnings (Reconciliation Balance)';

  @override
  String get tgttPayoutNotice =>
      'Funds remain with licensed PSP/Bank (TGTT). Settled T+1 after the 24h post-trip dispute window to your verified bank account.';

  @override
  String get handoverReportTitle => '16+ Point Digital Handover Report';

  @override
  String get handoverCameraOnlyBadge =>
      'Camera-only · Gallery blocked · WORM SHA-256';

  @override
  String get gpsVerifiedLabel => 'GPS verified';

  @override
  String get gpsMockWarningLabel => 'MOCK GPS flagged';

  @override
  String get deleteAccountTitle => 'Delete Account';

  @override
  String get deleteAccountStatutoryNote =>
      'Account deletion is blocked during active trips, open disputes, or negative reconciliation balance. Statutory tax/contract records remain archived as required by law.';

  @override
  String get guaranteeTitle => 'Trip Guarantee & Card Pre-auth';

  @override
  String get guaranteePreauthHoldLimitNote =>
      'Card Pre-auth holds expire within 7 days (PCI DSS SAQ-A Hosted 3DS2) and are never used for 30-day traffic fine holds.';

  @override
  String get trustProfileTitle => 'Drivo Trust Profile';

  @override
  String get promoVaultTitle => 'Promo & Voucher Vault';

  @override
  String get referralTitle => '2-Way Referral Program';

  @override
  String get smartKeyboxTitle => 'Tier-1 Smart Key-box PIN';

  @override
  String get ownerPnlTitle => 'Vehicle P&L Analytics';

  @override
  String get ownerTrackingTitle => 'GPS Security Tracking';

  @override
  String get noRemoteEngineCutoffNotice =>
      'Safety policy: Remote engine cut-off is strictly prohibited.';

  @override
  String get citySgnName => 'Ho Chi Minh City';

  @override
  String get cityHanName => 'Hanoi';

  @override
  String get cityDadName => 'Da Nang';

  @override
  String get cityCxrName => 'Nha Trang (Khanh Hoa)';

  @override
  String get cityPqcName => 'Phu Quoc (Kien Giang)';

  @override
  String get exploreSelfDriveHeading => 'Nationwide Self-Drive Cars · 5 Cities';

  @override
  String get exploreHourlyBookingTitle => 'Hourly Self-Drive (4h / 6h / 8h)';

  @override
  String get exploreHourlyRequiresKeyless =>
      'Enabled only on vehicles with stable Tier-2 IoT Keyless and positive CM1.';

  @override
  String get hourlyPackage4h => '4-Hour Package (Tier-2 IoT · CM1 > 0)';

  @override
  String get hourlyPackage6h => '6-Hour Package (Tier-2 IoT · CM1 > 0)';

  @override
  String get hourlyPackage8h => '8-Hour Package (Tier-2 IoT · CM1 > 0)';

  @override
  String get digitalKeyTitle => 'Tier-2 Digital Key';

  @override
  String get digitalKeySubtitle =>
      'Unlock your car via offline Bluetooth BLE Challenge-Response even inside basement garages.';

  @override
  String get digitalKeyBluetoothRationaleTitle =>
      'Why does Drivo request Bluetooth?';

  @override
  String get digitalKeyBluetoothRationaleBody =>
      'Drivo uses Bluetooth strictly while the app is in foreground to communicate with the vehicle IoT lock box (Android neverForLocation — ZERO background location tracking).';

  @override
  String get digitalKeyBiometricPrompt =>
      'Authenticate with biometrics to activate Digital Key';

  @override
  String get digitalKeyUnlockAction => 'Unlock Vehicle (BLE / 4G)';

  @override
  String get digitalKeyLockAction => 'Lock Vehicle (BLE / 4G)';

  @override
  String get digitalKeyRefreshTokenAction => 'Refresh Offline Token (Ed25519)';

  @override
  String get digitalKeyTokenCachedBadge =>
      'Ed25519 Offline Access Token securely cached';

  @override
  String get digitalKeyGeofenceReadyBadge => 'Within 500m radius · BLE ready';

  @override
  String get digitalKeyFallbackTitle => '3-Tier Keyless Fallback (High SLA)';

  @override
  String get digitalKeyFallbackL1 =>
      'Tier 1: Local BLE Challenge-Response / 4G remote command';

  @override
  String get digitalKeyFallbackL2 => 'Tier 2: Key-box keypad one-time OTP';

  @override
  String get digitalKeyFallbackL3 =>
      'Tier 3: Emergency physical Smart Key-box + remote tech support (SLA <= 5 min)';

  @override
  String get digitalKeyEmergencyTechCta =>
      'Call Remote Tech Support (<= 5 min)';

  @override
  String get digitalKeyBatteryVoltageLabel => 'Vehicle battery voltage';

  @override
  String get digitalKeyOfflineReturnTitle => 'Offline Basement Return';

  @override
  String get digitalKeyOfflineReturnSubtitle =>
      'Complete 16+ pt Check-out, hardware-sign via Keystore/Secure Enclave with monotonic timestamp, BLE-lock vehicle, and sync to WORM once online.';

  @override
  String get digitalKeyOfflineReturnCta =>
      'Hardware-Sign & BLE-Lock Basement Return';

  @override
  String get digitalKeyOfflineReturnSyncCta =>
      'Sync Offline Return Bundle to WORM';

  @override
  String get digitalKeyOfflineReturnQueuedBadge =>
      'Hardware-signed & saved to SQLite (awaiting network sync)';

  @override
  String get digitalKeyOfflineReturnSyncedBadge =>
      'Hardware signature verified & synced to WORM';

  @override
  String get passportKycTitle => 'International Passport eKYC (ICAO 9303 NFC)';

  @override
  String get passportKycSubtitle =>
      'Scan MRZ, read ICAO 9303 e-Passport NFC chip (BAC/PACE), and verify international driving permit (BR-01).';

  @override
  String get passportMrzDocumentLabel => 'Passport Number (MRZ)';

  @override
  String get passportDobLabel => 'Date of Birth (YYMMDD)';

  @override
  String get passportExpiryLabel => 'Expiry Date (YYMMDD)';

  @override
  String get passportStartNfcCta => 'Read e-Passport NFC Chip & Liveness';

  @override
  String get passportLicenseTypeLabel => 'International Driving License Type';

  @override
  String get passportLicenseVnConverted =>
      'Valid Converted Vietnamese Driver License';

  @override
  String get passportLicenseVienna1968 =>
      'Vienna 1968 Convention IDP + Valid Home License';

  @override
  String get passportLicenseGeneva1949 =>
      'Geneva 1949 Convention IDP (Not valid for self-drive in Vietnam)';

  @override
  String get passportLicenseForeignRaw =>
      'Unconverted Foreign License / Without 1968 IDP';

  @override
  String get passportSelfDriveApprovedBadge =>
      'Legally eligible for Self-Drive rental in Vietnam';

  @override
  String get passportSelfDriveBlockedTitle =>
      'Self-Drive Locked Under Vietnam Road Traffic Law';

  @override
  String get passportSelfDriveBlockedBody =>
      'Vietnam traffic law only recognizes a valid Vietnamese driver license or a Vienna 1968 Convention International Driving Permit accompanied by your valid home license. Geneva 1949 IDPs and raw foreign licenses are not permitted for self-drive.';

  @override
  String get passportBookChauffeurCta => 'Book Chauffeur Service';

  @override
  String get chauffeurServiceTitle => 'Chauffeur Service (Yellow-Plate ND 158)';

  @override
  String get emptyLegServiceTitle => 'Empty-Leg Deals (Whole-Vehicle Charter)';

  @override
  String get rfqEventsServiceTitle => 'Multi-Stop & Event Quotes (RFQ)';

  @override
  String get b2bDriverPortalTitle => 'Corporate Driver Portal (B2B)';

  @override
  String get chauffeurWholeVehicleOnlyNotice =>
      'Legal policy: Whole-vehicle charter under transport contract only; single-seat sales or multi-renter pooling are strictly prohibited.';

  @override
  String get chauffeurDrivingHoursLimitNotice =>
      'Road Traffic Safety Law 2024 limit: Maximum 4h continuous driving and 10h daily driving per driver.';

  @override
  String get dualGpsTitle => 'Dual-GPS Security & 24/7 SOC Center';

  @override
  String get dualGpsPrimaryWiredLabel => 'Primary Tracker (Wired ACC Power)';

  @override
  String get dualGpsSecondaryHiddenLabel =>
      'Secondary Tracker (Hidden Battery)';

  @override
  String get dualGpsSocSlaNotice =>
      'L4 tamper alerts wake 24/7 SOC with under-10-minute response SLA — remote engine cut-off is strictly prohibited.';

  @override
  String get trustMlV2BadgeShadow => 'ML v2 Champion-Challenger (Shadow)';

  @override
  String get trustMlV2BadgeActive => 'ML v2 Active Decision';

  @override
  String get trustMlV2TripsGateLabel =>
      'ML Data Gate Progress (>= 10,000 labeled trips)';

  @override
  String get trustMlV2TopReasonsTitle =>
      'Top 3 Explainable Trust Score Factors';

  @override
  String get trustMlV2AppealCta => 'Request Human Review (Law 91/2025)';

  @override
  String get dynamicPricingTitle => 'Revenue-Optimized Suggested Price';

  @override
  String get dynamicPricingFreezeNotice =>
      'Suggestions stay clamped within owner floor/ceiling bounds and freeze immediately upon booking.';

  @override
  String get evOemConsentTitle => 'EV OEM Telemetry Connection (OAuth2)';

  @override
  String get evOemConsentSubtitle =>
      'Owner consent enables live %SoC, Estimated Range, charging status, and partner charging invoice sync.';

  @override
  String get evOemConnectCta => 'Authorize EV OEM OAuth2';

  @override
  String get evOemFallbackOcrNotice =>
      'Automatically falls back to ML Kit dashboard OCR + ΔSoC settlement when OEM telemetry is unavailable.';

  @override
  String get evOemLiveSocLabel => 'Live Battery Level (%SoC)';

  @override
  String get evOemEstimatedRangeLabel => 'Estimated Range';

  @override
  String get evOemChargingStatusLabel => 'Charging Status';

  @override
  String get evOemPartnerInvoiceSyncLabel => 'Partner Charging Invoice Sync';

  @override
  String get contractTemplateTitle =>
      'Bilingual Electronic Rental Contract (E-Transactions Law 2023)';

  @override
  String get contractTemplateHeader =>
      'Agreement executed between VNeID-verified Owner and eKYC NFC / ICAO 9303 Passport-verified Renter on the Drivo platform.';

  @override
  String get contractTemplateDepositClause =>
      'Booking and security deposits (Civil Code Art. 328) are held exclusively with licensed Vietnamese PSP/Bank partners (TGTT).';

  @override
  String get contractTemplateLiabilityClause =>
      'Both parties verify vehicle condition via the immutable 16+ point WORM SHA-256 Digital Handover Report at check-in and check-out.';

  @override
  String get contractTemplateElectronicSignClause =>
      'CA OTP electronic signatures bound to UTC server timestamps carry full legal validity under Vietnamese law.';

  @override
  String get handoverTemplateTitle =>
      '16+ Point Digital Handover Report Template (WORM)';

  @override
  String get handoverTemplateChecklistClause =>
      'Direct camera capture of at least 16 exterior, interior, ODO, and fuel/%SoC checkpoints is mandatory — gallery uploads are blocked.';

  @override
  String get handoverTemplateOfflineBasementClause =>
      'During offline basement returns, the checkout bundle is hardware-signed via Keystore/Secure Enclave with a monotonic timestamp and synced to WORM once online.';

  @override
  String get handoverTemplateWormIntegrityClause =>
      'Every evidence artifact carries an immutable timestamp/GPS watermark and SHA-256 digest archived in WORM storage.';

  @override
  String get insuranceExclusionsTemplateTitle =>
      'Trip Material Insurance Exclusions Schedule';

  @override
  String get insuranceExclusionsDeductibleClause =>
      'Standard per-incident deductible applies for covered events accepted by the licensed insurance partner.';

  @override
  String get insuranceExclusionsAlcoholDrugClause =>
      'Coverage is excluded if the driver operates the vehicle under the influence of alcohol or prohibited substances.';

  @override
  String get insuranceExclusionsUnauthorizedDriverClause =>
      'Coverage is excluded for unauthorized drivers or drivers lacking a legally valid driving license class (BR-01).';

  @override
  String get insuranceExclusionsOffroadWaterClause =>
      'Hydro-lock engine damage from entering flooded roads or off-road operation outside public roads is excluded.';

  @override
  String get insuranceExclusionsAdasSensorClause =>
      'Impact damage to ADAS/Radar/Camera sensor zones or chassis structure is escalated directly to insurer appraisal.';
}
