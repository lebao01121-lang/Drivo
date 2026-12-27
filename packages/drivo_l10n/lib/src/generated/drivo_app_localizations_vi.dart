// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'drivo_app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Vietnamese (`vi`).
class DrivoAppLocalizationsVi extends DrivoAppLocalizations {
  DrivoAppLocalizationsVi([String locale = 'vi']) : super(locale);

  @override
  String get appTitle => 'Drivo';

  @override
  String get renterMode => 'Khách thuê';

  @override
  String get ownerMode => 'Chủ xe';

  @override
  String get transparentPricingNote =>
      'Giá hiển thị đã gồm phí sàn & bảo hiểm cơ bản — phụ phí phát sinh (nếu có) được công bố minh bạch trước khi đặt.';

  @override
  String get switchToOwner => 'Chuyển sang Chủ xe';

  @override
  String get switchToRenter => 'Chuyển sang Khách thuê';

  @override
  String get languageToggleLabel => 'Ngôn ngữ';

  @override
  String get languageVietnamese => 'Tiếng Việt (VI)';

  @override
  String get languageEnglish => 'English (EN)';

  @override
  String get navExplore => 'Khám phá';

  @override
  String get navTrips => 'Chuyến đi';

  @override
  String get navInbox => 'Tin nhắn';

  @override
  String get navAccount => 'Tài khoản';

  @override
  String get navOverview => 'Tổng quan';

  @override
  String get navCalendar => 'Lịch xe';

  @override
  String get navRequests => 'Yêu cầu';

  @override
  String get navFleet => 'Đội xe';

  @override
  String get navEarnings => 'Thu nhập';

  @override
  String get loginTitle => 'Đăng nhập Drivo';

  @override
  String get otpLoginSubtitle =>
      'Thuê xe tự lái theo ngày minh bạch giá, thanh toán an toàn qua TGTT.';

  @override
  String get sendOtpSms => 'Nhận mã OTP SMS';

  @override
  String get sendOtpZalo => 'Nhận mã OTP Zalo';

  @override
  String get signInWithApple => 'Tiếp tục với Apple';

  @override
  String get signInWithGoogle => 'Tiếp tục với Google';

  @override
  String get consentTitle => 'Đồng ý xử lý dữ liệu cá nhân (Luật 91/2025)';

  @override
  String get consentBasicTitle =>
      '1. Dữ liệu cơ bản phục vụ hợp đồng thuê xe (Bắt buộc)';

  @override
  String get consentBiometricTitle =>
      '2. Dữ liệu định danh & sinh trắc học — CCCD NFC, Hộ chiếu NFC, Liveness, GPLX, VNeID (Bắt buộc khi thuê/cho thuê)';

  @override
  String get consentTelematicsTitle =>
      '3. Thông báo & đồng ý về dữ liệu định vị/an ninh từ thiết bị trên xe (Tách riêng)';

  @override
  String get consentMarketingTitle =>
      '4. Nhận ưu đãi & thông tin tiếp thị (Tùy chọn — mặc định TẮT)';

  @override
  String get allInDailySuffix => '/ngày';

  @override
  String get allInWaterfallTitle => 'Chi tiết giá All-in 2 lớp';

  @override
  String get rentalBaseLabel => 'Tiền thuê xe (R)';

  @override
  String get serviceFeeLabel => 'Phí dịch vụ sàn (c_r)';

  @override
  String get insuranceFeeLabel => 'Bảo hiểm vật chất chuyến (I)';

  @override
  String get deliveryFeeLabel => 'Phí giao nhận xe (D)';

  @override
  String get totalTripLabel => 'Tổng chuyến tiêu chuẩn';

  @override
  String get securityDepositLabel =>
      'Cọc bảo đảm chuyến (giữ tại đối tác TGTT)';

  @override
  String get fineHoldNote =>
      'Một phần nhỏ tiền cọc có thể được giữ lại tại TGTT tối đa 30 ngày để đối soát phạt nguội.';

