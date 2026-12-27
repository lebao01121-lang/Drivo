import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'drivo_app_localizations_en.dart';
import 'drivo_app_localizations_vi.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of DrivoAppLocalizations
/// returned by `DrivoAppLocalizations.of(context)`.
///
/// Applications need to include `DrivoAppLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'generated/drivo_app_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: DrivoAppLocalizations.localizationsDelegates,
///   supportedLocales: DrivoAppLocalizations.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the DrivoAppLocalizations.supportedLocales
/// property.
abstract class DrivoAppLocalizations {
  DrivoAppLocalizations(String locale)
    : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static DrivoAppLocalizations of(BuildContext context) {
    return Localizations.of<DrivoAppLocalizations>(
      context,
      DrivoAppLocalizations,
    )!;
  }

  static const LocalizationsDelegate<DrivoAppLocalizations> delegate =
      _DrivoAppLocalizationsDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegate, GlobalCupertinoLocalizations.delegate,
  /// and GlobalWidgetsLocalizations.delegate.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
        delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
      ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[
    Locale('en'),
    Locale('vi'),
  ];

  /// Tên ứng dụng Drivo
  ///
  /// In vi, this message translates to:
  /// **'Drivo'**
  String get appTitle;

  /// No description provided for @renterMode.
  ///
  /// In vi, this message translates to:
  /// **'Khách thuê'**
  String get renterMode;

  /// No description provided for @ownerMode.
  ///
  /// In vi, this message translates to:
  /// **'Chủ xe'**
  String get ownerMode;

  /// No description provided for @transparentPricingNote.
  ///
  /// In vi, this message translates to:
  /// **'Giá hiển thị đã gồm phí sàn & bảo hiểm cơ bản — phụ phí phát sinh (nếu có) được công bố minh bạch trước khi đặt.'**
  String get transparentPricingNote;

  /// No description provided for @switchToOwner.
  ///
  /// In vi, this message translates to:
  /// **'Chuyển sang Chủ xe'**
  String get switchToOwner;

  /// No description provided for @switchToRenter.
  ///
  /// In vi, this message translates to:
  /// **'Chuyển sang Khách thuê'**
  String get switchToRenter;

  /// No description provided for @languageToggleLabel.
  ///
  /// In vi, this message translates to:
  /// **'Ngôn ngữ'**
  String get languageToggleLabel;

  /// No description provided for @languageVietnamese.
  ///
  /// In vi, this message translates to:
  /// **'Tiếng Việt (VI)'**
  String get languageVietnamese;

  /// No description provided for @languageEnglish.
  ///
  /// In vi, this message translates to:
  /// **'English (EN)'**
  String get languageEnglish;

  /// No description provided for @navExplore.
  ///
  /// In vi, this message translates to:
  /// **'Khám phá'**
  String get navExplore;

  /// No description provided for @navTrips.
  ///
  /// In vi, this message translates to:
  /// **'Chuyến đi'**
  String get navTrips;

  /// No description provided for @navInbox.
  ///
  /// In vi, this message translates to:
  /// **'Tin nhắn'**
  String get navInbox;

  /// No description provided for @navAccount.
  ///
  /// In vi, this message translates to:
  /// **'Tài khoản'**
  String get navAccount;

  /// No description provided for @navOverview.
  ///
  /// In vi, this message translates to:
  /// **'Tổng quan'**
  String get navOverview;

  /// No description provided for @navCalendar.
  ///
  /// In vi, this message translates to:
  /// **'Lịch xe'**
  String get navCalendar;

  /// No description provided for @navRequests.
  ///
  /// In vi, this message translates to:
  /// **'Yêu cầu'**
  String get navRequests;

  /// No description provided for @navFleet.
  ///
  /// In vi, this message translates to:
  /// **'Đội xe'**
  String get navFleet;

  /// No description provided for @navEarnings.
  ///
  /// In vi, this message translates to:
  /// **'Thu nhập'**
  String get navEarnings;

  /// No description provided for @loginTitle.
  ///
  /// In vi, this message translates to:
  /// **'Đăng nhập Drivo'**
  String get loginTitle;

  /// No description provided for @otpLoginSubtitle.
  ///
  /// In vi, this message translates to:
  /// **'Thuê xe tự lái theo ngày minh bạch giá, thanh toán an toàn qua TGTT.'**
  String get otpLoginSubtitle;

  /// No description provided for @sendOtpSms.
  ///
  /// In vi, this message translates to:
  /// **'Nhận mã OTP SMS'**
  String get sendOtpSms;

