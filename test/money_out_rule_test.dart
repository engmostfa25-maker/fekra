import 'package:fekra/core/money/money_out_rule.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('خصم أكبر من المتاح بيترفض والرسالة فيها الرقمين', () {
    final msg = moneyOutError(amount: 10000, available: 1000, currency: 'جنيه');
    expect(msg, isNotNull);
    expect(msg, contains('1000'));
    expect(msg, contains('10000'));
  });

  test('خصم في حدود المتاح بيعدي', () {
    expect(moneyOutError(amount: 1000, available: 1000, currency: 'جنيه'), isNull);
    expect(moneyOutError(amount: 200, available: 3400, currency: 'جنيه'), isNull);
  });

  test('المتاح السالب بيتعرض صفر مش رقم سالب', () {
    final msg = moneyOutError(amount: 100, available: -500, currency: 'جنيه');
    expect(msg, isNotNull);
    expect(msg, isNot(contains('-')));
  });

  test('صفر أو أقل بيترفض', () {
    expect(moneyOutError(amount: 0, available: 500, currency: 'جنيه'), isNotNull);
    expect(moneyOutError(amount: -1, available: 500, currency: 'جنيه'), isNotNull);
  });

  test('نص الرسالة بيتغير حسب نوع العملية', () {
    final msg = moneyOutError(
        amount: 5000, available: 500, currency: 'جنيه', what: 'تسدد قسط');
    expect(msg, contains('تسدد قسط'));
  });
}