  @override
  String get insuranceDeductibleNotice =>
      'Tối đa 2.000.000đ/vụ với sự kiện được DNBH chấp nhận bồi thường; trường hợp loại trừ, khách bồi thường theo hợp đồng.';

  @override
  String get surchargeCapsTitle => 'Bảng phụ phí phát sinh có trần (BR-03)';

  @override
  String get pendingEarningsTitle => 'Thu nhập chờ thanh toán (Số dư đối soát)';

  @override
  String get tgttPayoutNotice =>
      'Tiền được giữ tại đối tác TGTT được NHNN cấp phép. Chi trả T+1 sau cửa sổ khiếu nại 24h về tài khoản ngân hàng chính chủ.';

  @override
  String get handoverReportTitle => 'Biên bản bàn giao số hóa 16+ điểm';

  @override
  String get handoverCameraOnlyBadge =>
      'Chỉ chụp trực tiếp · Chặn thư viện · WORM SHA-256';

  @override
  String get gpsVerifiedLabel => 'GPS hợp lệ';

  @override
  String get gpsMockWarningLabel => 'Cảnh báo MOCK GPS';

  @override
  String get deleteAccountTitle => 'Xóa tài khoản trong ứng dụng';

  @override
  String get deleteAccountStatutoryNote =>
      'Hệ thống chặn xóa khi còn chuyến đang chạy, tranh chấp mở hoặc số dư đối soát âm. Hồ sơ thuế/hợp đồng bắt buộc lưu trữ theo quy định pháp luật.';

  @override
  String get guaranteeTitle => 'Bảo đảm chuyến & Phong tỏa thẻ';

  @override
  String get guaranteePreauthHoldLimitNote =>
      'Phong tỏa thẻ (Pre-auth) chỉ áp dụng tối đa 7 ngày qua cổng Hosted 3DS2 (PCI SAQ-A) và không dùng để giữ cọc phạt nguội 30 ngày.';

  @override
  String get trustProfileTitle => 'Hồ sơ Tín nhiệm Drivo';

  @override
  String get promoVaultTitle => 'Kho ưu đãi / Mã giảm giá';

  @override
  String get referralTitle => 'Giới thiệu bạn bè 2 chiều';

  @override
  String get smartKeyboxTitle => 'Hộp khóa thông minh (Mã PIN)';

  @override
  String get ownerPnlTitle => 'Báo cáo Lãi/Lỗ (P&L) theo xe';

  @override
  String get ownerTrackingTitle => 'Giám sát GPS An ninh xe';

  @override
  String get noRemoteEngineCutoffNotice =>
      'Chính sách an toàn: Nghiêm cấm tính năng ngắt máy xe từ xa.';

  @override
  String get citySgnName => 'TP. Hồ Chí Minh';

  @override
  String get cityHanName => 'Hà Nội';

  @override
  String get cityDadName => 'Đà Nẵng';

  @override
  String get cityCxrName => 'Nha Trang (Khánh Hòa)';

  @override
  String get cityPqcName => 'Phú Quốc (Kiên Giang)';

  @override
  String get exploreSelfDriveHeading =>
      'Thuê ô tô tự lái toàn quốc · 5 thành phố';

  @override
  String get exploreHourlyBookingTitle => 'Thuê tự lái theo giờ (4h / 6h / 8h)';

  @override
  String get exploreHourlyRequiresKeyless =>
      'Chỉ mở cho xe lắp IoT Tier-2 ổn định và có biên CM1 dương.';

  @override
  String get hourlyPackage4h => 'Gói 4 giờ (IoT Tier-2 · CM1 > 0)';

  @override
  String get hourlyPackage6h => 'Gói 6 giờ (IoT Tier-2 · CM1 > 0)';

  @override
  String get hourlyPackage8h => 'Gói 8 giờ (IoT Tier-2 · CM1 > 0)';

  @override
  String get digitalKeyTitle => 'Chìa khóa số Tier-2';

  @override
  String get digitalKeySubtitle =>
      'Mở khóa xe bằng Bluetooth BLE Challenge-Response không cần mạng dưới tầng hầm.';

