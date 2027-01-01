import 'dart:ui';

import 'package:drivo_core/drivo_core.dart';
import 'package:drivo_l10n/drivo_l10n.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Vai trò nghiệp vụ trong mô hình Single-App, Dual-Role.
enum UserRole {
  renter,
  owner;

  String get displayName => switch (this) {
    UserRole.renter => 'Khách thuê',
    UserRole.owner => 'Chủ xe',
  };

  String get homePath => switch (this) {
    UserRole.renter => '/r/explore',
    UserRole.owner => '/o/dashboard',
  };
}

/// 2 vai trò đội xe trong MVP (`lotrinh.md` §2.3 & §5.4):
/// `fleetOwner` (Chủ bãi toàn quyền) và `fleetStaff` (Nhân viên giao nhận — bị khóa tài chính/giá/ngân hàng).
enum FleetMemberRole { none, fleetOwner, fleetStaff }

/// Cấp độ định danh eKYC (tuân thủ Luật TMĐT 122/2025 & yêu cầu chống chiếm đoạt xe).
enum KycLevel { none, ocrOnly, nfcVerified }

/// Trạng thái hồ sơ Chủ xe (người bán trên sàn phải xác thực VNeID theo Luật TMĐT 122/2025).
enum OwnerStatus {
  notRegistered,
  pendingVneid,
  pendingReview,
  approved,
  suspended,
}

/// 4 nhóm đồng ý dữ liệu tách lớp theo Luật BVDLCN 91/2025 + NĐ 356/2025.
@immutable
final class GranularConsentState {
  const GranularConsentState({
    required this.basicContractData,
    required this.biometricAndIdData,
    required this.vehicleTelematicsNotice,
    required this.marketingPromotions,
    this.policyVersion = '2026-01',
    this.updatedAt,
  });

  factory GranularConsentState.initialUnaccepted() =>
      const GranularConsentState(
        basicContractData: false,
        biometricAndIdData: false,
        vehicleTelematicsNotice: false,
        // Marketing BẮT BUỘC mặc định TẮT theo Luật 91/2025.
        marketingPromotions: false,
      );

  factory GranularConsentState.previewAccepted() => GranularConsentState(
    basicContractData: true,
    biometricAndIdData: true,
    vehicleTelematicsNotice: true,
    marketingPromotions: false,
    updatedAt: DateTime.utc(2026, 12, 13),
  );

  final bool basicContractData;
  final bool biometricAndIdData;
  final bool vehicleTelematicsNotice;
  final bool marketingPromotions;
  final String policyVersion;
  final DateTime? updatedAt;

  bool get hasRequiredCoreConsents => basicContractData && biometricAndIdData;

  GranularConsentState copyWith({
    bool? basicContractData,
    bool? biometricAndIdData,
    bool? vehicleTelematicsNotice,
    bool? marketingPromotions,
    String? policyVersion,
    DateTime? updatedAt,
  }) {
    return GranularConsentState(
      basicContractData: basicContractData ?? this.basicContractData,
      biometricAndIdData: biometricAndIdData ?? this.biometricAndIdData,
      vehicleTelematicsNotice:
          vehicleTelematicsNotice ?? this.vehicleTelematicsNotice,
      marketingPromotions: marketingPromotions ?? this.marketingPromotions,
      policyVersion: policyVersion ?? this.policyVersion,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }
}

/// Thông tin GPLX tóm tắt trong phiên để kiểm tra khóa nút đặt xe sớm theo BR-01.
@immutable
final class SessionDriverLicense {
  const SessionDriverLicense({
    required this.licenseClass,
    required this.isAutomaticOnly,
    required this.issuedAt,
    required this.expiresAt,
    required this.holderBirthDate,
    this.verified = true,
  });

  final String licenseClass;
  final bool isAutomaticOnly;
  final DateTime issuedAt;
  final DateTime expiresAt;
  final DateTime holderBirthDate;
  final bool verified;
}

/// Trạng thái phiên làm việc của tài khoản hiện tại.
@immutable
final class SessionState {
  const SessionState({
    required this.isAuthenticated,
    required this.userId,
    required this.roles,
    required this.activeRole,
    required this.kycLevel,
    required this.ownerStatus,
    this.consents = const GranularConsentState(
      basicContractData: true,
      biometricAndIdData: true,
      vehicleTelematicsNotice: true,
      marketingPromotions: false,
    ),
    this.fleetRole = FleetMemberRole.fleetOwner,
    this.displayName = 'Nguyễn Minh Anh',
    this.maskedPhone = '090***4567',
    this.email = '',
    this.nonNfcFallbackFlagged = false,
    this.driverLicense,
    this.locale = DrivoLocales.vi,
  });

