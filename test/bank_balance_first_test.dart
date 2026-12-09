import 'package:fekra/features/wallet/services/bank_notification_service.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('balance before the amount is not taken as the transaction', () {
    final p = BankNotificationService.parse('رصيدك الحالي 5,000 جنيه. تم خصم 150 جنيه');
    expect(p?.amount, 150);
    expect(p?.isExpense, isTrue);
  });
  test('balance after the amount still works', () {
    final p = BankNotificationService.parse('تم خصم 150 جنيه من حسابك. رصيدك الحالي 5,000 جنيه');
    expect(p?.amount, 150);
  });
  test('english balance first', () {
    final p = BankNotificationService.parse('Available balance EGP 5,000. Purchase EGP 150 at CARREFOUR');
    expect(p?.amount, 150);
  });
}