  /// No description provided for @sendOtpZalo.
  ///
  /// In vi, this message translates to:
  /// **'Nhận mã OTP Zalo'**
  String get sendOtpZalo;

  /// No description provided for @signInWithApple.
  ///
  /// In vi, this message translates to:
  /// **'Tiếp tục với Apple'**
  String get signInWithApple;

  /// No description provided for @signInWithGoogle.
  ///
  /// In vi, this message translates to:
  /// **'Tiếp tục với Google'**
  String get signInWithGoogle;

  /// No description provided for @consentTitle.
  ///
  /// In vi, this message translates to:
  /// **'Đồng ý xử lý dữ liệu cá nhân (Luật 91/2025)'**
  String get consentTitle;

  /// No description provided for @consentBasicTitle.
  ///
  /// In vi, this message translates to:
  /// **'1. Dữ liệu cơ bản phục vụ hợp đồng thuê xe (Bắt buộc)'**
  String get consentBasicTitle;

  /// No description provided for @consentBiometricTitle.
  ///
  /// In vi, this message translates to:
  /// **'2. Dữ liệu định danh & sinh trắc học — CCCD NFC, Hộ chiếu NFC, Liveness, GPLX, VNeID (Bắt buộc khi thuê/cho thuê)'**
  String get consentBiometricTitle;

  /// No description provided for @consentTelematicsTitle.
  ///
  /// In vi, this message translates to:
  /// **'3. Thông báo & đồng ý về dữ liệu định vị/an ninh từ thiết bị trên xe (Tách riêng)'**
  String get consentTelematicsTitle;

  /// No description provided for @consentMarketingTitle.
  ///
  /// In vi, this message translates to:
  /// **'4. Nhận ưu đãi & thông tin tiếp thị (Tùy chọn — mặc định TẮT)'**
  String get consentMarketingTitle;

  /// No description provided for @allInDailySuffix.
  ///
  /// In vi, this message translates to:
  /// **'/ngày'**
  String get allInDailySuffix;

  /// No description provided for @allInWaterfallTitle.
  ///
  /// In vi, this message translates to:
  /// **'Chi tiết giá All-in 2 lớp'**
  String get allInWaterfallTitle;

  /// No description provided for @rentalBaseLabel.
  ///
  /// In vi, this message translates to:
  /// **'Tiền thuê xe (R)'**
  String get rentalBaseLabel;

  /// No description provided for @serviceFeeLabel.
  ///
  /// In vi, this message translates to:
  /// **'Phí dịch vụ sàn (c_r)'**
  String get serviceFeeLabel;

  /// No description provided for @insuranceFeeLabel.
  ///
  /// In vi, this message translates to:
  /// **'Bảo hiểm vật chất chuyến (I)'**
  String get insuranceFeeLabel;

  /// No description provided for @deliveryFeeLabel.
  ///
  /// In vi, this message translates to:
  /// **'Phí giao nhận xe (D)'**
  String get deliveryFeeLabel;

  /// No description provided for @totalTripLabel.
  ///
  /// In vi, this message translates to:
  /// **'Tổng chuyến tiêu chuẩn'**
  String get totalTripLabel;

  /// No description provided for @securityDepositLabel.
  ///
  /// In vi, this message translates to:
  /// **'Cọc bảo đảm chuyến (giữ tại đối tác TGTT)'**
  String get securityDepositLabel;

  /// No description provided for @fineHoldNote.
  ///
  /// In vi, this message translates to:
  /// **'Một phần nhỏ tiền cọc có thể được giữ lại tại TGTT tối đa 30 ngày để đối soát phạt nguội.'**
  String get fineHoldNote;

  /// No description provided for @insuranceDeductibleNotice.
  ///
  /// In vi, this message translates to:
  /// **'Tối đa 2.000.000đ/vụ với sự kiện được DNBH chấp nhận bồi thường; trường hợp loại trừ, khách bồi thường theo hợp đồng.'**
  String get insuranceDeductibleNotice;

  /// No description provided for @surchargeCapsTitle.
  ///
  /// In vi, this message translates to:
  /// **'Bảng phụ phí phát sinh có trần (BR-03)'**
  String get surchargeCapsTitle;

  /// No description provided for @pendingEarningsTitle.
  ///
  /// In vi, this message translates to:
  /// **'Thu nhập chờ thanh toán (Số dư đối soát)'**
  String get pendingEarningsTitle;

