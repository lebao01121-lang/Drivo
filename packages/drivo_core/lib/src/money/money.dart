/// Giá trị tiền tệ VNĐ dùng số nguyên (`int`) để tránh sai số dấu phẩy động.
final class Money implements Comparable<Money> {
  const Money.vnd(this.amount) : currency = 'VND';

  static const Money zero = Money.vnd(0);

  /// Số tiền tính theo đơn vị đồng Việt Nam (có thể âm cho số dư đối soát/khấu trừ).
  final int amount;
  final String currency;

  bool get isZero => amount == 0;
  bool get isNegative => amount < 0;

  Money operator +(Money other) => Money.vnd(amount + other.amount);
  Money operator -(Money other) => Money.vnd(amount - other.amount);
  Money operator -() => Money.vnd(-amount);
  Money multiply(int factor) => Money.vnd(amount * factor);

  /// Định dạng chuẩn Việt Nam bằng dấu chấm phân tách hàng nghìn.
  /// Ví dụ: `900000` -> `900.000 đ` (hoặc `900.000đ` khi `withSpace: false`).
  String format({bool includeSymbol = true, bool withSpace = true}) {
    final negative = amount < 0;
    final digits = amount.abs().toString();
    final buffer = StringBuffer();

    if (negative) {
      buffer.write('-');
    }

    for (var i = 0; i < digits.length; i++) {
      final remaining = digits.length - i;
      if (i > 0 && remaining % 3 == 0) {
        buffer.write('.');
      }
      buffer.write(digits[i]);
    }

    if (includeSymbol) {
      buffer.write(withSpace ? ' đ' : 'đ');
    }
    return buffer.toString();
  }

  /// Định dạng rút gọn cho Map Pin giá (ví dụ `900000` -> `900K`, `1500000` -> `1,5Tr`).
  String formatCompact() {
    final abs = amount.abs();
    final sign = amount < 0 ? '-' : '';
    if (abs >= 1000000) {
      final millions = abs / 1000000;
      final formatted = millions % 1 == 0
          ? millions.toInt().toString()
          : millions.toStringAsFixed(1).replaceAll('.', ',');
      return '$sign${formatted}Tr';
    }
    if (abs >= 1000) {
      return '$sign${(abs / 1000).round()}K';
    }
    return '$sign$absđ';
  }

  @override
  int compareTo(Money other) => amount.compareTo(other.amount);

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is Money && amount == other.amount && currency == other.currency;

  @override
  int get hashCode => Object.hash(amount, currency);

  @override
  String toString() => format();
}
