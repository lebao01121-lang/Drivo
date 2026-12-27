import 'package:drivo_design_system/drivo_design_system.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../consent_privacy/domain/consent_entities.dart';
import '../../application/register_controller.dart';

/// Mở bảng BottomSheet Điều khoản & Đồng ý Dữ liệu Cá nhân Tách lớp
/// theo Luật BVDLCN 91/2025/QH15 + NĐ 356/2025 (4 công tắc độc lập; Tiếp thị mặc định TẮT).
Future<void> showGranularConsentBottomSheet(BuildContext context) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: DrivoAuthTokens.surfaceWhite,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
    ),
    builder: (sheetContext) => const GranularConsentBottomSheet(),
  );
}

class GranularConsentBottomSheet extends ConsumerWidget {
  const GranularConsentBottomSheet({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(registerControllerProvider);
    final controller = ref.read(registerControllerProvider.notifier);
    final consents = state.consents;

    return SafeArea(
      top: false,
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: DrivoAuthTokens.outlineBorder,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 16),
            const Text(
              'Điều khoản & Chính sách bảo mật (Luật 91/2025)',
              key: Key('register_consent_sheet_title'),
              style: TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w700,
                color: DrivoAuthTokens.deepNavy,
              ),
            ),
            const SizedBox(height: 6),
            const Text(
              'Bạn kiểm soát độc lập từng nhóm dữ liệu cá nhân theo Luật BVDLCN 91/2025 & NĐ 356/2025. Mục tiếp thị luôn mặc định TẮT và có thể rút lại bất cứ lúc nào.',
              style: TextStyle(
                fontSize: 13,
                color: DrivoAuthTokens.bodySlate,
                height: 1.4,
              ),
            ),
            const SizedBox(height: 14),
            _ConsentSwitchTile(
              switchKey: const Key('register_consent_switch_basic'),
              title: '1. Dữ liệu hợp đồng cơ bản (Bắt buộc)',
              subtitle: 'Họ tên, số điện thoại, lịch sử đặt xe và hóa đơn/thuế phục vụ thực hiện hợp đồng thuê xe.',
              value: consents.basicContract,
              onChanged: (v) =>
                  controller.setConsentPurpose(ConsentPurpose.basicContract, v),
            ),
            const SizedBox(height: 10),
            _ConsentSwitchTile(
              switchKey: const Key('register_consent_switch_biometric'),
              title: '2. Định danh eKYC & sinh trắc học (Bắt buộc)',
              subtitle: 'Đọc chip NFC CCCD, kiểm tra khuôn mặt Liveness, GPLX và VNeID chủ xe. Lưu trữ tại Việt Nam; không giữ ảnh gốc trên máy.',
              value: consents.biometricAndId,
              onChanged: (v) => controller.setConsentPurpose(
                ConsentPurpose.biometricAndId,
                v,
              ),
            ),
            const SizedBox(height: 10),
            _ConsentSwitchTile(
              switchKey: const Key('register_consent_switch_telematics'),
              title: '3. Thông báo dữ liệu an ninh xe (Tùy chọn)',
              subtitle: 'Ứng dụng không xin quyền vị trí nền. Dữ liệu an ninh xe (nếu xe gắn thiết bị GPS) chỉ dùng theo SOP chống chiếm đoạt/SOS.',
              value: consents.vehicleTelematics,
              onChanged: (v) => controller.setConsentPurpose(
                ConsentPurpose.vehicleTelematics,
                v,
              ),
            ),
            const SizedBox(height: 10),
            _ConsentSwitchTile(
              switchKey: const Key('register_consent_switch_marketing'),
              title: '4. Ưu đãi & tiếp thị (Tùy chọn — Mặc định TẮT)',
              subtitle: 'Thông báo tính năng mới và ưu đãi. Không ảnh hưởng quyền thuê xe nếu giữ TẮT.',
              value: consents.marketingPromotions,
              onChanged: (v) => controller.setConsentPurpose(
                ConsentPurpose.marketingPromotions,
                v,
              ),
            ),
            if (!consents.canProceedCoreRental) ...<Widget>[
              const SizedBox(height: 12),
              const Text(
                'Vui lòng bật riêng mục (1) và (2) để đủ điều kiện giao kết hợp đồng thuê xe điện tử.',
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w500,
                  color: Color(0xFFDC2626),
                ),
              ),
            ],
            const SizedBox(height: 16),
            SizedBox(
              height: 48,
              child: FilledButton(
                key: const Key('register_consent_confirm_btn'),
                style: DrivoAuthTokens.primaryPillButtonStyle(minHeight: 48),
                onPressed: consents.canProceedCoreRental
                    ? () {
                        controller.confirmGranularConsents();
                        Navigator.of(context).pop();
                      }
                    : null,
                child: const Text('XÁC NHẬN LỰA CHỌN'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ConsentSwitchTile extends StatelessWidget {
  const _ConsentSwitchTile({
    required this.switchKey,
    required this.title,
    required this.subtitle,
    required this.value,
    required this.onChanged,
  });

  final Key switchKey;
  final String title;
  final String subtitle;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: DrivoAuthTokens.segmentedTrackBg,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: const BorderSide(color: DrivoAuthTokens.segmentedTrackBorder),
      ),
      child: SwitchListTile(
        key: switchKey,
        value: value,
        onChanged: onChanged,
        activeThumbColor: DrivoAuthTokens.surfaceWhite,
        activeTrackColor: DrivoAuthTokens.electricTeal,
        title: Text(
          title,
          style: const TextStyle(
            fontSize: 13.5,
            fontWeight: FontWeight.w700,
            color: DrivoAuthTokens.deepNavy,
          ),
        ),
        subtitle: Padding(
          padding: const EdgeInsets.only(top: 4),
          child: Text(
            subtitle,
            style: const TextStyle(
              fontSize: 12,
              color: DrivoAuthTokens.bodySlate,
              height: 1.35,
            ),
          ),
        ),
      ),
    );
  }
}