  /// Phiên mẫu ở giai đoạn dựng khung (cho phép trải nghiệm chuyển đổi Dual-Role ngay
  /// và bảo toàn 100% tương thích với bài test Dual-Role gốc).
  factory SessionState.previewDualRole() => SessionState(
    isAuthenticated: true,
    userId: 'preview-user',
    roles: const <UserRole>{UserRole.renter, UserRole.owner},
    activeRole: UserRole.renter,
    kycLevel: KycLevel.nfcVerified,
    ownerStatus: OwnerStatus.approved,
    consents: GranularConsentState.previewAccepted(),
    fleetRole: FleetMemberRole.fleetOwner,
    driverLicense: SessionDriverLicense(
      licenseClass: 'B',
      isAutomaticOnly: false,
      issuedAt: DateTime.utc(2020, 6, 1),
      expiresAt: DateTime.utc(2030, 6, 1),
      holderBirthDate: DateTime.utc(1995, 4, 15),
    ),
  );

  factory SessionState.unauthenticated() => SessionState(
    isAuthenticated: false,
    userId: null,
    roles: const <UserRole>{},
    activeRole: UserRole.renter,
    kycLevel: KycLevel.none,
    ownerStatus: OwnerStatus.notRegistered,
    consents: GranularConsentState.initialUnaccepted(),
    fleetRole: FleetMemberRole.none,
    displayName: '',
    maskedPhone: '',
  );

  final bool isAuthenticated;
  final String? userId;
  final Set<UserRole> roles;
  final UserRole activeRole;
  final KycLevel kycLevel;
  final OwnerStatus ownerStatus;
  final GranularConsentState consents;
  final FleetMemberRole fleetRole;
  final String displayName;
  final String maskedPhone;
  final String email;
  final bool nonNfcFallbackFlagged;
  final SessionDriverLicense? driverLicense;
  final Locale locale;

  bool get hasRequiredConsents => consents.hasRequiredCoreConsents;

  bool get canAccessOwnerShell =>
      roles.contains(UserRole.owner) && ownerStatus == OwnerStatus.approved;

  bool get canAccessOwnerFinance =>
      canAccessOwnerShell && fleetRole != FleetMemberRole.fleetStaff;

  SessionState copyWith({
    bool? isAuthenticated,
    String? userId,
    Set<UserRole>? roles,
    UserRole? activeRole,
    KycLevel? kycLevel,
    OwnerStatus? ownerStatus,
    GranularConsentState? consents,
    FleetMemberRole? fleetRole,
    String? displayName,
    String? maskedPhone,
    String? email,
    bool? nonNfcFallbackFlagged,
    SessionDriverLicense? driverLicense,
    Locale? locale,
  }) {
    return SessionState(
      isAuthenticated: isAuthenticated ?? this.isAuthenticated,
      userId: userId ?? this.userId,
      roles: roles ?? this.roles,
      activeRole: activeRole ?? this.activeRole,
      kycLevel: kycLevel ?? this.kycLevel,
      ownerStatus: ownerStatus ?? this.ownerStatus,
      consents: consents ?? this.consents,
      fleetRole: fleetRole ?? this.fleetRole,
      displayName: displayName ?? this.displayName,
      maskedPhone: maskedPhone ?? this.maskedPhone,
      email: email ?? this.email,
      nonNfcFallbackFlagged:
          nonNfcFallbackFlagged ?? this.nonNfcFallbackFlagged,
      driverLicense: driverLicense ?? this.driverLicense,
      locale: locale ?? this.locale,
    );
  }
}

/// Ghi đè trạng thái phiên khởi tạo cho Option 1 Startup Flow khi mở ứng dụng thật.
/// Mặc định trả về `null` để mọi widget test bơm `DrivoApp` vẫn dùng `SessionState.previewDualRole()`.
final initialSessionStateProvider = Provider<SessionState?>((ref) => null);

/// Bộ điều phối phiên và chuyển đổi vai trò Dual-Role.
final class SessionController extends Notifier<SessionState> {
  @override
  SessionState build() =>
      ref.watch(initialSessionStateProvider) ?? SessionState.previewDualRole();

