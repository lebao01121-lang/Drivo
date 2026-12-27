import 'package:drivo_design_system/drivo_design_system.dart';
import 'package:material_ui/material_ui.dart';

import '../../domain/vehicle_detail_entities.dart';

/// Thẻ `Bảng tính giá minh bạch` All-in 2 lớp hiển thị thuần dữ liệu từ `PricingQuote` do Máy chủ trả về
/// (KHÔNG tự tính toán công thức giá/bảo hiểm ở tầng UI), gắn nút mở `Bảng trần phụ phí` (`BR-03`)
/// và biểu tượng `ⓘ` điều khoản & loại trừ bảo hiểm MIC (`BR-04`).
class TransparentPriceCard extends StatelessWidget {
  const TransparentPriceCard({
    required this.quote,
    required this.transparentPricingNote,
    required this.onTapSurchargeCaps,
    required this.onTapInsuranceInfo,
    super.key,
  });

  final PricingQuote quote;
  final String transparentPricingNote;
  final VoidCallback onTapSurchargeCaps;
  final VoidCallback onTapInsuranceInfo;

  @override
  Widget build(BuildContext context) {
    return Container(
      key: const Key('vehicle_transparent_price_card'),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: DrivoDetailTokens.chipSurface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: DrivoDetailTokens.cardBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              const Expanded(
                child: Text(
                  'Bảng tính giá minh bạch',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 14.5,
                    fontWeight: FontWeight.w800,
                    color: DrivoDetailTokens.deepNavy,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              InkWell(
                key: const Key('vehicle_surcharge_caps_btn'),
                onTap: onTapSurchargeCaps,
                borderRadius: BorderRadius.circular(6),
                child: const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 4, vertical: 2),
                  child: Text(
                    'Bảng trần phụ phí',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: DrivoDetailTokens.electricTealDark,
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: <Widget>[
              const Icon(
                Icons.calendar_today_outlined,
                size: 13.5,
                color: DrivoDetailTokens.mutedGray,
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  'Thời gian: ${quote.timeRangeDisplay}',
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                    color: DrivoDetailTokens.bodySlate,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          for (final item in quote.lineItems)
            Padding(
              padding: const EdgeInsets.only(bottom: 7),
              child: _PriceLineRow(
                item: item,
                onTapInsuranceInfo: onTapInsuranceInfo,
              ),
            ),
          const Divider(
            height: 18,
            thickness: 1,
            color: DrivoDetailTokens.cardBorder,
          ),
          Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: <Widget>[
              const Text(
                'Tổng cộng:',
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w800,
                  color: DrivoDetailTokens.deepNavy,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  quote.formattedTotalWithSuffix,
                  key: const Key('vehicle_price_total_text'),
                  textAlign: TextAlign.end,
                  style: const TextStyle(
                    fontSize: 14.5,
                    fontWeight: FontWeight.w800,
                    color: DrivoDetailTokens.emeraldDark,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            '$transparentPricingNote · Giữ báo giá ${quote.ttlMinutes} phút.',
            style: const TextStyle(
              fontSize: 10.8,
              fontWeight: FontWeight.w400,
              color: DrivoDetailTokens.mutedGray,
              height: 1.35,
            ),
          ),
        ],
      ),
    );
  }
}

class _PriceLineRow extends StatelessWidget {
  const _PriceLineRow({required this.item, required this.onTapInsuranceInfo});

  final PriceLineItem item;
  final VoidCallback onTapInsuranceInfo;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Expanded(
          child: item.showInsuranceInfoButton
              ? Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: <Widget>[
                    Flexible(
                      child: Text(
                        '• ${item.label}',
                        style: const TextStyle(
                          fontSize: 12.2,
                          fontWeight: FontWeight.w500,
                          color: DrivoDetailTokens.bodyDark,
                          height: 1.3,
                        ),
                      ),
                    ),
                    const SizedBox(width: 4),
                    InkWell(
                      key: const Key('vehicle_insurance_info_btn'),
                      onTap: onTapInsuranceInfo,
                      borderRadius: BorderRadius.circular(12),
                      child: const Padding(
                        padding: EdgeInsets.all(2),
                        child: Icon(
                          Icons.info_outline_rounded,
                          size: 15,
                          color: DrivoDetailTokens.electricTealDark,
                        ),
                      ),
                    ),
                  ],
                )
              : Text(
                  '• ${item.label}',
                  style: const TextStyle(
                    fontSize: 12.2,
                    fontWeight: FontWeight.w500,
                    color: DrivoDetailTokens.bodyDark,
                    height: 1.3,
                  ),
                ),
        ),
        const SizedBox(width: 8),
        Text(
          item.formattedValueLabel,
          textAlign: TextAlign.end,
          style: TextStyle(
            fontSize: 12.2,
            fontWeight: item.isHighlightPositive
                ? FontWeight.w700
                : FontWeight.w600,
            color: item.isHighlightPositive
                ? DrivoDetailTokens.emeraldDark
                : DrivoDetailTokens.deepNavy,
            height: 1.3,
          ),
        ),
      ],
    );
  }
}