  /// No description provided for @tgttPayoutNotice.
  ///
  /// In vi, this message translates to:
  /// **'Tiền được giữ tại đối tác TGTT được NHNN cấp phép. Chi trả T+1 sau cửa sổ khiếu nại 24h về tài khoản ngân hàng chính chủ.'**
  String get tgttPayoutNotice;

  /// No description provided for @handoverReportTitle.
  ///
  /// In vi, this message translates to:
  /// **'Biên bản bàn giao số hóa 16+ điểm'**
  String get handoverReportTitle;

  /// No description provided for @handoverCameraOnlyBadge.
  ///
  /// In vi, this message translates to:
  /// **'Chỉ chụp trực tiếp · Chặn thư viện · WORM SHA-256'**
  String get handoverCameraOnlyBadge;

  /// No description provided for @gpsVerifiedLabel.
  ///
  /// In vi, this message translates to:
  /// **'GPS hợp lệ'**
  String get gpsVerifiedLabel;

  /// No description provided for @gpsMockWarningLabel.
  ///
  /// In vi, this message translates to:
  /// **'Cảnh báo MOCK GPS'**
  String get gpsMockWarningLabel;

  /// No description provided for @deleteAccountTitle.
  ///
  /// In vi, this message translates to:
  /// **'Xóa tài khoản trong ứng dụng'**
  String get deleteAccountTitle;

  /// No description provided for @deleteAccountStatutoryNote.
  ///
  /// In vi, this message translates to:
  /// **'Hệ thống chặn xóa khi còn chuyến đang chạy, tranh chấp mở hoặc số dư đối soát âm. Hồ sơ thuế/hợp đồng bắt buộc lưu trữ theo quy định pháp luật.'**
  String get deleteAccountStatutoryNote;

  /// No description provided for @guaranteeTitle.
  ///
  /// In vi, this message translates to:
  /// **'Bảo đảm chuyến & Phong tỏa thẻ'**
  String get guaranteeTitle;

  /// No description provided for @guaranteePreauthHoldLimitNote.
  ///
  /// In vi, this message translates to:
  /// **'Phong tỏa thẻ (Pre-auth) chỉ áp dụng tối đa 7 ngày qua cổng Hosted 3DS2 (PCI SAQ-A) và không dùng để giữ cọc phạt nguội 30 ngày.'**
  String get guaranteePreauthHoldLimitNote;

  /// No description provided for @trustProfileTitle.
  ///
  /// In vi, this message translates to:
  /// **'Hồ sơ Tín nhiệm Drivo'**
  String get trustProfileTitle;

  /// No description provided for @promoVaultTitle.
  ///
  /// In vi, this message translates to:
  /// **'Kho ưu đãi / Mã giảm giá'**
  String get promoVaultTitle;

  /// No description provided for @referralTitle.
  ///
  /// In vi, this message translates to:
  /// **'Giới thiệu bạn bè 2 chiều'**
  String get referralTitle;

  /// No description provided for @smartKeyboxTitle.
  ///
  /// In vi, this message translates to:
  /// **'Hộp khóa thông minh (Mã PIN)'**
  String get smartKeyboxTitle;

  /// No description provided for @ownerPnlTitle.
  ///
  /// In vi, this message translates to:
  /// **'Báo cáo Lãi/Lỗ (P&L) theo xe'**
  String get ownerPnlTitle;

  /// No description provided for @ownerTrackingTitle.
  ///
  /// In vi, this message translates to:
  /// **'Giám sát GPS An ninh xe'**
  String get ownerTrackingTitle;

  /// No description provided for @noRemoteEngineCutoffNotice.
  ///
  /// In vi, this message translates to:
  /// **'Chính sách an toàn: Nghiêm cấm tính năng ngắt máy xe từ xa.'**
  String get noRemoteEngineCutoffNotice;

  /// No description provided for @citySgnName.
  ///
  /// In vi, this message translates to:
  /// **'TP. Hồ Chí Minh'**
  String get citySgnName;

  /// No description provided for @cityHanName.
  ///
  /// In vi, this message translates to:
  /// **'Hà Nội'**
  String get cityHanName;

  /// No description provided for @cityDadName.
  ///
  /// In vi, this message translates to:
  /// **'Đà Nẵng'**
  String get cityDadName;

  /// No description provided for @cityCxrName.
  ///
  /// In vi, this message translates to:
  /// **'Nha Trang (Khánh Hòa)'**
  String get cityCxrName;

  /// No description provided for @cityPqcName.
  ///
  /// In vi, this message translates to:
  /// **'Phú Quốc (Kiên Giang)'**
  String get cityPqcName;

