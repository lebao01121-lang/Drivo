import 'package:drivo_design_system/drivo_design_system.dart';
import 'package:material_ui/material_ui.dart';

/// Block 4 — Banner đặc quyền thương hiệu `DRIVO ZERO CỌC` chuẩn tuân thủ pháp lý:
/// Nền chuyển sắc `#083A4F -> #007991`, bo góc `14dp`, chữ trắng tương phản cao.
class DrivoZeroDepositBanner extends StatelessWidget {
  const DrivoZeroDepositBanner({this.onTap, super.key});

  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(14),
        child: InkWell(
          key: const Key('home_zero_deposit_banner'),
          borderRadius: BorderRadius.circular(14),
          onTap: onTap,
          child: Ink(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              gradient: DrivoHomeTokens.bannerGradient,
              borderRadius: BorderRadius.circular(14),
            ),
            child: const Text.rich(
              TextSpan(
                style: TextStyle(
                  color: DrivoHomeTokens.surfaceWhite,
                  fontSize: 12.5,
                  height: 1.45,
                ),
                children: <InlineSpan>[
                  TextSpan(
                    text: 'DRIVO ZERO CỌC',
                    style: TextStyle(fontWeight: FontWeight.w800),
                  ),
                  TextSpan(
                    text: ' — Miễn thế chấp tiền mặt theo điểm tín nhiệm, duyệt nhanh eKYC 5 phút. Bảo hiểm vật chất MIC theo chuyến.',
                    style: TextStyle(fontWeight: FontWeight.w400),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
