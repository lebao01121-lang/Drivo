import 'package:drivo_core/drivo_core.dart';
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

/// Trạng thái phiên làm việc của tài khoản hiện tại.
final class SessionState {
  const SessionState({
    required this.isAuthenticated,
    required this.userId,
    required this.roles,
    required this.activeRole,
    required this.kycLevel,
    required this.ownerStatus,
  });

  /// Phiên mẫu ở giai đoạn dựng khung (cho phép trải nghiệm chuyển đổi Dual-Role ngay).
  factory SessionState.previewDualRole() => const SessionState(
    isAuthenticated: true,
    userId: 'preview-user',
    roles: <UserRole>{UserRole.renter, UserRole.owner},
    activeRole: UserRole.renter,
    kycLevel: KycLevel.nfcVerified,
    ownerStatus: OwnerStatus.approved,
  );

  final bool isAuthenticated;
  final String? userId;
  final Set<UserRole> roles;
  final UserRole activeRole;
  final KycLevel kycLevel;
  final OwnerStatus ownerStatus;

  bool get canAccessOwnerShell =>
      roles.contains(UserRole.owner) && ownerStatus == OwnerStatus.approved;

  SessionState copyWith({
    bool? isAuthenticated,
    String? userId,
    Set<UserRole>? roles,
    UserRole? activeRole,
    KycLevel? kycLevel,
    OwnerStatus? ownerStatus,
  }) {
    return SessionState(
      isAuthenticated: isAuthenticated ?? this.isAuthenticated,
      userId: userId ?? this.userId,
      roles: roles ?? this.roles,
      activeRole: activeRole ?? this.activeRole,
      kycLevel: kycLevel ?? this.kycLevel,
      ownerStatus: ownerStatus ?? this.ownerStatus,
    );
  }
}

/// Bộ điều phối phiên và chuyển đổi vai trò Dual-Role.
final class SessionController extends Notifier<SessionState> {
  @override
  SessionState build() => SessionState.previewDualRole();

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
}

final sessionProvider = NotifierProvider<SessionController, SessionState>(
  SessionController.new,
);
