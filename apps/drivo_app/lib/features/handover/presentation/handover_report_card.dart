import 'package:drivo_core/drivo_core.dart';
import 'package:drivo_design_system/drivo_design_system.dart';
import 'package:material_ui/material_ui.dart';

import '../domain/entities/handover_entities.dart';

/// Thẻ Biên bản Bàn giao 16+ điểm chuẩn xuất khẩu cho màn hình Check-in / Check-out
/// và bộ kiểm thử `alchemist` Golden Test (hỗ trợ `vi`/`en`, sáng/tối, cỡ chữ lớn).
class HandoverReportCard extends StatelessWidget {
  const HandoverReportCard({
    required this.bookingCode,
    required this.handoverType,
    required this.capturedPoints,
    required this.odoKm,
    required this.energyLabel,
    required this.sha256Preview,
    required this.serverTimestampLabel,
    required this.isMockedGps,
    this.requiredPoints = 16,
    this.totalSurcharge = Money.zero,
    this.depositRefundNow,
    this.fineHold30d,
    this.videoSha256Preview,
    this.localeCode = 'vi',
    super.key,
  });

  final String bookingCode;
  final HandoverType handoverType;
  final int capturedPoints;
  final int requiredPoints;
  final int odoKm;
  final String energyLabel;
  final String sha256Preview;
  final String serverTimestampLabel;
  final bool isMockedGps;
  final Money totalSurcharge;
  final Money? depositRefundNow;
  final Money? fineHold30d;
  final String? videoSha256Preview;
  final String localeCode;

  bool get _en => localeCode.toLowerCase() == 'en';

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final typeLabel = switch (handoverType) {
      HandoverType.checkIn => _en ? 'Check-in' : 'Nhận xe',
      HandoverType.checkOut => _en ? 'Check-out' : 'Trả xe',
    };

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        DrivoHandoverSummaryCard(
          bookingCode: bookingCode,
          handoverTypeLabel: typeLabel,
          capturedPoints: capturedPoints,
          requiredPoints: requiredPoints,
          odoKm: odoKm,
          energyLabel: energyLabel,
          sha256Preview: sha256Preview,
          serverTimestampLabel: serverTimestampLabel,
          isMockedGps: isMockedGps,
          totalSurcharge: totalSurcharge,
          depositRefundNow: depositRefundNow,
          localeCode: localeCode,
        ),
        if (fineHold30d != null || videoSha256Preview != null)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Card(
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 10,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    if (fineHold30d != null)
                      Text(
                        _en
                            ? '30-day traffic-fine deposit hold (PSP/TGTT): ${fineHold30d!.format(withSpace: false)}'
                            : 'Giữ lại đối soát phạt nguội (<=30 ngày tại TGTT): ${fineHold30d!.format(withSpace: false)}',
                        style: theme.textTheme.bodySmall,
                      ),
                    if (videoSha256Preview != null)
                      Text(
                        _en
                            ? 'Short walkaround video WORM SHA-256: $videoSha256Preview'
                            : 'Video 30–60s WORM SHA-256: $videoSha256Preview',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.primary,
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
