import 'package:fekra/features/wallet/services/bank_notification_service.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('BankNotificationService.parse', () {
    test('parses Arabic debit with جنيه', () {
      final p = BankNotificationService.parse(
          'تم خصم 250.50 جنيه من حسابك مقابل شراء من كارفور');
      expect(p, isNotNull);
      expect(p!.amount, 250.50);
      expect(p.isExpense, true);
    });

    test('parses Arabic credit', () {
      final p = BankNotificationService.parse('تم إيداع 5000 جنيه في حسابك');
      expect(p, isNotNull);
      expect(p!.isExpense, false);
      expect(p.amount, 5000);
    });

    test('parses English debit with EGP', () {
      final p = BankNotificationService.parse(
          'Your card was debited EGP 1,250.00 at Amazon');
      expect(p, isNotNull);
      expect(p!.amount, 1250.00);
      expect(p.isExpense, true);
    });

    test('parses ج.م abbreviation', () {
      final p = BankNotificationService.parse('سحب نقدي 800 ج.م من ATM');
      expect(p, isNotNull);
      expect(p!.isExpense, true);
    });

    test('extracts counterparty with من', () {
      final p = BankNotificationService.parse('تم خصم 100 جنيه تحويل إلى أحمد محمد');
      expect(p, isNotNull);
      expect(p!.counterparty.isNotEmpty, true);
    });

    test('rejects text without amount', () {
      expect(BankNotificationService.parse('عروض جديدة من البنك!'), isNull);
    });

    test('rejects amount without direction words', () {
      expect(BankNotificationService.parse('رصيدك الحالي 3000 جنيه'), isNull);
    });
  });
}
