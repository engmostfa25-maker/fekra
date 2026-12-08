import 'package:fekra/features/wallet/services/bank_notification_service.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('transfer with the amount between the words is an expense', () {
    final p = BankNotificationService.parse('تم تحويل 1,250.50 جنيه الى احمد علي');
    expect(p?.amount, 1250.5);
    expect(p?.isExpense, isTrue);
    expect(p?.counterparty, 'احمد علي');
  });
  test('incoming transfer stays income', () {
    final p = BankNotificationService.parse('تحويل من محمد 300 جنيه');
    expect(p?.isExpense, isFalse);
  });
  test('transfer both ways is still ambiguous', () {
    expect(BankNotificationService.parse('تحويل من محمد الى احمد 300 جنيه'), isNull);
  });
}
