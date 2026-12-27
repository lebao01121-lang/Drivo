import 'package:drivo_design_system/drivo_design_system.dart';
import 'package:material_ui/material_ui.dart';

import '../../domain/vehicle_detail_entities.dart';

/// BottomSheet **BR-09**: Chat có cấu trúc trước đặt cọc với bộ câu hỏi nhanh & tự động ẩn SĐT.
Future<void> showStructuredChatSheet(
  BuildContext context, {
  required VehicleDetail detail,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: DrivoDetailTokens.surfaceWhite,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
    ),
    builder: (sheetContext) => _StructuredChatSheetContent(detail: detail),
  );
}

class _StructuredChatSheetContent extends StatefulWidget {
  const _StructuredChatSheetContent({required this.detail});

  final VehicleDetail detail;

  @override
  State<_StructuredChatSheetContent> createState() =>
      _StructuredChatSheetContentState();
}

class _StructuredChatSheetContentState
    extends State<_StructuredChatSheetContent> {
  final List<({bool isRenter, String text})> _messages =
      <({bool isRenter, String text})>[];

  @override
  void initState() {
    super.initState();
    _messages.add((
      isRenter: false,
      text:
          'Xin chào! Tôi là ${widget.detail.owner.displayName}. Bạn chọn câu hỏi nhanh bên dưới để trao đổi về ${widget.detail.displayName} nhé.',
    ));
  }

  void _sendPrompt(String prompt) {
    setState(() {
      _messages.add((isRenter: true, text: prompt));
      _messages.add((
        isRenter: false,
        text:
            'Xe ${widget.detail.vehicleCode} sẵn sàng theo lịch hiển thị. Mọi bước nhận xe & thanh toán qua TGTT được bảo vệ bởi Drivo.',
      ));
    });
  }

  @override
  Widget build(BuildContext context) {
    final prompts = widget.detail.owner.quickChatPrompts;

    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 18),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: DrivoDetailTokens.outlineBorder,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 12),
            Row(
              children: <Widget>[
                const Icon(
                  Icons.chat_bubble_outline_rounded,
                  size: 20,
                  color: DrivoDetailTokens.electricTealDark,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Nhắn tin Chủ xe: ${widget.detail.owner.displayName}',
                    key: const Key('structured_chat_sheet_title'),
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                      color: DrivoDetailTokens.deepNavy,
                    ),
                  ),
                ),
                IconButton(
                  key: const Key('structured_chat_close_btn'),
                  onPressed: () => Navigator.of(context).pop(),
                  icon: const Icon(
                    Icons.close_rounded,
                    size: 20,
                    color: DrivoDetailTokens.mutedGray,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Container(
              key: const Key('structured_chat_br09_banner'),
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: DrivoDetailTokens.warningAmberBg,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: DrivoDetailTokens.warningAmberBorder),
              ),
              child: const Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Icon(
                    Icons.privacy_tip_outlined,
                    size: 16,
                    color: DrivoDetailTokens.warningAmberText,
                  ),
                  SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Tuân thủ BR-09: Số điện thoại và thông tin liên hệ ngoài sàn được ẩn tự động trước khi đặt giữ chỗ nhằm bảo vệ quyền lợi bảo hiểm & đặt cọc TGTT.',
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w600,
                        color: DrivoDetailTokens.warningAmberText,
                        height: 1.35,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 190),
              child: ListView.separated(
                shrinkWrap: true,
                itemCount: _messages.length,
                separatorBuilder: (_, _) => const SizedBox(height: 8),
                itemBuilder: (context, index) {
                  final msg = _messages[index];
                  return Align(
                    alignment: msg.isRenter
                        ? Alignment.centerRight
                        : Alignment.centerLeft,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 9,
                      ),
                      decoration: BoxDecoration(
                        color: msg.isRenter
                            ? DrivoDetailTokens.electricTealDark
                            : DrivoDetailTokens.chipSurface,
                        borderRadius: BorderRadius.circular(12),
                        border: msg.isRenter
                            ? null
                            : Border.all(color: DrivoDetailTokens.cardBorder),
                      ),
                      child: Text(
                        msg.text,
                        style: TextStyle(
                          fontSize: 12.2,
                          color: msg.isRenter
                              ? DrivoDetailTokens.surfaceWhite
                              : DrivoDetailTokens.bodyDark,
                          height: 1.35,
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
            const SizedBox(height: 12),
            const Text(
              'Câu hỏi nhanh có cấu trúc:',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: DrivoDetailTokens.deepNavy,
              ),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: <Widget>[
                for (var i = 0; i < prompts.length; i++)
                  ActionChip(
                    key: Key('structured_chat_prompt_$i'),
                    label: Text(
                      prompts[i],
                      style: const TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w600,
                        color: DrivoDetailTokens.deepNavy,
                      ),
                    ),
                    backgroundColor: DrivoDetailTokens.chipSurface,
                    side: const BorderSide(color: DrivoDetailTokens.cardBorder),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                    onPressed: () => _sendPrompt(prompts[i]),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// Dialog **BR-09**: Kết nối gọi điện qua Tổng đài Số ảo, giữ ẩn SĐT thật của cả Khách thuê & Chủ xe.
Future<void> showVirtualCallDialog(
  BuildContext context, {
  required VehicleDetail detail,
}) {
  return showDialog<void>(
    context: context,
    builder: (dialogContext) {
      return AlertDialog(
        backgroundColor: DrivoDetailTokens.surfaceWhite,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        title: const Row(
          children: <Widget>[
            Icon(
              Icons.phone_in_talk_rounded,
              size: 20,
              color: DrivoDetailTokens.electricTealDark,
            ),
            SizedBox(width: 8),
            Expanded(
              child: Text(
                'Gọi qua Tổng đài Số ảo (BR-09)',
                key: Key('virtual_call_dialog_title'),
                style: TextStyle(
                  fontSize: 15.5,
                  fontWeight: FontWeight.w800,
                  color: DrivoDetailTokens.deepNavy,
                ),
              ),
            ),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                color: DrivoDetailTokens.emeraldSoftBg,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: DrivoDetailTokens.emeraldSoftBorder),
              ),
              child: Text(
                detail.owner.virtualHotlineLabel,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w800,
                  color: DrivoDetailTokens.emeraldDark,
                ),
              ),
            ),
            const SizedBox(height: 10),
            Text(
              'Số điện thoại thật của bạn và chủ xe ${detail.owner.displayName} được ẩn qua tổng đài định tuyến nội bộ của Drivo nhằm bảo vệ quyền riêng tư và chống giao dịch ngoài nền tảng (BR-09).',
              key: const Key('virtual_call_privacy_note'),
              style: const TextStyle(
                fontSize: 12.2,
                color: DrivoDetailTokens.bodySlate,
                height: 1.4,
              ),
            ),
          ],
        ),
        actions: <Widget>[
          TextButton(
            key: const Key('virtual_call_close_btn'),
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text('Đóng'),
          ),
          FilledButton.icon(
            key: const Key('virtual_call_connect_btn'),
            onPressed: () {
              Navigator.of(dialogContext).pop();
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text(
                    'Đang kết nối tổng đài số ảo ${detail.owner.virtualHotlineLabel}...',
                  ),
                ),
              );
            },
            style: FilledButton.styleFrom(
              backgroundColor: DrivoDetailTokens.electricTealDark,
              foregroundColor: DrivoDetailTokens.surfaceWhite,
              shape: const StadiumBorder(),
            ),
            icon: const Icon(Icons.call_rounded, size: 16),
            label: const Text('Gọi số ảo'),
          ),
        ],
      );
    },
  );
}
