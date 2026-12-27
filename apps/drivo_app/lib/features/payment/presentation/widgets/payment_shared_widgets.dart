import 'package:drivo_design_system/drivo_design_system.dart';
import 'package:material_ui/material_ui.dart';

/// Thanh tiêu đề trắng phẳng chuẩn hóa DRIVO cho cụm màn hình Thanh toán,
/// Hợp đồng điện tử, Bảo hiểm chuyến và Chính sách hủy chuyến.
PreferredSizeWidget buildDrivoPaymentAppBar({
  required String title,
  String? subtitle,
  Widget? trailingBadge,
}) {
  return AppBar(
    backgroundColor: DrivoCheckoutTokens.surfaceWhite,
    surfaceTintColor: Colors.transparent,
    foregroundColor: DrivoCheckoutTokens.deepNavy,
    elevation: 0,
    scrolledUnderElevation: 0,
    centerTitle: false,
    titleSpacing: 16,
    title: subtitle == null
        ? Text(
            title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 16.5,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.2,
              color: DrivoCheckoutTokens.deepNavy,
            ),
          )
        : Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Text(
                title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.2,
                  color: DrivoCheckoutTokens.deepNavy,
                  height: 1.15,
                ),
              ),
              Text(
                subtitle,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w500,
                  color: DrivoCheckoutTokens.mutedGray,
                  height: 1.2,
                ),
              ),
            ],
          ),
    actions: trailingBadge == null
        ? null
        : <Widget>[
            Padding(
              padding: const EdgeInsets.only(right: 12),
              child: Center(child: trailingBadge),
            ),
          ],
    bottom: const PreferredSize(
      preferredSize: Size.fromHeight(1),
      child: Divider(
        height: 1,
        thickness: 1,
        color: DrivoCheckoutTokens.cardBorder,
      ),
    ),
  );
}

/// Dòng hiển thị nhãn và giá trị tiền tệ VND rõ nét, chống tràn ngang trên `360dp`.
class PaymentAmountRow extends StatelessWidget {
  const PaymentAmountRow({
    required this.label,
    required this.value,
    this.bold = false,
    this.valueColor,
    this.labelColor,
    this.verticalPadding = 4.5,
    super.key,
  });

  final String label;
  final String value;
  final bool bold;
  final Color? valueColor;
  final Color? labelColor;
  final double verticalPadding;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.symmetric(vertical: verticalPadding),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Expanded(
            child: Text(
              label,
              style: TextStyle(
                fontSize: 13,
                fontWeight: bold ? FontWeight.w700 : FontWeight.w500,
                color:
                    labelColor ??
                    (bold
                        ? DrivoCheckoutTokens.deepNavy
                        : DrivoCheckoutTokens.bodySlate),
                height: 1.35,
              ),
            ),
          ),
          const SizedBox(width: 12),
          Text(
            value,
            textAlign: TextAlign.end,
            style: TextStyle(
              fontSize: bold ? 14 : 13.2,
              fontWeight: bold ? FontWeight.w800 : FontWeight.w700,
              color: valueColor ?? DrivoCheckoutTokens.deepNavy,
              height: 1.35,
            ),
          ),
        ],
      ),
    );
  }
}

/// Nhãn trạng thái dạng viên thuốc chuẩn thương hiệu DRIVO.
class PaymentStatusPill extends StatelessWidget {
  const PaymentStatusPill({
    required this.label,
    required this.backgroundColor,
    required this.borderColor,
    required this.foregroundColor,
    this.icon,
    this.textKey,
    super.key,
  });

  final String label;
  final Color backgroundColor;
  final Color borderColor;
  final Color foregroundColor;
  final IconData? icon;
  final Key? textKey;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: ShapeDecoration(
        color: backgroundColor,
        shape: StadiumBorder(side: BorderSide(color: borderColor)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          if (icon != null) ...<Widget>[
            Icon(icon, size: 14, color: foregroundColor),
            const SizedBox(width: 5),
          ],
          Flexible(
            child: Text(
              label,
              key: textKey,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w700,
                color: foregroundColor,
                letterSpacing: 0.15,
                height: 1.15,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Cụm chip xanh ngọc hiển thị danh sách Người lái được ủy quyền trên Hợp đồng
/// và Chứng nhận bảo hiểm chuyến, tự xuống dòng sạch trên màn hình hẹp `360dp`.
class PaymentDriverChipList extends StatelessWidget {
  const PaymentDriverChipList({required this.drivers, super.key});

  final List<String> drivers;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: <Widget>[
        for (final driver in drivers)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: BoxDecoration(
              color: DrivoCheckoutTokens.emeraldBadgeBg,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: DrivoCheckoutTokens.emeraldSoftBorder),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                const Padding(
                  padding: EdgeInsets.only(top: 1),
                  child: Icon(
                    Icons.verified_user_rounded,
                    size: 14,
                    color: DrivoCheckoutTokens.emeraldDark,
                  ),
                ),
                const SizedBox(width: 6),
                Flexible(
                  child: Text(
                    driver,
                    style: const TextStyle(
                      fontSize: 12.2,
                      fontWeight: FontWeight.w600,
                      color: DrivoCheckoutTokens.emeraldDark,
                      height: 1.3,
                    ),
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

/// Dòng thông tin có nhãn phụ và nội dung đậm trong hộp tóm tắt pháp lý.
class PaymentMetaInfoRow extends StatelessWidget {
  const PaymentMetaInfoRow({
    required this.icon,
    required this.label,
    required this.value,
    super.key,
  });

  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Padding(
            padding: const EdgeInsets.only(top: 2),
            child: Icon(icon, size: 15, color: DrivoCheckoutTokens.mutedGray),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Text(
                  label,
                  style: const TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w500,
                    color: DrivoCheckoutTokens.mutedGray,
                    height: 1.25,
                  ),
                ),
                const SizedBox(height: 1),
                Text(
                  value,
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: DrivoCheckoutTokens.deepNavy,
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

/// Định dạng mốc thời gian UTC thân thiện cho Hợp đồng & Chứng nhận Bảo hiểm.
String formatPaymentDateTimeUtc(DateTime utc) {
  final t = utc.toUtc();
  final hh = t.hour.toString().padLeft(2, '0');
  final mm = t.minute.toString().padLeft(2, '0');
  final dd = t.day.toString().padLeft(2, '0');
  final mo = t.month.toString().padLeft(2, '0');
  return '$hh:$mm · $dd/$mo/${t.year} (UTC)';
}
