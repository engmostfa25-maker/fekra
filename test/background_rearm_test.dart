// التسليح في الخلفية: القواعد اللي لازم تفضل ثابتة.
import 'package:fekra/features/notifications/background_rearm.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('التكرار مش أقل من حد WorkManager ومش أطول من يوم', () {
    // WorkManager بيرفض أي مهمة دورية أقل من ١٥ دقيقة.
    expect(kRearmFrequency.inMinutes, greaterThanOrEqualTo(15));
    // وأكتر من يوم بيخلّي الفجوة كبيرة لو الجهاز كان مقفول.
    expect(kRearmFrequency.inHours, lessThanOrEqualTo(24));
  });

  test('أسماء المهمة ثابتة (بتتخزن عند النظام)', () {
    expect(kRearmTask, 'fekra.rearm_reminders');
    expect(kRearmUniqueName, 'fekra-rearm-reminders');
  });

  test('التسجيل على منصة غير أندرويد مابيعملش حاجة ومابيرميش', () async {
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    await expectLater(registerBackgroundRearm(), completes);
    debugDefaultTargetPlatformOverride = null;
  });

  test('المهمة بترجّع نتيجة ومابتوقعش لو الإضافات مش موجودة', () async {
    // في التست مفيش إشعارات ولا قاعدة بيانات، فالمتوقع إنها تفشل بهدوء
    // وبترجّع false (WorkManager بيعيد المحاولة بعد كده).
    final ok = await runRearmTask();
    expect(ok, isA<bool>());
  });
}