  @override
  String get digitalKeyBluetoothRationaleTitle =>
      'Tại sao Drivo cần quyền Bluetooth?';

  @override
  String get digitalKeyBluetoothRationaleBody =>
      'Drivo chỉ dùng Bluetooth ở chế độ mở ứng dụng (foreground) để kết nối trực tiếp với hộp khóa IoT trên xe (flag neverForLocation — KHÔNG thu thập vị trí nền).';

  @override
  String get digitalKeyBiometricPrompt =>
      'Xác thực sinh trắc học để kích hoạt Chìa khóa số';

  @override
  String get digitalKeyUnlockAction => 'Mở khóa xe (BLE / 4G)';

  @override
  String get digitalKeyLockAction => 'Khóa xe (BLE / 4G)';

  @override
  String get digitalKeyRefreshTokenAction => 'Làm mới Offline Token (Ed25519)';

  @override
  String get digitalKeyTokenCachedBadge =>
      'Offline Access Token Ed25519 đã lưu an toàn';

  @override
  String get digitalKeyGeofenceReadyBadge =>
      'Trong bán kính 500m · Sẵn sàng kết nối BLE';

  @override
  String get digitalKeyFallbackTitle => 'Dự phòng mở khóa 3 tầng (SLA ổn định)';

  @override
  String get digitalKeyFallbackL1 =>
      'Tầng 1: BLE Challenge-Response cục bộ / lệnh 4G từ xa';

  @override
  String get digitalKeyFallbackL2 => 'Tầng 2: Mã PIN OTP bàn phím hộp khóa';

  @override
  String get digitalKeyFallbackL3 =>
      'Tầng 3: Hộp khóa vật lý khẩn cấp + Kỹ thuật hỗ trợ từ xa (SLA <= 5 phút)';

  @override
  String get digitalKeyEmergencyTechCta =>
      'Gọi kỹ thuật hỗ trợ từ xa (<= 5 phút)';

  @override
  String get digitalKeyBatteryVoltageLabel => 'Điện áp ắc quy xe';

  @override
  String get digitalKeyOfflineReturnTitle => 'Trả xe Offline dưới tầng hầm';

  @override
  String get digitalKeyOfflineReturnSubtitle =>
      'Hoàn tất Check-out 16+ điểm, ký phần cứng Keystore/Secure Enclave với dấu thời gian đơn điệu, khóa xe BLE và đồng bộ WORM khi có mạng.';

  @override
  String get digitalKeyOfflineReturnCta => 'Ký biên bản & Khóa trả xe tầng hầm';

  @override
  String get digitalKeyOfflineReturnSyncCta => 'Đồng bộ gói trả xe lên WORM';

  @override
  String get digitalKeyOfflineReturnQueuedBadge =>
      'Đã ký phần cứng & lưu SQLite (chờ sóng đồng bộ WORM)';

  @override
  String get digitalKeyOfflineReturnSyncedBadge =>
      'Đã xác minh chữ ký phần cứng & đồng bộ WORM';

  @override
  String get passportKycTitle => 'Định danh Hộ chiếu Quốc tế (ICAO 9303 NFC)';

  @override
  String get passportKycSubtitle =>
      'Quét MRZ, đọc chip NFC Hộ chiếu BAC/PACE và kiểm tra bằng lái quốc tế (BR-01).';

  @override
  String get passportMrzDocumentLabel => 'Số hộ chiếu (MRZ)';

  @override
  String get passportDobLabel => 'Ngày sinh (YYMMDD)';

  @override
  String get passportExpiryLabel => 'Ngày hết hạn (YYMMDD)';

  @override
  String get passportStartNfcCta => 'Đọc chip NFC Hộ chiếu & Liveness';

  @override
  String get passportLicenseTypeLabel => 'Loại bằng lái quốc tế';

  @override
  String get passportLicenseVnConverted => 'GPLX Việt Nam đã chuyển đổi hợp lệ';

