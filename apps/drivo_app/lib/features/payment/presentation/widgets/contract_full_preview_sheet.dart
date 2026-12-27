import 'package:drivo_design_system/drivo_design_system.dart';
import 'package:material_ui/material_ui.dart';

import '../../domain/entities/payment_entities.dart';
import 'payment_shared_widgets.dart';

/// BottomSheet xem bản đầy đủ Hợp đồng thuê xe tự lái điện tử (CA — Luật GDĐT 2023).
Future<void> showFullContractPreviewSheet(
  BuildContext context, {
  required ElectronicContractEntity contract,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: DrivoCheckoutTokens.surfaceWhite,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
    ),
    builder: (sheetContext) {
      return SafeArea(
        top: false,
        child: DraggableScrollableSheet(
          initialChildSize: 0.82,
          minChildSize: 0.5,
          maxChildSize: 0.94,
          expand: false,
          builder: (context, scrollController) {
            return Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  Center(
                    child: Container(
                      width: 40,
                      height: 4,
                      decoration: BoxDecoration(
                        color: DrivoCheckoutTokens.outlineBorder,
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: <Widget>[
                      DrivoOfficialSealArtwork(
                        size: 42,
                        accentColor: contract.isFullySigned
                            ? DrivoCheckoutTokens.emeraldGreen
                            : DrivoCheckoutTokens.electricTeal,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            const Text(
                              'Bản đầy đủ Hợp đồng điện tử (CA)',
                              key: Key('contract_full_preview_title'),
                              style: TextStyle(
                                fontSize: 15.5,
                                fontWeight: FontWeight.w800,
                                color: DrivoCheckoutTokens.deepNavy,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              'Số HĐ: ${contract.contractNumber} · ${contract.caProviderName}',
                              style: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w500,
                                color: DrivoCheckoutTokens.bodySlate,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  const Divider(
                    height: 1,
                    color: DrivoCheckoutTokens.cardBorder,
                  ),
                  const SizedBox(height: 12),
                  Expanded(
                    child: ListView(
                      controller: scrollController,
                      children: <Widget>[
                        Container(
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            color: DrivoCheckoutTokens.surfaceMuted,
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(
                              color: DrivoCheckoutTokens.cardBorder,
                            ),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: <Widget>[
                              const Text(
                                'I. THÔNG TIN CÁC BÊN & PHƯƠNG TIỆN',
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: 0.4,
                                  color: DrivoCheckoutTokens.electricTealDark,
                                ),
                              ),
                              const SizedBox(height: 8),
                              PaymentMetaInfoRow(
                                icon: Icons.directions_car_outlined,
                                label: 'Phương tiện giao thuê',
                                value:
                                    '${contract.vehicleTitle} (${contract.licensePlateMasked})',
                              ),
                              PaymentMetaInfoRow(
                                icon: Icons.person_outline_rounded,
                                label: 'Bên cho thuê (Chủ xe)',
                                value: contract.ownerName,
                              ),
                              PaymentMetaInfoRow(
                                icon: Icons.badge_outlined,
                                label: 'Bên thuê (Khách thuê)',
                                value: contract.renterName,
                              ),
                              PaymentMetaInfoRow(
                                icon: Icons.schedule_rounded,
                                label: 'Thời gian thuê theo hợp đồng',
                                value:
                                    '${formatPaymentDateTimeUtc(contract.startAtUtc)}\n→ ${formatPaymentDateTimeUtc(contract.endAtUtc)}',
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 12),
                        Container(
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            color: DrivoCheckoutTokens.surfaceWhite,
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(
                              color: DrivoCheckoutTokens.cardBorder,
                            ),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: <Widget>[
                              const Text(
                                'II. GIÁ TRỊ HỢP ĐỒNG & BẢO ĐẢM TGTT',
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: 0.4,
                                  color: DrivoCheckoutTokens.electricTealDark,
                                ),
                              ),
                              const SizedBox(height: 8),
                              PaymentAmountRow(
                                label: 'Tổng tiền thuê chuyến',
                                value: contract.totalRental.format(),
                                bold: true,
                              ),
                              PaymentAmountRow(
                                label: 'Cọc bảo đảm tại đối tác TGTT',
                                value: contract.securityDeposit.format(),
                              ),
                              PaymentAmountRow(
                                label:
                                    'Khoản giữ đối soát phạt nguội (tối đa ${contract.fineHoldDays} ngày)',
                                value: contract.fineHold30d.format(),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 12),
                        Container(
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            color: DrivoCheckoutTokens.surfaceWhite,
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(
                              color: DrivoCheckoutTokens.cardBorder,
                            ),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: <Widget>[
                              Text(
                                'III. NGƯỜI LÁI ĐƯỢC ỦY QUYỀN (${contract.authorizedDrivers.length})',
                                style: const TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: 0.4,
                                  color: DrivoCheckoutTokens.electricTealDark,
                                ),
                              ),
                              const SizedBox(height: 8),
                              PaymentDriverChipList(
                                drivers: contract.authorizedDrivers,
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 12),
                        Container(
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            color: DrivoCheckoutTokens.surfaceWhite,
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(
                              color: DrivoCheckoutTokens.cardBorder,
                            ),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: <Widget>[
                              const Text(
                                'IV. ĐIỀU KHOẢN TRỌNG YẾU (LUẬT GDĐT 2023)',
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: 0.4,
                                  color: DrivoCheckoutTokens.electricTealDark,
                                ),
                              ),
                              const SizedBox(height: 10),
                              for (
                                int i = 0;
                                i < contract.clausesSummaryVi.length;
                                i++
                              )
                                Padding(
                                  padding: const EdgeInsets.only(bottom: 10),
                                  child: Row(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: <Widget>[
                                      Container(
                                        width: 22,
                                        height: 22,
                                        decoration: const BoxDecoration(
                                          color: DrivoCheckoutTokens.iceTintBg,
                                          shape: BoxShape.circle,
                                        ),
                                        alignment: Alignment.center,
                                        child: Text(
                                          '${i + 1}',
                                          style: const TextStyle(
                                            fontSize: 11,
                                            fontWeight: FontWeight.w800,
                                            color: DrivoCheckoutTokens
                                                .electricTealDark,
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 10),
                                      Expanded(
                                        child: Text(
                                          contract.clausesSummaryVi[i],
                                          style: const TextStyle(
                                            fontSize: 12.5,
                                            color: DrivoCheckoutTokens.bodyDark,
                                            height: 1.4,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                            ],
                          ),
                        ),
                        if (contract.caDocumentSha256 != null) ...<Widget>[
                          const SizedBox(height: 12),
                          DrivoTrustNoticeBanner(
                            tone: DrivoNoticeTone.emerald,
                            title: 'Chứng thực băm SHA-256 CA',
                            message: contract.caDocumentSha256!,
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  FilledButton(
                    key: const Key('contract_full_preview_close_button'),
                    onPressed: () => Navigator.of(sheetContext).pop(),
                    style: FilledButton.styleFrom(
                      backgroundColor: DrivoCheckoutTokens.deepNavy,
                      foregroundColor: DrivoCheckoutTokens.surfaceWhite,
                      elevation: 0,
                      minimumSize: const Size(0, 48),
                      shape: const StadiumBorder(),
                      textStyle: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    child: const Text('Đóng bản xem đầy đủ'),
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
