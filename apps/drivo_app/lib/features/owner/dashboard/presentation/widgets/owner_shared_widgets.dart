import 'dart:async';

import 'package:drivo_design_system/drivo_design_system.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../../core/security/security_guard.dart';
import '../../../fleet/domain/fleet_role.dart';

/// Khung bảo vệ màn hình nhạy cảm bật `drivo_secure_screen` (`FLAG_SECURE` Android /
/// che App Switcher iOS) khi hiển thị VNeID, MST, tài khoản ngân hàng hoặc Thu nhập/Thuế.
class OwnerSecureScreenScope extends ConsumerStatefulWidget {
  const OwnerSecureScreenScope({
    required this.child,
    this.badgeLabel = 'Màn hình bảo vệ (FLAG_SECURE)',
    this.screenCode = 'OWNER_EARNINGS_TAX',
    super.key,
  });

  final Widget child;
  final String badgeLabel;
  final String screenCode;

  @override
  ConsumerState<OwnerSecureScreenScope> createState() =>
      _OwnerSecureScreenScopeState();
}

class _OwnerSecureScreenScopeState
    extends ConsumerState<OwnerSecureScreenScope> {
  SecurityGuard? _guard;

  @override
  void initState() {
    super.initState();
    _guard = ref.read(securityGuardProvider);
    unawaited(
      _guard?.setSensitiveScreenProtectedWithWatermark(
        true,
        watermark: buildSensitiveScreenWatermark(
          screenCode: widget.screenCode,
          sessionTag: 'OWNER-SESSION',
        ),
      ),
    );
  }

  @override
  void dispose() {
    unawaited(_guard?.setSensitiveScreenProtectedWithWatermark(false));
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: <Widget>[
        Container(
          width: double.infinity,
          decoration: const BoxDecoration(
            color: DrivoOwnerTokens.emeraldSoftBg,
            border: Border(
              bottom: BorderSide(color: DrivoOwnerTokens.emeraldSoftBorder),
            ),
          ),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          child: Row(
            children: <Widget>[
              const Icon(
                Icons.verified_user_rounded,
                size: 16,
                color: DrivoOwnerTokens.emeraldDark,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  widget.badgeLabel,
                  style: const TextStyle(
                    fontSize: 12,
                    color: DrivoOwnerTokens.emeraldDark,
                    fontWeight: FontWeight.w700,
                    height: 1.25,
                  ),
                ),
              ),
            ],
          ),
        ),
        Expanded(child: widget.child),
      ],
    );
  }
}

/// Thông báo khóa quyền dành cho Nhân viên giao nhận (`FLEET_STAFF`)
/// khi truy cập các phân hệ giá, tài chính, thuế, ký quỹ hoặc tài khoản ngân hàng.
class FleetStaffRestrictedCard extends StatelessWidget {
  const FleetStaffRestrictedCard({
    required this.moduleName,
    this.onOpenCalendar,
    super.key,
  });

  final String moduleName;
  final VoidCallback? onOpenCalendar;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: DrivoSectionCard(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Container(
                width: 56,
                height: 56,
                decoration: BoxDecoration(
                  color: DrivoOwnerTokens.dangerSoftBg,
                  shape: BoxShape.circle,
                  border: Border.all(color: DrivoOwnerTokens.dangerSoftBorder),
                ),
                alignment: Alignment.center,
                child: const Icon(
                  Icons.lock_outline_rounded,
                  size: 28,
                  color: DrivoOwnerTokens.dangerRed,
                ),
              ),
              const SizedBox(height: 14),
              Text(
                'Quyền truy cập bị giới hạn (${FleetMemberRole.fleetStaff.apiValue})',
                style: const TextStyle(
                  fontSize: 15.5,
                  fontWeight: FontWeight.w800,
                  color: DrivoOwnerTokens.deepNavy,
                  height: 1.3,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 8),
              Text(
                'Vai trò Nhân viên giao nhận chỉ được xem/cập nhật Lịch xe và thực hiện '
                'Check-in/Check-out. Quyền truy cập "$moduleName" chỉ dành cho Chủ bãi xe (FLEET_OWNER).',
                style: const TextStyle(
                  fontSize: 13,
                  color: DrivoOwnerTokens.bodySlate,
                  height: 1.45,
                ),
                textAlign: TextAlign.center,
              ),
              if (onOpenCalendar != null) ...<Widget>[
                const SizedBox(height: 18),
                DrivoGradientPillButton(
                  label: 'Mở Lịch xe',
                  icon: Icons.calendar_month_rounded,
                  height: 46,
                  onPressed: onOpenCalendar,
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// Banner phản hồi lỗi / thành công chuẩn thương hiệu DRIVO dùng chung cho các màn hình Chủ xe.
class OwnerStatusMessageBanner extends StatelessWidget {
  const OwnerStatusMessageBanner({
    this.errorMessage,
    this.feedbackMessage,
    super.key,
  });

  final String? errorMessage;
  final String? feedbackMessage;

  @override
  Widget build(BuildContext context) {
    if (errorMessage != null && errorMessage!.isNotEmpty) {
      return Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: DrivoOwnerTokens.dangerSoftBg,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: DrivoOwnerTokens.dangerSoftBorder),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              const Padding(
                padding: EdgeInsets.only(top: 1),
                child: Icon(
                  Icons.error_outline_rounded,
                  size: 18,
                  color: DrivoOwnerTokens.dangerRed,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  errorMessage!,
                  style: const TextStyle(
                    fontSize: 12.5,
                    color: DrivoOwnerTokens.dangerRed,
                    fontWeight: FontWeight.w600,
                    height: 1.35,
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    }

    if (feedbackMessage != null && feedbackMessage!.isNotEmpty) {
      return Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: DrivoOwnerTokens.emeraldSoftBg,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: DrivoOwnerTokens.emeraldSoftBorder),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              const Padding(
                padding: EdgeInsets.only(top: 1),
                child: Icon(
                  Icons.check_circle_rounded,
                  size: 18,
                  color: DrivoOwnerTokens.emeraldDark,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  feedbackMessage!,
                  style: const TextStyle(
                    fontSize: 12.5,
                    color: DrivoOwnerTokens.emeraldDark,
                    fontWeight: FontWeight.w600,
                    height: 1.35,
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    }

    return const SizedBox.shrink();
  }
}

/// Định dạng ngày giờ Việt Nam (UTC+7) gọn gàng không cần intl nặng.
String formatVietnamDateTime(DateTime utc) {
  final vn = utc.toUtc().add(const Duration(hours: 7));
  String two(int n) => n.toString().padLeft(2, '0');
  return '${two(vn.day)}/${two(vn.month)}/${vn.year} ${two(vn.hour)}:${two(vn.minute)}';
}

String formatVietnamDate(DateTime utc) {
  final vn = utc.toUtc().add(const Duration(hours: 7));
  String two(int n) => n.toString().padLeft(2, '0');
  return '${two(vn.day)}/${two(vn.month)}/${vn.year}';
}