  /// No description provided for @exploreSelfDriveHeading.
  ///
  /// In vi, this message translates to:
  /// **'Thuê ô tô tự lái toàn quốc · 5 thành phố'**
  String get exploreSelfDriveHeading;

  /// No description provided for @exploreHourlyBookingTitle.
  ///
  /// In vi, this message translates to:
  /// **'Thuê tự lái theo giờ (4h / 6h / 8h)'**
  String get exploreHourlyBookingTitle;

  /// No description provided for @exploreHourlyRequiresKeyless.
  ///
  /// In vi, this message translates to:
  /// **'Chỉ mở cho xe lắp IoT Tier-2 ổn định và có biên CM1 dương.'**
  String get exploreHourlyRequiresKeyless;

  /// No description provided for @hourlyPackage4h.
  ///
  /// In vi, this message translates to:
  /// **'Gói 4 giờ (IoT Tier-2 · CM1 > 0)'**
  String get hourlyPackage4h;

  /// No description provided for @hourlyPackage6h.
  ///
  /// In vi, this message translates to:
  /// **'Gói 6 giờ (IoT Tier-2 · CM1 > 0)'**
  String get hourlyPackage6h;

  /// No description provided for @hourlyPackage8h.
  ///
  /// In vi, this message translates to:
  /// **'Gói 8 giờ (IoT Tier-2 · CM1 > 0)'**
  String get hourlyPackage8h;

  /// No description provided for @digitalKeyTitle.
  ///
  /// In vi, this message translates to:
  /// **'Chìa khóa số Tier-2'**
  String get digitalKeyTitle;

  /// No description provided for @digitalKeySubtitle.
  ///
  /// In vi, this message translates to:
  /// **'Mở khóa xe bằng Bluetooth BLE Challenge-Response không cần mạng dưới tầng hầm.'**
  String get digitalKeySubtitle;

  /// No description provided for @digitalKeyBluetoothRationaleTitle.
  ///
  /// In vi, this message translates to:
  /// **'Tại sao Drivo cần quyền Bluetooth?'**
  String get digitalKeyBluetoothRationaleTitle;

  /// No description provided for @digitalKeyBluetoothRationaleBody.
  ///
  /// In vi, this message translates to:
  /// **'Drivo chỉ dùng Bluetooth ở chế độ mở ứng dụng (foreground) để kết nối trực tiếp với hộp khóa IoT trên xe (flag neverForLocation — KHÔNG thu thập vị trí nền).'**
  String get digitalKeyBluetoothRationaleBody;

  /// No description provided for @digitalKeyBiometricPrompt.
  ///
  /// In vi, this message translates to:
  /// **'Xác thực sinh trắc học để kích hoạt Chìa khóa số'**
  String get digitalKeyBiometricPrompt;

  /// No description provided for @digitalKeyUnlockAction.
  ///
  /// In vi, this message translates to:
  /// **'Mở khóa xe (BLE / 4G)'**
  String get digitalKeyUnlockAction;

  /// No description provided for @digitalKeyLockAction.
  ///
  /// In vi, this message translates to:
  /// **'Khóa xe (BLE / 4G)'**
  String get digitalKeyLockAction;

  /// No description provided for @digitalKeyRefreshTokenAction.
  ///
  /// In vi, this message translates to:
  /// **'Làm mới Offline Token (Ed25519)'**
  String get digitalKeyRefreshTokenAction;

  /// No description provided for @digitalKeyTokenCachedBadge.
  ///
  /// In vi, this message translates to:
  /// **'Offline Access Token Ed25519 đã lưu an toàn'**
  String get digitalKeyTokenCachedBadge;

  /// No description provided for @digitalKeyGeofenceReadyBadge.
  ///
  /// In vi, this message translates to:
  /// **'Trong bán kính 500m · Sẵn sàng kết nối BLE'**
  String get digitalKeyGeofenceReadyBadge;

  /// No description provided for @digitalKeyFallbackTitle.
  ///
  /// In vi, this message translates to:
  /// **'Dự phòng mở khóa 3 tầng (SLA ổn định)'**
  String get digitalKeyFallbackTitle;

  /// No description provided for @digitalKeyFallbackL1.
  ///
  /// In vi, this message translates to:
  /// **'Tầng 1: BLE Challenge-Response cục bộ / lệnh 4G từ xa'**
  String get digitalKeyFallbackL1;

  /// No description provided for @digitalKeyFallbackL2.
  ///
  /// In vi, this message translates to:
  /// **'Tầng 2: Mã PIN OTP bàn phím hộp khóa'**
  String get digitalKeyFallbackL2;

