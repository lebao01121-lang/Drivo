import 'package:drivo_design_system/drivo_design_system.dart';
import 'package:material_ui/material_ui.dart';

import '../../domain/vehicle_detail_entities.dart';

/// Thẻ chính sách đặt cọc / miễn thế chấp tiền mặt hiển thị động từ `PricingQuote.depositPolicy` (`BR-11`).
class VehicleDepositBanner extends StatelessWidget {
  const VehicleDepositBanner({required this.depositPolicy, super.key});

  final DepositPolicySummary depositPolicy;

  @override
  Widget build(BuildContext context) {
    final isZeroDeposit = depositPolicy.isZeroDepositEligible;

    return Container(
      key: const Key('vehicle_deposit_banner'),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: isZeroDeposit
            ? DrivoDetailTokens.emeraldSoftBg
            : DrivoDetailTokens.chipSurface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: isZeroDeposit
              ? DrivoDetailTokens.emeraldSoftBorder
              : DrivoDetailTokens.cardBorder,
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Padding(
            padding: const EdgeInsets.only(top: 1),
            child: Icon(
              isZeroDeposit
                  ? Icons.verified_user_rounded
                  : Icons.account_balance_outlined,
              size: 20,
              color: isZeroDeposit
                  ? DrivoDetailTokens.emeraldGreen
                  : DrivoDetailTokens.electricTealDark,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  depositPolicy.bannerTitle,
                  style: TextStyle(
                    fontSize: 12.8,
                    fontWeight: FontWeight.w800,
                    color: isZeroDeposit
                        ? DrivoDetailTokens.emeraldDark
                        : DrivoDetailTokens.deepNavy,
                    height: 1.25,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  depositPolicy.bannerSubtitle,
                  style: const TextStyle(
                    fontSize: 11.8,
                    fontWeight: FontWeight.w400,
                    color: DrivoDetailTokens.bodySlate,
                    height: 1.3,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