  @override
  String get passportLicenseVienna1968 =>
      'IDP Công ước Vienna 1968 + Bằng lái gốc hợp lệ';

  @override
  String get passportLicenseGeneva1949 =>
      'IDP Công ước Geneva 1949 (Không hợp lệ tự lái tại VN)';

  @override
  String get passportLicenseForeignRaw =>
      'Bằng lái nước ngoài chưa chuyển đổi / không kèm IDP 1968';

  @override
  String get passportSelfDriveApprovedBadge =>
      'Đủ điều kiện pháp lý thuê xe tự lái tại Việt Nam';

  @override
  String get passportSelfDriveBlockedTitle =>
      'Khóa đặt xe tự lái theo Luật Giao thông đường bộ Việt Nam';

  @override
  String get passportSelfDriveBlockedBody =>
      'Pháp luật Việt Nam chỉ công nhận GPLX Việt Nam hoặc Giấy phép lái xe quốc tế theo Công ước Vienna 1968 (kèm bằng gốc). IDP Geneva 1949 hoặc bằng nước ngoài chưa chuyển đổi không được phép lái xe tự lái.';

  @override
  String get passportBookChauffeurCta => 'Đặt dịch vụ Xe có tài xế (Biển vàng)';

  @override
  String get chauffeurServiceTitle => 'Xe có tài xế (Biển vàng NĐ 158)';

  @override
  String get emptyLegServiceTitle => 'Xe tiện chuyến (Bao trọn xe)';

  @override
  String get rfqEventsServiceTitle => 'Báo giá sự kiện & Đa chặng (RFQ)';

  @override
  String get b2bDriverPortalTitle => 'Tài xế Doanh nghiệp (B2B)';

  @override
  String get chauffeurWholeVehicleOnlyNotice =>
      'Chính sách pháp lý: Chỉ bao trọn xe theo hợp đồng vận tải, nghiêm cấm bán vé lẻ hay ghép khách.';

  @override
  String get chauffeurDrivingHoursLimitNotice =>
      'Giới hạn an toàn Luật TTATGTĐB 2024: Lái liên tục tối đa 4 giờ, tổng tối đa 10 giờ/ngày.';

  @override
  String get dualGpsTitle => 'Giám sát Dual-GPS & Trung tâm SOC 24/7';

  @override
  String get dualGpsPrimaryWiredLabel => 'Thiết bị chính (Đấu nguồn ACC)';

  @override
  String get dualGpsSecondaryHiddenLabel => 'Thiết bị phụ (Pin ẩn độc lập)';

  @override
  String get dualGpsSocSlaNotice =>
      'Cảnh báo L4 tự động đánh thức SOC 24/7 với SLA xử lý dưới 10 phút — nghiêm cấm ngắt máy từ xa.';

  @override
  String get trustMlV2BadgeShadow => 'ML v2 Champion-Challenger (Shadow)';

  @override
  String get trustMlV2BadgeActive => 'ML v2 Active Decision';

  @override
  String get trustMlV2TripsGateLabel =>
      'Tiến độ cổng dữ liệu ML (>= 10.000 chuyến có nhãn)';

  @override
  String get trustMlV2TopReasonsTitle =>
      '3 yếu tố chính ảnh hưởng điểm tín nhiệm (Giải thích minh bạch)';

  @override
  String get trustMlV2AppealCta =>
      'Yêu cầu nhân sự soát xét thủ công (Luật 91/2025)';

  @override
  String get dynamicPricingTitle => 'Giá gợi ý tối ưu doanh thu';

  @override
  String get dynamicPricingFreezeNotice =>
      'Giá luôn nằm trong trần/sàn chủ xe đã khóa và cố định ngay khi đơn được đặt.';

  @override
  String get evOemConsentTitle => 'Kết nối Telemetry OEM xe điện (OAuth2)';

  @override
  String get evOemConsentSubtitle =>
      'Chủ xe cấp quyền đọc trực tiếp %SoC, quãng đường dự kiến, trạng thái sạc và hóa đơn sạc đối tác.';