  /// No description provided for @digitalKeyFallbackL3.
  ///
  /// In vi, this message translates to:
  /// **'Tầng 3: Hộp khóa vật lý khẩn cấp + Kỹ thuật hỗ trợ từ xa (SLA <= 5 phút)'**
  String get digitalKeyFallbackL3;

  /// No description provided for @digitalKeyEmergencyTechCta.
  ///
  /// In vi, this message translates to:
  /// **'Gọi kỹ thuật hỗ trợ từ xa (<= 5 phút)'**
  String get digitalKeyEmergencyTechCta;

  /// No description provided for @digitalKeyBatteryVoltageLabel.
  ///
  /// In vi, this message translates to:
  /// **'Điện áp ắc quy xe'**
  String get digitalKeyBatteryVoltageLabel;

  /// No description provided for @digitalKeyOfflineReturnTitle.
  ///
  /// In vi, this message translates to:
  /// **'Trả xe Offline dưới tầng hầm'**
  String get digitalKeyOfflineReturnTitle;

  /// No description provided for @digitalKeyOfflineReturnSubtitle.
  ///
  /// In vi, this message translates to:
  /// **'Hoàn tất Check-out 16+ điểm, ký phần cứng Keystore/Secure Enclave với dấu thời gian đơn điệu, khóa xe BLE và đồng bộ WORM khi có mạng.'**
  String get digitalKeyOfflineReturnSubtitle;

  /// No description provided for @digitalKeyOfflineReturnCta.
  ///
  /// In vi, this message translates to:
  /// **'Ký biên bản & Khóa trả xe tầng hầm'**
  String get digitalKeyOfflineReturnCta;

  /// No description provided for @digitalKeyOfflineReturnSyncCta.
  ///
  /// In vi, this message translates to:
  /// **'Đồng bộ gói trả xe lên WORM'**
  String get digitalKeyOfflineReturnSyncCta;

  /// No description provided for @digitalKeyOfflineReturnQueuedBadge.
  ///
  /// In vi, this message translates to:
  /// **'Đã ký phần cứng & lưu SQLite (chờ sóng đồng bộ WORM)'**
  String get digitalKeyOfflineReturnQueuedBadge;

  /// No description provided for @digitalKeyOfflineReturnSyncedBadge.
  ///
  /// In vi, this message translates to:
  /// **'Đã xác minh chữ ký phần cứng & đồng bộ WORM'**
  String get digitalKeyOfflineReturnSyncedBadge;

  /// No description provided for @passportKycTitle.
  ///
  /// In vi, this message translates to:
  /// **'Định danh Hộ chiếu Quốc tế (ICAO 9303 NFC)'**
  String get passportKycTitle;

  /// No description provided for @passportKycSubtitle.
  ///
  /// In vi, this message translates to:
  /// **'Quét MRZ, đọc chip NFC Hộ chiếu BAC/PACE và kiểm tra bằng lái quốc tế (BR-01).'**
  String get passportKycSubtitle;

  /// No description provided for @passportMrzDocumentLabel.
  ///
  /// In vi, this message translates to:
  /// **'Số hộ chiếu (MRZ)'**
  String get passportMrzDocumentLabel;

  /// No description provided for @passportDobLabel.
  ///
  /// In vi, this message translates to:
  /// **'Ngày sinh (YYMMDD)'**
  String get passportDobLabel;

  /// No description provided for @passportExpiryLabel.
  ///
  /// In vi, this message translates to:
  /// **'Ngày hết hạn (YYMMDD)'**
  String get passportExpiryLabel;

  /// No description provided for @passportStartNfcCta.
  ///
  /// In vi, this message translates to:
  /// **'Đọc chip NFC Hộ chiếu & Liveness'**
  String get passportStartNfcCta;

  /// No description provided for @passportLicenseTypeLabel.
  ///
  /// In vi, this message translates to:
  /// **'Loại bằng lái quốc tế'**
  String get passportLicenseTypeLabel;

  /// No description provided for @passportLicenseVnConverted.
  ///
  /// In vi, this message translates to:
  /// **'GPLX Việt Nam đã chuyển đổi hợp lệ'**
  String get passportLicenseVnConverted;

  /// No description provided for @passportLicenseVienna1968.
  ///
  /// In vi, this message translates to:
  /// **'IDP Công ước Vienna 1968 + Bằng lái gốc hợp lệ'**
  String get passportLicenseVienna1968;

