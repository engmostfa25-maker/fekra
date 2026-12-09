import 'package:fekra/features/wallet/services/bank_notification_service.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('Arabic-Indic digits are parsed', () {
    final p = BankNotificationService.parse('تم خصم ١٢٠٠ جنيه من حسابك');
    expect(p?.amount, 1200);
    expect(p?.isExpense, isTrue);
  });
  test('Arabic thousands and decimal separators', () {
    final p = BankNotificationService.parse('تم إيداع ١٬٢٥٠٫٥٠ جنيه');
    expect(p?.amount, 1250.5);
    expect(p?.isExpense, isFalse);
  });
  test('western digits unchanged', () {
    expect(BankNotificationService.parse('تم خصم 75 جنيه')?.amount, 75);
  });
}
