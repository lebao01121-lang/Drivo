import 'package:drivo_design_system/drivo_design_system.dart';
import 'package:material_ui/material_ui.dart';

import '../../domain/vehicle_detail_entities.dart';

/// Thanh đáy cố định (`StickyBookingBottomBar`) kèm dải cảnh báo tự động khóa **BR-01**
/// ngay phía trên khi GPLX / eKYC không hợp lệ (hạng B AT-only xem xe MT, GPLX hết hạn...).
class StickyBookingBottomBar extends StatelessWidget {
  const StickyBookingBottomBar({
    required this.quote,
    required this.eligibility,
    required this.onBookNow,
    super.key,
  });

  final PricingQuote quote;
  final LicenseEligibilityResult eligibility;
  final VoidCallback onBookNow;

  @override
  Widget build(BuildContext context) {
    final isEligible = eligibility.isEligible;

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        if (!isEligible)
          Container(
            key: const Key('vehicle_br01_blocked_card'),
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            decoration: const BoxDecoration(
              color: DrivoDetailTokens.warningAmberBg,
              border: Border(
                top: BorderSide(color: DrivoDetailTokens.warningAmberBorder),
                bottom: BorderSide(color: DrivoDetailTokens.warningAmberBorder),
              ),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                const Padding(
                  padding: EdgeInsets.only(top: 1),
                  child: Icon(
                    Icons.gpp_bad_outlined,
                    size: 18,
                    color: DrivoDetailTokens.warningAmberText,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      const Text(
                        'Nút đặt xe đang tạm khóa theo quy tắc BR-01',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w800,
                          color: DrivoDetailTokens.warningAmberText,
                          height: 1.25,
                        ),
                      ),
                      const SizedBox(height: 2),
                      for (final reason in eligibility.blockingReasons)
                        Text(
                          '• $reason',
                          style: const TextStyle(
                            fontSize: 11.4,
                            fontWeight: FontWeight.w500,
                            color: DrivoDetailTokens.warningAmberText,
                            height: 1.3,
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        DecoratedBox(
          decoration: const BoxDecoration(
            color: DrivoDetailTokens.surfaceWhite,
            border: Border(
              top: BorderSide(color: DrivoDetailTokens.cardBorder),
            ),
            boxShadow: <BoxShadow>[
              BoxShadow(
                color: Color(0x140F2336),
                blurRadius: 12,
                offset: Offset(0, -4),
              ),
            ],
          ),
          child: SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
              child: Row(
                children: <Widget>[
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: Alignment.centerLeft,
                          child: Text(
                            quote.totalAmount.format(),
                            key: const Key('sticky_bar_total_price'),
                            style: const TextStyle(
                              fontSize: 18.5,
                              fontWeight: FontWeight.w800,
                              color: DrivoDetailTokens.deepNavy,
                              height: 1.15,
                            ),
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          quote.totalDurationCaption,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 11.8,
                            fontWeight: FontWeight.w500,
                            color: DrivoDetailTokens.mutedGray,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 12),
                  DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: isEligible
                          ? DrivoDetailTokens.ctaGradient
                          : null,
                      color: isEligible ? null : DrivoDetailTokens.cardBorder,
                      borderRadius: BorderRadius.circular(24),
                      boxShadow: isEligible
                          ? const <BoxShadow>[
                              BoxShadow(
                                color: Color(0x3300A9C6),
                                blurRadius: 10,
                                offset: Offset(0, 4),
                              ),
                            ]
                          : null,
                    ),
                    child: FilledButton(
                      key: const Key('vehicle_book_now_btn'),
                      onPressed: isEligible ? onBookNow : null,
                      style: FilledButton.styleFrom(
                        backgroundColor: Colors.transparent,
                        disabledBackgroundColor: Colors.transparent,
                        foregroundColor: DrivoDetailTokens.surfaceWhite,
                        disabledForegroundColor: DrivoDetailTokens.mutedGray,
                        shadowColor: Colors.transparent,
                        surfaceTintColor: Colors.transparent,
                        elevation: 0,
                        minimumSize: const Size(164, 48),
                        padding: const EdgeInsets.symmetric(horizontal: 20),
                        shape: const StadiumBorder(),
                      ),
                      child: Text(
                        isEligible ? 'ĐẶT XE NGAY →' : 'ĐÃ KHÓA (BR-01)',
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 0.25,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}
