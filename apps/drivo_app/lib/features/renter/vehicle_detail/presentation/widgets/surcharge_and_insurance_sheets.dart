import 'package:drivo_design_system/drivo_design_system.dart';
import 'package:material_ui/material_ui.dart';

import '../../domain/vehicle_detail_entities.dart';

/// BottomSheet **BR-03**: Bảng trần phụ phí phát sinh đọc động từ `PricingQuote.surchargeCaps`.
Future<void> showSurchargeCapsSheet(
  BuildContext context, {
  required PricingQuote quote,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: DrivoDetailTokens.surfaceWhite,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
    ),
    builder: (sheetContext) {
      return SafeArea(
        top: false,
        child: DraggableScrollableSheet(
          initialChildSize: 0.72,
          minChildSize: 0.45,
          maxChildSize: 0.9,
          expand: false,
          builder: (context, scrollController) {
            return Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  const _DetailSheetHandle(),
                  const SizedBox(height: 12),
                  const Text(
                    'Bảng trần phụ phí minh bạch (BR-03)',
                    key: Key('surcharge_caps_sheet_title'),
                    style: TextStyle(
                      fontSize: 16.5,
                      fontWeight: FontWeight.w800,
                      color: DrivoDetailTokens.deepNavy,
                    ),
                  ),
                  const SizedBox(height: 4),
                  const Text(
                    'Phụ phí phát sinh (nếu có) luôn bị giới hạn bởi mức trần công khai và đối chiếu bằng biên bản nghiệm thu điện tử 16+ điểm.',
                    style: TextStyle(
                      fontSize: 12.2,
                      color: DrivoDetailTokens.mutedGray,
                      height: 1.4,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Expanded(
                    child: ListView.separated(
                      controller: scrollController,
                      itemCount: quote.surchargeCaps.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 8),
                      itemBuilder: (context, index) {
                        final rule = quote.surchargeCaps[index];
                        return Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: DrivoDetailTokens.chipSurface,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: DrivoDetailTokens.cardBorder,
                            ),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: <Widget>[
                              Text(
                                rule.title,
                                style: const TextStyle(
                                  fontSize: 13.2,
                                  fontWeight: FontWeight.w700,
                                  color: DrivoDetailTokens.deepNavy,
                                ),
                              ),
                              const SizedBox(height: 5),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 3,
                                ),
                                decoration: BoxDecoration(
                                  color: DrivoDetailTokens.emeraldSoftBg,
                                  borderRadius: BorderRadius.circular(8),
                                  border: Border.all(
                                    color: DrivoDetailTokens.emeraldSoftBorder,
                                  ),
                                ),
                                child: Text(
                                  rule.capValueLabel,
                                  style: const TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w700,
                                    color: DrivoDetailTokens.emeraldDark,
                                  ),
                                ),
                              ),
                              const SizedBox(height: 6),
                              Text(
                                rule.detailNote,
                                style: const TextStyle(
                                  fontSize: 12,
                                  color: DrivoDetailTokens.bodySlate,
                                  height: 1.38,
                                ),
                              ),
                            ],
                          ),
                        );
                      },
                    ),
                  ),
                  const SizedBox(height: 12),
                  FilledButton(
                    key: const Key('surcharge_caps_close_btn'),
                    onPressed: () => Navigator.of(sheetContext).pop(),
                    style: FilledButton.styleFrom(
                      backgroundColor: DrivoDetailTokens.deepNavy,
                      foregroundColor: DrivoDetailTokens.surfaceWhite,
                      minimumSize: const Size(0, 46),
                      shape: const StadiumBorder(),
                    ),
                    child: const Text('Đã hiểu bảng trần phụ phí'),
                  ),
                ],
              ),
            );
          },
        ),
      );
    },
  );
}

/// BottomSheet **BR-04**: Điều khoản Bảo hiểm vật chất MIC theo chuyến & Danh mục loại trừ bắt buộc.
Future<void> showInsuranceExclusionsSheet(
  BuildContext context, {
  required PricingQuote quote,
}) {
  final deductibleStr = quote.insuranceDeductibleCap.format();
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: DrivoDetailTokens.surfaceWhite,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
    ),
    builder: (sheetContext) {
      return SafeArea(
        top: false,
        child: DraggableScrollableSheet(
          initialChildSize: 0.72,
          minChildSize: 0.45,
          maxChildSize: 0.9,
          expand: false,
          builder: (context, scrollController) {
            return Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  const _DetailSheetHandle(),
                  const SizedBox(height: 12),
                  const Text(
                    'Bảo hiểm vật chất MIC & Loại trừ (BR-04)',
                    key: Key('insurance_exclusions_sheet_title'),
                    style: TextStyle(
                      fontSize: 16.5,
                      fontWeight: FontWeight.w800,
                      color: DrivoDetailTokens.deepNavy,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Container(
                    key: const Key('insurance_deductible_callout'),
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: DrivoDetailTokens.warningAmberBg,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: DrivoDetailTokens.warningAmberBorder,
                      ),
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        const Icon(
                          Icons.verified_user_outlined,
                          size: 18,
                          color: DrivoDetailTokens.warningAmberText,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'Mức khấu trừ tối đa $deductibleStr/vụ chỉ áp dụng với sự kiện được doanh nghiệp bảo hiểm MIC chấp nhận bồi thường; trường hợp thuộc danh mục loại trừ, khách thuê bồi thường theo hợp đồng.',
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: DrivoDetailTokens.warningAmberText,
                              height: 1.4,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  Expanded(
                    child: ListView.separated(
                      controller: scrollController,
                      itemCount: quote.insuranceExclusions.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 8),
                      itemBuilder: (context, index) {
                        final item = quote.insuranceExclusions[index];
                        return Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: DrivoDetailTokens.chipSurface,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: DrivoDetailTokens.cardBorder,
                            ),
                          ),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: <Widget>[
                              const Padding(
                                padding: EdgeInsets.only(top: 1),
                                child: Icon(
                                  Icons.shield_outlined,
                                  size: 17,
                                  color: DrivoDetailTokens.electricTealDark,
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: <Widget>[
                                    Text(
                                      item.title,
                                      style: const TextStyle(
                                        fontSize: 13,
                                        fontWeight: FontWeight.w700,
                                        color: DrivoDetailTokens.deepNavy,
                                      ),
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      item.description,
                                      style: const TextStyle(
                                        fontSize: 12,
                                        color: DrivoDetailTokens.bodySlate,
                                        height: 1.38,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        );
                      },
                    ),
                  ),
                  const SizedBox(height: 12),
                  FilledButton(
                    key: const Key('insurance_exclusions_close_btn'),
                    onPressed: () => Navigator.of(sheetContext).pop(),
                    style: FilledButton.styleFrom(
                      backgroundColor: DrivoDetailTokens.electricTealDark,
                      foregroundColor: DrivoDetailTokens.surfaceWhite,
                      minimumSize: const Size(0, 46),
                      shape: const StadiumBorder(),
                    ),
                    child: const Text('Đã hiểu điều khoản bảo hiểm'),
                  ),
                ],
              ),
            );
          },
        ),
      );
    },
  );
}

class _DetailSheetHandle extends StatelessWidget {
  const _DetailSheetHandle();

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Container(
        width: 40,
        height: 4,
        decoration: BoxDecoration(
          color: DrivoDetailTokens.outlineBorder,
          borderRadius: BorderRadius.circular(2),
        ),
      ),
    );
  }
}
