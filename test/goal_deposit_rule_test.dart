import 'package:fekra/features/goals/goal_deposit_rule.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('إيداع أكبر من المتاح بيترفض برسالة فيها الرقمين', () {
    final msg = goalDepositError(amount: 10000, available: 1000, currency: 'جنيه');
    expect(msg, isNotNull);
    expect(msg, contains('1000'));
    expect(msg, contains('10000'));
  });

  test('إيداع في حدود المتاح بيعدي', () {
    expect(goalDepositError(amount: 1000, available: 1000, currency: 'جنيه'), isNull);
    expect(goalDepositError(amount: 100, available: 3400, currency: 'جنيه'), isNull);
  });

  test('متاح بالسالب: الرسالة بتقول صفر مش رقم سالب', () {
    final msg = goalDepositError(amount: 500, available: -2000, currency: 'جنيه');
    expect(msg, isNotNull);
    expect(msg, isNot(contains('-')));
    expect(msg, contains('0'));
  });

  test('مبلغ صفر أو أقل بيترفض', () {
    expect(goalDepositError(amount: 0, available: 500, currency: 'جنيه'), isNotNull);
    expect(goalDepositError(amount: -50, available: 500, currency: 'جنيه'), isNotNull);
  });
}