  /// No description provided for @passportLicenseGeneva1949.
  ///
  /// In vi, this message translates to:
  /// **'IDP Công ước Geneva 1949 (Không hợp lệ tự lái tại VN)'**
  String get passportLicenseGeneva1949;

  /// No description provided for @passportLicenseForeignRaw.
  ///
  /// In vi, this message translates to:
  /// **'Bằng lái nước ngoài chưa chuyển đổi / không kèm IDP 1968'**
  String get passportLicenseForeignRaw;

  /// No description provided for @passportSelfDriveApprovedBadge.
  ///
  /// In vi, this message translates to:
  /// **'Đủ điều kiện pháp lý thuê xe tự lái tại Việt Nam'**
  String get passportSelfDriveApprovedBadge;

  /// No description provided for @passportSelfDriveBlockedTitle.
  ///
  /// In vi, this message translates to:
  /// **'Khóa đặt xe tự lái theo Luật Giao thông đường bộ Việt Nam'**
  String get passportSelfDriveBlockedTitle;

  /// No description provided for @passportSelfDriveBlockedBody.
  ///
  /// In vi, this message translates to:
  /// **'Pháp luật Việt Nam chỉ công nhận GPLX Việt Nam hoặc Giấy phép lái xe quốc tế theo Công ước Vienna 1968 (kèm bằng gốc). IDP Geneva 1949 hoặc bằng nước ngoài chưa chuyển đổi không được phép lái xe tự lái.'**
  String get passportSelfDriveBlockedBody;

  /// No description provided for @passportBookChauffeurCta.
  ///
  /// In vi, this message translates to:
  /// **'Đặt dịch vụ Xe có tài xế (Biển vàng)'**
  String get passportBookChauffeurCta;

  /// No description provided for @chauffeurServiceTitle.
  ///
  /// In vi, this message translates to:
  /// **'Xe có tài xế (Biển vàng NĐ 158)'**
  String get chauffeurServiceTitle;

  /// No description provided for @emptyLegServiceTitle.
  ///
  /// In vi, this message translates to:
  /// **'Xe tiện chuyến (Bao trọn xe)'**
  String get emptyLegServiceTitle;

  /// No description provided for @rfqEventsServiceTitle.
  ///
  /// In vi, this message translates to:
  /// **'Báo giá sự kiện & Đa chặng (RFQ)'**
  String get rfqEventsServiceTitle;

  /// No description provided for @b2bDriverPortalTitle.
  ///
  /// In vi, this message translates to:
  /// **'Tài xế Doanh nghiệp (B2B)'**
  String get b2bDriverPortalTitle;

  /// No description provided for @chauffeurWholeVehicleOnlyNotice.
  ///
  /// In vi, this message translates to:
  /// **'Chính sách pháp lý: Chỉ bao trọn xe theo hợp đồng vận tải, nghiêm cấm bán vé lẻ hay ghép khách.'**
  String get chauffeurWholeVehicleOnlyNotice;

  /// No description provided for @chauffeurDrivingHoursLimitNotice.
  ///
  /// In vi, this message translates to:
  /// **'Giới hạn an toàn Luật TTATGTĐB 2024: Lái liên tục tối đa 4 giờ, tổng tối đa 10 giờ/ngày.'**
  String get chauffeurDrivingHoursLimitNotice;

  /// No description provided for @dualGpsTitle.
  ///
  /// In vi, this message translates to:
  /// **'Giám sát Dual-GPS & Trung tâm SOC 24/7'**
  String get dualGpsTitle;

  /// No description provided for @dualGpsPrimaryWiredLabel.
  ///
  /// In vi, this message translates to:
  /// **'Thiết bị chính (Đấu nguồn ACC)'**
  String get dualGpsPrimaryWiredLabel;

  /// No description provided for @dualGpsSecondaryHiddenLabel.
  ///
  /// In vi, this message translates to:
  /// **'Thiết bị phụ (Pin ẩn độc lập)'**
  String get dualGpsSecondaryHiddenLabel;

  /// No description provided for @dualGpsSocSlaNotice.
  ///
  /// In vi, this message translates to:
  /// **'Cảnh báo L4 tự động đánh thức SOC 24/7 với SLA xử lý dưới 10 phút — nghiêm cấm ngắt máy từ xa.'**
  String get dualGpsSocSlaNotice;

  /// No description provided for @trustMlV2BadgeShadow.
  ///
  /// In vi, this message translates to:
  /// **'ML v2 Champion-Challenger (Shadow)'**
  String get trustMlV2BadgeShadow;