  @override
  String get evOemConnectCta => 'Cấp quyền OAuth2 OEM';

  @override
  String get evOemFallbackOcrNotice =>
      'Tự động chuyển sang nhận diện OCR đồng hồ + công thức ΔSoC khi OEM không khả dụng.';

  @override
  String get evOemLiveSocLabel => 'Mức pin trực tiếp (%SoC)';

  @override
  String get evOemEstimatedRangeLabel => 'Quãng đường dự kiến';

  @override
  String get evOemChargingStatusLabel => 'Trạng thái sạc';

  @override
  String get evOemPartnerInvoiceSyncLabel => 'Đồng bộ hóa đơn sạc đối tác';

  @override
  String get contractTemplateTitle =>
      'Hợp đồng thuê xe điện tử song ngữ (Luật GDĐT 2023)';

  @override
  String get contractTemplateHeader =>
      'Hợp đồng xác lập giữa Chủ xe đã xác thực VNeID và Khách thuê đã xác thực eKYC NFC/Hộ chiếu ICAO 9303 trên nền tảng Drivo.';

  @override
  String get contractTemplateDepositClause =>
      'Tiền cọc đặt chỗ và cọc bảo đảm chuyến (BLDS Điều 328) được giữ tại đối tác TGTT/Ngân hàng được NHNN cấp phép.';

  @override
  String get contractTemplateLiabilityClause =>
      'Hai bên đối chiếu tình trạng xe theo Biên bản bàn giao số hóa 16+ điểm lưu trữ WORM SHA-256 trước và sau chuyến.';

  @override
  String get contractTemplateElectronicSignClause =>
      'Chữ ký điện tử OTP CA kèm dấu thời gian máy chủ UTC có giá trị pháp lý tương đương hợp đồng giấy.';

  @override
  String get handoverTemplateTitle =>
      'Mẫu Biên bản bàn giao số hóa 16+ điểm (WORM)';

  @override
  String get handoverTemplateChecklistClause =>
      'Bắt buộc chụp trực tiếp bằng camera tối thiểu 16 góc ngoại thất, nội thất, ODO và nhiên liệu/%SoC — chặn ảnh thư viện.';

  @override
  String get handoverTemplateOfflineBasementClause =>
      'Khi trả xe dưới tầng hầm mất sóng, gói biên bản được ký khóa phần cứng Keystore/Secure Enclave kèm dấu thời gian đơn điệu và đồng bộ ngay khi có mạng.';

  @override
  String get handoverTemplateWormIntegrityClause =>
      'Mỗi tệp bằng chứng được gắn watermark thời gian/tọa độ và băm SHA-256 bất biến trên bộ nhớ WORM.';

  @override
  String get insuranceExclusionsTemplateTitle =>
      'Danh mục Loại trừ Bảo hiểm vật chất theo chuyến';

  @override
  String get insuranceExclusionsDeductibleClause =>
      'Mức khấu trừ tiêu chuẩn áp dụng theo đơn bảo hiểm chuyến cho các sự kiện được doanh nghiệp bảo hiểm chấp nhận bồi thường.';

  @override
  String get insuranceExclusionsAlcoholDrugClause =>
      'Loại trừ bồi thường khi người điều khiển có nồng độ cồn hoặc sử dụng chất cấm theo quy định pháp luật.';

  @override
  String get insuranceExclusionsUnauthorizedDriverClause =>
      'Loại trừ bồi thường khi giao xe cho người không có tên trong danh sách người lái hợp lệ hoặc không đủ hạng GPLX (BR-01).';

  @override
  String get insuranceExclusionsOffroadWaterClause =>
      'Loại trừ thiệt hại thủy kích do cố tình đi vào vùng ngập nước sâu hoặc vận hành ngoài đường giao thông công cộng.';

  @override
  String get insuranceExclusionsAdasSensorClause =>
      'Thiệt hại tác động vào vùng cảm biến ADAS/Radar/Camera hoặc kết cấu khung gầm được chuyển thẳng quy trình giám định bảo hiểm.';
}
