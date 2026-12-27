import 'package:meta/meta.dart';

/// Vai trò mục tiêu dùng ở tầng Domain thuần (không phụ thuộc Flutter/Riverpod).
enum RoleTarget { renter, owner }

/// Trạng thái hồ sơ chủ xe dùng cho luật chuyển đổi vai trò Dual-Role.
enum OwnerOnboardingState {
  notRegistered,
  pendingVneid,
  pendingReview,
  approved,
  suspended,
}

@immutable
final class RoleSwitchDecision {
  const RoleSwitchDecision({
    required this.allowedImmediateSwitch,
    required this.targetRoute,
    this.reasonVi,
  });

  final bool allowedImmediateSwitch;
  final String targetRoute;
  final String? reasonVi;
}

/// Nghiệp vụ đánh giá Guard chuyển đổi vai trò Khách thuê ⇄ Chủ xe (`lotrinh.md` §4.6).
final class EvaluateRoleSwitchUseCase {
  const EvaluateRoleSwitchUseCase();

  RoleSwitchDecision evaluate({
    required bool isAuthenticated,
    required bool hasRequiredConsents,
    required RoleTarget target,
    required OwnerOnboardingState ownerStatus,
  }) {
    if (!isAuthenticated) {
      return const RoleSwitchDecision(
        allowedImmediateSwitch: false,
        targetRoute: '/auth',
        reasonVi: 'Vui lòng đăng nhập để sử dụng ứng dụng.',
      );
    }
    if (!hasRequiredConsents) {
      return const RoleSwitchDecision(
        allowedImmediateSwitch: false,
        targetRoute: '/consent',
        reasonVi: 'Vui lòng hoàn tất đồng ý dữ liệu cá nhân theo Luật 91/2025.',
      );
    }
    if (target == RoleTarget.renter) {
      return const RoleSwitchDecision(
        allowedImmediateSwitch: true,
        targetRoute: '/r/explore',
      );
    }

    return switch (ownerStatus) {
      OwnerOnboardingState.approved => const RoleSwitchDecision(
        allowedImmediateSwitch: true,
        targetRoute: '/o/dashboard',
      ),
      OwnerOnboardingState.notRegistered => const RoleSwitchDecision(
        allowedImmediateSwitch: false,
        targetRoute: '/role/become-owner',
        reasonVi: 'Cần đăng ký trở thành Chủ xe và định danh VNeID theo Luật TMĐT 122/2025.',
      ),
      OwnerOnboardingState.pendingVneid => const RoleSwitchDecision(
        allowedImmediateSwitch: false,
        targetRoute: '/o/onboarding-vneid',
        reasonVi:
            'Hoàn tất xác thực VNeID, MST và tài khoản ngân hàng chính chủ.',
      ),
      OwnerOnboardingState.pendingReview => const RoleSwitchDecision(
        allowedImmediateSwitch: false,
        targetRoute: '/role/owner-pending',
        reasonVi: 'Hồ sơ Chủ xe đang được vận hành Drivo kiểm duyệt.',
      ),
      OwnerOnboardingState.suspended => const RoleSwitchDecision(
        allowedImmediateSwitch: false,
        targetRoute: '/role/owner-pending',
        reasonVi: 'Tài khoản Chủ xe đang tạm khóa. Vui lòng liên hệ CSKH 24/7.',
      ),
    };
  }
}

abstract interface class RolePreferenceRepository {
  Future<void> persistLastActiveRole(RoleTarget role);
  Future<RoleTarget> readLastActiveRole();
}
