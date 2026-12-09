import 'package:fekra/features/ai_router/widgets/voice_text_capture_sheet.dart';
import 'package:fekra/screens/person_ledger_screen.dart';
import 'package:flutter_test/flutter_test.dart';

/// أربع إصلاحات من مراجعة الكود: مصروف من غير مبلغ، وكلام الرصيد الافتتاحي.
/// الفيض (overflow) في الشاشات الضيقة بيتغطى في people_ledger_narrow_test.dart.
void main() {
  group('#13 مصروف من غير مبلغ بيسأل عن المبلغ', () {
    test('«سجلت مصروف» من غير رقم = سؤال عن المبلغ', () {
      expect(looksLikeExpenseWithoutAmount('سجلت مصروف'), isTrue);
      expect(looksLikeExpenseWithoutAmount('صرفت على الأكل'), isTrue);
      expect(looksLikeExpenseWithoutAmount('دفعت فاتورة النت'), isTrue);
    });

    test('لو المبلغ في الكلام مش بنسأل، بنكمل عادي', () {
      expect(looksLikeExpenseWithoutAmount('صرفت 250 على الأكل'), isFalse);
      // أرقام عربية كمان
      expect(looksLikeExpenseWithoutAmount('دفعت ٢٥٠ جنيه'), isFalse);
    });

    test('كلام مش عن مصروف مايتسألش عن مبلغ', () {
      expect(looksLikeExpenseWithoutAmount('عندي حصة كيمياء بكرة'), isFalse);
      expect(looksLikeExpenseWithoutAmount(''), isFalse);
    });
  });

  group('#17 الرصيد الافتتاحي مايدّعيش إنه مرحّل', () {
    test('شخص مضاف جديد: الرقم بس من غير كلمة «مرحّل»', () {
      final label = openingBalanceLabel(20000, 'ج.م');
      expect(label, 'رصيد افتتاحي: 20000 ج.م (ليك عنده)');
      expect(label.contains('مرحّل'), isFalse);
      expect(label.contains('النسخة القديمة'), isFalse);
    });

    test('اللي عليه فلوس بيتكتب بالعكس', () {
      expect(openingBalanceLabel(-350, 'ج.م'), 'رصيد افتتاحي: 350 ج.م (عليك ليه)');
    });
  });
}
