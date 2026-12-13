// فصل النية قبل أي مسار فلوس: سؤال مش أمر، وأمر مش سؤال.
import 'package:fekra/features/ai_companion/services/chat_intent.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('اللي قاله على ٢٨٢ اتقرا صح', () {
    expect(classifyChatIntent('بتاعه ايه ال 20 الف جنيه اللي عند محمود منصور'),
        ChatIntent.question);
    expect(classifyChatIntent('وعايز اسجل 5000 جنيه'), ChatIntent.command);
    expect(classifyChatIntent('حساب محمود منصور'), ChatIntent.smallTalk);
    expect(classifyChatIntent('ايهاب على اللي هي فلوس قد ايه'), ChatIntent.question);
  });

  test('أسئلة المتابعة', () {
    for (final q in [
      'صرفت كام النهارده',
      'مصروفي الشهر ده قد ايه',
      'عندي كام بكرة',
      'مين مديونلي',
      'الرصيد فاضل كام',
      'حساب محمود كام',
    ]) {
      expect(classifyChatIntent(q), ChatIntent.question, reason: q);
    }
  });

  test('أوامر التسجيل لسه أوامر', () {
    for (final c in [
      'سجل 5000 جنيه',
      'صرفت 200 جنيه بنزين',
      'دفعت 150 كهربا',
      'ضيف مصروف 30',
      'احجزلي دكتور بكرة',
      'فكرني بحقنة بكرة الساعة 9',
      'استلفت من كريم 500',
    ]) {
      expect(classifyChatIntent(c), ChatIntent.command, reason: c);
    }
  });

  test('كلام عادي', () {
    for (final t in ['ازيك', 'تعبان شوية', 'الدنيا حر النهارده']) {
      expect(classifyChatIntent(t), ChatIntent.smallTalk, reason: t);
    }
  });
}
