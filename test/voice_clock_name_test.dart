import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:fekra/database/app_database.dart';
import 'package:fekra/features/ai_router/services/command_execution_router.dart';

/// الجملة اللي قالها بالظبط: «الدكتور محمود الساعه بالظبط 11:49».
/// الحالة القديمة: الوقت ضاع، واتحسب now + ساعتين (11:48 بالليل -> 1:48 ص)،
/// والاسم اترمي والعنوان بقى «موعد كشف طبي وعيادة».
/// أقرب فرصة جاية للساعة دي (نفس قاعدة القارئ): الصبح النهاردة، بالليل
/// النهاردة، ولا بكرة الصبح. عشان الاختبار ميعلقش على ساعة تشغيله.
DateTime nearestFuture(int h, int m) {
  final now = DateTime.now();
  final am = DateTime(now.year, now.month, now.day, h, m);
  if (am.isAfter(now)) return am;
  final pm = am.add(const Duration(hours: 12));
  if (pm.isAfter(now)) return pm;
  return am.add(const Duration(days: 1));
}

void main() {
  late AppDatabase db;
  late CommandExecutionRouter router;
  setUp(() {
    db = AppDatabase.forTesting(NativeDatabase.memory());
    router = CommandExecutionRouter(
        supabase: SupabaseClient('https://example.supabase.co', 'anon-key'), db: db);
  });
  tearDown(() async => db.close());

  test('جملته بالظبط: 11:49 بالليل واسمه في العنوان', () async {
    final r = await router.parseInput(
        text: 'الدكتور محمود الساعه بالظبط 11:49', localOnly: true);
    final e = r.events.single;
    final expected = nearestFuture(11, 49);
    expect(e.startTime.hour, expected.hour);
    expect(e.startTime.minute, 49);
    expect(e.title, contains('محمود'));
    // مفيش «الصبح» ولا «بالليل» في جملته، فالوقت متعلّم كتخمين يتغيّر بلمسة.
    expect(e.timeNeedsConfirm, isTrue);
  });

  test('كلمات حشو تانية بين الساعة والرقم', () async {
    for (final filler in ['بالظبط', 'كمان', 'حوالي', 'تقريباً', 'بالتحديد']) {
      final r = await router.parseInput(
          text: 'الدكتور محمود الساعه $filler 11:49', localOnly: true);
      final expected = nearestFuture(11, 49);
      expect(r.events.single.startTime.hour, expected.hour, reason: filler);
      expect(r.events.single.startTime.minute, 49, reason: filler);
    }
  });

  test('«الساعة» من غير رقم: الوقت بيتساب للمستخدم يختاره', () async {
    final r = await router.parseInput(
        text: 'الدكتور محمود الساعه بالظبط', localOnly: true);
    final e = r.events.single;
    expect(e.timeNeedsConfirm, isTrue);
    expect(e.title, contains('محمود'));
  });

  test('«يوم 9» مش ساعة', () async {
    final r = await router.parseInput(
        text: 'الدكتور محمود الساعة الجاية يوم 9', localOnly: true);
    expect(r.events.single.timeNeedsConfirm, isTrue);
  });

  test('«بكرة الساعة 10» من غير ص/م: الساعة زي ما هي ومتعلّمة كتخمين', () async {
    final r = await router.parseInput(
        text: 'عندي موعد دكتور بكرة الساعة 10', localOnly: true);
    final e = r.events.single;
    // «بكرة» بتحدد اليوم، والساعة من غير «الصبح» بتتعلّم كتخمين عشان تظهر
    // بالبرتقالي في شاشة المراجعة. ص/م نفسه قراءة بيأكدها هو، فمش بنثبّتها
    // هنا: ١٠ الصبح و١٠ بالليل الاتنين مقبولين طول ما هي متعلّمة.
    expect(e.startTime.hour % 12, 10);
    expect(e.timeNeedsConfirm, isTrue);
  });
}