  /// No description provided for @trustMlV2BadgeActive.
  ///
  /// In vi, this message translates to:
  /// **'ML v2 Active Decision'**
  String get trustMlV2BadgeActive;

  /// No description provided for @trustMlV2TripsGateLabel.
  ///
  /// In vi, this message translates to:
  /// **'Tiến độ cổng dữ liệu ML (>= 10.000 chuyến có nhãn)'**
  String get trustMlV2TripsGateLabel;

  /// No description provided for @trustMlV2TopReasonsTitle.
  ///
  /// In vi, this message translates to:
  /// **'3 yếu tố chính ảnh hưởng điểm tín nhiệm (Giải thích minh bạch)'**
  String get trustMlV2TopReasonsTitle;

  /// No description provided for @trustMlV2AppealCta.
  ///
  /// In vi, this message translates to:
  /// **'Yêu cầu nhân sự soát xét thủ công (Luật 91/2025)'**
  String get trustMlV2AppealCta;

  /// No description provided for @dynamicPricingTitle.
  ///
  /// In vi, this message translates to:
  /// **'Giá gợi ý tối ưu doanh thu'**
  String get dynamicPricingTitle;

  /// No description provided for @dynamicPricingFreezeNotice.
  ///
  /// In vi, this message translates to:
  /// **'Giá luôn nằm trong trần/sàn chủ xe đã khóa và cố định ngay khi đơn được đặt.'**
  String get dynamicPricingFreezeNotice;

  /// No description provided for @evOemConsentTitle.
  ///
  /// In vi, this message translates to:
  /// **'Kết nối Telemetry OEM xe điện (OAuth2)'**
  String get evOemConsentTitle;

  /// No description provided for @evOemConsentSubtitle.
  ///
  /// In vi, this message translates to:
  /// **'Chủ xe cấp quyền đọc trực tiếp %SoC, quãng đường dự kiến, trạng thái sạc và hóa đơn sạc đối tác.'**
  String get evOemConsentSubtitle;

  /// No description provided for @evOemConnectCta.
  ///
  /// In vi, this message translates to:
  /// **'Cấp quyền OAuth2 OEM'**
  String get evOemConnectCta;

  /// No description provided for @evOemFallbackOcrNotice.
  ///
  /// In vi, this message translates to:
  /// **'Tự động chuyển sang nhận diện OCR đồng hồ + công thức ΔSoC khi OEM không khả dụng.'**
  String get evOemFallbackOcrNotice;

  /// No description provided for @evOemLiveSocLabel.
  ///
  /// In vi, this message translates to:
  /// **'Mức pin trực tiếp (%SoC)'**
  String get evOemLiveSocLabel;

  /// No description provided for @evOemEstimatedRangeLabel.
  ///
  /// In vi, this message translates to:
  /// **'Quãng đường dự kiến'**
  String get evOemEstimatedRangeLabel;

  /// No description provided for @evOemChargingStatusLabel.
  ///
  /// In vi, this message translates to:
  /// **'Trạng thái sạc'**
  String get evOemChargingStatusLabel;

  /// No description provided for @evOemPartnerInvoiceSyncLabel.
  ///
  /// In vi, this message translates to:
  /// **'Đồng bộ hóa đơn sạc đối tác'**
  String get evOemPartnerInvoiceSyncLabel;

  /// No description provided for @contractTemplateTitle.
  ///
  /// In vi, this message translates to:
  /// **'Hợp đồng thuê xe điện tử song ngữ (Luật GDĐT 2023)'**
  String get contractTemplateTitle;

  /// No description provided for @contractTemplateHeader.
  ///
  /// In vi, this message translates to:
  /// **'Hợp đồng xác lập giữa Chủ xe đã xác thực VNeID và Khách thuê đã xác thực eKYC NFC/Hộ chiếu ICAO 9303 trên nền tảng Drivo.'**
  String get contractTemplateHeader;

  /// No description provided for @contractTemplateDepositClause.
  ///
  /// In vi, this message translates to:
  /// **'Tiền cọc đặt chỗ và cọc bảo đảm chuyến (BLDS Điều 328) được giữ tại đối tác TGTT/Ngân hàng được NHNN cấp phép.'**
  String get contractTemplateDepositClause;

  /// No description provided for @contractTemplateLiabilityClause.
  ///
  /// In vi, this message translates to:
  /// **'Hai bên đối chiếu tình trạng xe theo Biên bản bàn giao số hóa 16+ điểm lưu trữ WORM SHA-256 trước và sau chuyến.'**
  String get contractTemplateLiabilityClause;

