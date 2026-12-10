import 'package:drivo_core/drivo_core.dart';
import 'package:test/test.dart';

void main() {
  group('Money (VND)', () {
    test('định dạng chuẩn Việt Nam với số dương, 0 và số âm', () {
      expect(Money.zero.format(), '0 đ');
      expect(const Money.vnd(900000).format(), '900.000 đ');
      expect(const Money.vnd(2970000).format(withSpace: false), '2.970.000đ');
      expect(const Money.vnd(-324000).format(), '-324.000 đ');
      expect(
        const Money.vnd(1250000).format(includeSymbol: false),
        '1.250.000',
      );
    });

    test('định dạng rút gọn cho Map Pin', () {
      expect(const Money.vnd(850000).formatCompact(), '850K');
      expect(const Money.vnd(1500000).formatCompact(), '1,5Tr');
      expect(const Money.vnd(2000000).formatCompact(), '2Tr');
    });

    test('hỗ trợ cộng, trừ, nhân bằng số nguyên chính xác', () {
      const daily = Money.vnd(900000);
      const insurance = Money.vnd(270000);
      final total = daily.multiply(3) + insurance;

      expect(total, const Money.vnd(2970000));
      expect((total - insurance).amount, 2700000);
    });
  });

  group('Result & AppFailure', () {
    test('xử lý nhánh thành công và thất bại rõ ràng', () {
      const Result<int> ok = Success<int>(42);
      const Result<int> err = FailureResult<int>(
        ValidationFailure(message: 'Ngày nhận xe không hợp lệ'),
      );

      expect(ok.isSuccess, isTrue);
      expect(
        ok.map((v) => v * 2).when(success: (v) => v, failure: (_) => -1),
        84,
      );
      expect(
        err.when(success: (_) => '', failure: (f) => f.message),
        'Ngày nhận xe không hợp lệ',
      );
    });
  });

  group('AppEnvironment', () {
    test('parse chuỗi môi trường và mặc định về dev', () {
      expect(AppEnvironment.parse('prod'), AppEnvironment.prod);
      expect(AppEnvironment.parse('STG'), AppEnvironment.staging);
      expect(AppEnvironment.parse('unknown'), AppEnvironment.dev);
    });
  });
}
