import 'package:fekra/features/ai_router/services/utterance_classifier.dart';
import 'package:fekra/models/fekra_models.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('تصنيف كلامه هو', () {
    test('«عندي دكتور الساعة 8» = صحة', () {
      expect(classifyUtterance('عندي دكتور الساعة 8'), UtteranceKind.medical);
    });
    test('«عندي شغل الساعة 12» = عمل', () {
      expect(classifyUtterance('عندي شغل الساعة 12'), UtteranceKind.work);
    });
    test('«عندي لعب كورة» = رفاهية', () {
      expect(classifyUtterance('عندي لعب كورة'), UtteranceKind.leisure);
    });
  });

  group('تصنيفات تانية', () {
    test('مذاكرة = دراسة', () {
      expect(classifyUtterance('مذاكرة كيمياء بكرة'), UtteranceKind.study);
    });
    test('محاضرة = دراسة', () {
      expect(classifyUtterance('عندي محاضرة الساعة 10'), UtteranceKind.study);
    });
    test('جيم = رفاهية', () {
      expect(classifyUtterance('الجيم الساعة 6'), UtteranceKind.leisure);
    });
    test('سوبر ماركت = مصلحة', () {
      expect(classifyUtterance('مشوار السوبر ماركت'), UtteranceKind.personal);
    });
    test('كلام مالهوش كلمة معروفة = شخصي', () {
      expect(classifyUtterance('حاجة كده'), UtteranceKind.personal);
    });
  });

  group('الحسم والتصحيح المحلي', () {
    test('دكتور + كورة: الصحة بتكسب', () {
      expect(classifyUtterance('دكتور وبعدها كورة'), UtteranceKind.medical);
    });
    test('الموديل قال رفاهية والتطبيق شايف دكتور: التطبيق يصحح', () {
      expect(
        classifyUtterance('عندي دكتور الساعة 8', modelHint: UtteranceKind.leisure),
        UtteranceKind.medical,
      );
    });
    test('النص غامض والموديل قال عمل: ناخد كلام الموديل', () {
      expect(
        classifyUtterance('حاجة كده', modelHint: UtteranceKind.work),
        UtteranceKind.work,
      );
    });
  });

  group('التفصيل', () {
    test('دكتور: نوع + وقت', () {
      final p = decomposeUtterance('عندي دكتور الساعة 8');
      expect(p.kind, UtteranceKind.medical);
      expect(p.timePhrase, contains('8'));
    });
    test('شغل: نوع + وقت', () {
      final p = decomposeUtterance('عندي شغل الساعة 12');
      expect(p.kind, UtteranceKind.work);
      expect(p.timePhrase, contains('12'));
    });
    test('مذاكرة مع صاحبي في المكتبة بكرة', () {
      final p = decomposeUtterance('مذاكرة مع صاحبي في المكتبة بكرة');
      expect(p.kind, UtteranceKind.study);
      expect(p.people, isNotNull);
      expect(p.timePhrase, isNotNull);
    });
  });

  group('نوع الحدث اللي بيتحفظ', () {
    test('دكتور -> medical (قبل كده كان appointment = عمل)', () {
      expect(eventTypeForStored('appointment', title: 'موعد دكتور أسنان'),
          EventType.medical);
    });
    test('كورة -> leisure (قبل كده كان personal)', () {
      expect(eventTypeForStored('general', title: 'موعد تمرين ورياضة'),
          EventType.leisure);
    });
    test('شغل -> work', () {
      expect(eventTypeForStored('appointment', title: 'اجتماع عمل'),
          EventType.work);
    });
    test('محاضرة -> skill (دراسة)', () {
      expect(eventTypeForStored('class_lesson', title: 'محاضرة فيزياء'),
          EventType.skill);
    });
    test('التصنيف الجديد المحفوظ بيترجع زي ما هو', () {
      expect(eventTypeForStored('medical', title: 'أي حاجة'), EventType.medical);
      expect(eventTypeForStored('leisure', title: 'أي حاجة'), EventType.leisure);
    });
  });

  group('normalizeArabic', () {
    test('ألف وهمزة وتاء مربوطة', () {
      expect(normalizeArabic('إجتماع'), 'اجتماع');
      expect(normalizeArabic('مذاكرة'), 'مذاكره');
    });
  });
}
