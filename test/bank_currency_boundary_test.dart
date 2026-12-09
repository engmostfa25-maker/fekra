import 'package:fekra/features/wallet/services/bank_notification_service.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('جمعية is not a currency', () {
    expect(BankNotificationService.parse('تم دفع 500 جمعية الشهر'), isNull);
  });
  test('real currency forms still parse', () {
    expect(BankNotificationService.parse('تم خصم 99 جم')?.amount, 99);
    expect(BankNotificationService.parse('تم خصم 99 ج.م اشتراك')?.amount, 99);
    expect(BankNotificationService.parse('تم خصم 99 جنيه.')?.amount, 99);
    expect(BankNotificationService.parse('Purchase EGP 1,250.00 at X')?.amount, 1250);
    expect(BankNotificationService.parse('purchase 5 LEFT')?.amount, isNull);
  });
}