  /// Chuyển đổi giữa giao diện Khách thuê và Chủ xe.
  Result<UserRole> switchRole(UserRole targetRole) {
    if (targetRole == UserRole.owner && !state.canAccessOwnerShell) {
      return const FailureResult<UserRole>(
        ValidationFailure(
          message: 'Tài khoản cần hoàn tất xác thực VNeID và duyệt hồ sơ Chủ xe trước khi mở chế độ Chủ xe.',
          code: 'OWNER_NOT_APPROVED',
        ),
      );
    }

    state = state.copyWith(activeRole: targetRole);
    return Success<UserRole>(targetRole);
  }

  /// Chuyển nhanh sang vai trò còn lại.
  Result<UserRole> toggleRole() {
    final next = state.activeRole == UserRole.renter
        ? UserRole.owner
        : UserRole.renter;
    return switchRole(next);
  }

  void completeSignIn({
    required String userId,
    required Set<UserRole> roles,
    required KycLevel kycLevel,
    required OwnerStatus ownerStatus,
    required bool requiresConsent,
    UserRole? activeRole,
    String? displayName,
    String? maskedPhone,
    String? email,
    SessionDriverLicense? driverLicense,
    FleetMemberRole? fleetRole,
  }) {
    final resolvedActive = activeRole != null && roles.contains(activeRole)
        ? activeRole
        : (roles.contains(UserRole.renter) ? UserRole.renter : UserRole.owner);
    final resolvedDriverLicense =
        driverLicense ??
        state.driverLicense ??
        (kycLevel == KycLevel.nfcVerified
            ? SessionDriverLicense(
                licenseClass: 'B',
                isAutomaticOnly: false,
                issuedAt: DateTime.utc(2020, 6, 1),
                expiresAt: DateTime.utc(2030, 6, 1),
                holderBirthDate: DateTime.utc(1995, 4, 15),
              )
            : null);
    final resolvedFleetRole =
        fleetRole ??
        (ownerStatus == OwnerStatus.approved &&
                state.fleetRole == FleetMemberRole.none
            ? FleetMemberRole.fleetOwner
            : state.fleetRole);

    state = state.copyWith(
      isAuthenticated: true,
      userId: userId,
      roles: roles,
      activeRole: resolvedActive,
      kycLevel: kycLevel,
      ownerStatus: ownerStatus,
      consents: requiresConsent
          ? GranularConsentState.initialUnaccepted()
          : GranularConsentState.previewAccepted(),
      fleetRole: resolvedFleetRole,
      displayName: displayName ?? state.displayName,
      maskedPhone: maskedPhone ?? state.maskedPhone,
      email: email ?? state.email,
      driverLicense: resolvedDriverLicense,
    );
  }

  void updateConsents(GranularConsentState nextConsents) {
    state = state.copyWith(consents: nextConsents);
  }

  void updateKycStatus({
    required KycLevel kycLevel,
    bool nonNfcFallbackFlagged = false,
    SessionDriverLicense? driverLicense,
  }) {
    state = state.copyWith(
      kycLevel: kycLevel,
      nonNfcFallbackFlagged: nonNfcFallbackFlagged,
      driverLicense: driverLicense ?? state.driverLicense,
    );
  }

  void updateOwnerStatus(
    OwnerStatus ownerStatus, {
    FleetMemberRole? fleetRole,
  }) {
    final nextRoles = Set<UserRole>.from(state.roles);
    if (ownerStatus == OwnerStatus.approved) {
      nextRoles.add(UserRole.owner);
    }
    state = state.copyWith(
      ownerStatus: ownerStatus,
      roles: Set<UserRole>.unmodifiable(nextRoles),
      fleetRole: fleetRole ?? state.fleetRole,
    );
  }

  void setLocale(Locale locale) {
    state = state.copyWith(locale: locale);
  }

  void signOut() {
    state = SessionState.unauthenticated();
  }
}

final sessionProvider = NotifierProvider<SessionController, SessionState>(
  SessionController.new,
);