  /// No description provided for @contractTemplateElectronicSignClause.
  ///
  /// In vi, this message translates to:
  /// **'Chữ ký điện tử OTP CA kèm dấu thời gian máy chủ UTC có giá trị pháp lý tương đương hợp đồng giấy.'**
  String get contractTemplateElectronicSignClause;

  /// No description provided for @handoverTemplateTitle.
  ///
  /// In vi, this message translates to:
  /// **'Mẫu Biên bản bàn giao số hóa 16+ điểm (WORM)'**
  String get handoverTemplateTitle;

  /// No description provided for @handoverTemplateChecklistClause.
  ///
  /// In vi, this message translates to:
  /// **'Bắt buộc chụp trực tiếp bằng camera tối thiểu 16 góc ngoại thất, nội thất, ODO và nhiên liệu/%SoC — chặn ảnh thư viện.'**
  String get handoverTemplateChecklistClause;

  /// No description provided for @handoverTemplateOfflineBasementClause.
  ///
  /// In vi, this message translates to:
  /// **'Khi trả xe dưới tầng hầm mất sóng, gói biên bản được ký khóa phần cứng Keystore/Secure Enclave kèm dấu thời gian đơn điệu và đồng bộ ngay khi có mạng.'**
  String get handoverTemplateOfflineBasementClause;

  /// No description provided for @handoverTemplateWormIntegrityClause.
  ///
  /// In vi, this message translates to:
  /// **'Mỗi tệp bằng chứng được gắn watermark thời gian/tọa độ và băm SHA-256 bất biến trên bộ nhớ WORM.'**
  String get handoverTemplateWormIntegrityClause;

  /// No description provided for @insuranceExclusionsTemplateTitle.
  ///
  /// In vi, this message translates to:
  /// **'Danh mục Loại trừ Bảo hiểm vật chất theo chuyến'**
  String get insuranceExclusionsTemplateTitle;

  /// No description provided for @insuranceExclusionsDeductibleClause.
  ///
  /// In vi, this message translates to:
  /// **'Mức khấu trừ tiêu chuẩn áp dụng theo đơn bảo hiểm chuyến cho các sự kiện được doanh nghiệp bảo hiểm chấp nhận bồi thường.'**
  String get insuranceExclusionsDeductibleClause;

  /// No description provided for @insuranceExclusionsAlcoholDrugClause.
  ///
  /// In vi, this message translates to:
  /// **'Loại trừ bồi thường khi người điều khiển có nồng độ cồn hoặc sử dụng chất cấm theo quy định pháp luật.'**
  String get insuranceExclusionsAlcoholDrugClause;

  /// No description provided for @insuranceExclusionsUnauthorizedDriverClause.
  ///
  /// In vi, this message translates to:
  /// **'Loại trừ bồi thường khi giao xe cho người không có tên trong danh sách người lái hợp lệ hoặc không đủ hạng GPLX (BR-01).'**
  String get insuranceExclusionsUnauthorizedDriverClause;

  /// No description provided for @insuranceExclusionsOffroadWaterClause.
  ///
  /// In vi, this message translates to:
  /// **'Loại trừ thiệt hại thủy kích do cố tình đi vào vùng ngập nước sâu hoặc vận hành ngoài đường giao thông công cộng.'**
  String get insuranceExclusionsOffroadWaterClause;

  /// No description provided for @insuranceExclusionsAdasSensorClause.
  ///
  /// In vi, this message translates to:
  /// **'Thiệt hại tác động vào vùng cảm biến ADAS/Radar/Camera hoặc kết cấu khung gầm được chuyển thẳng quy trình giám định bảo hiểm.'**
  String get insuranceExclusionsAdasSensorClause;
}

class _DrivoAppLocalizationsDelegate
    extends LocalizationsDelegate<DrivoAppLocalizations> {
  const _DrivoAppLocalizationsDelegate();

  @override
  Future<DrivoAppLocalizations> load(Locale locale) {
    return SynchronousFuture<DrivoAppLocalizations>(
      lookupDrivoAppLocalizations(locale),
    );
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['en', 'vi'].contains(locale.languageCode);

  @override
  bool shouldReload(_DrivoAppLocalizationsDelegate old) => false;
}

DrivoAppLocalizations lookupDrivoAppLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'en':
      return DrivoAppLocalizationsEn();
    case 'vi':
      return DrivoAppLocalizationsVi();
  }

  throw FlutterError(
    'DrivoAppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
