import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:fekra/database/app_database.dart';
import 'package:fekra/features/ai_router/services/command_execution_router.dart';

/// الجملة اللي قالها بالظبط: «الدكتور محمود الساعه بالظبط 11:49».
/// الحالة القديمة: الوقت ضاع، واتحسب now + ساعتين (11:48 بالليل -> 1:48 ص)،
/// والاسم اترمي والعنوان بقى «موعد كشف طبي وعيادة».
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
    expect(e.startTime.hour, 23);
    expect(e.startTime.minute, 49);
    expect(e.title, contains('محمود'));
    expect(e.timeNeedsConfirm, isFalse);
  });

  test('كلمات حشو تانية بين الساعة والرقم', () async {
    for (final filler in ['بالظبط', 'كمان', 'حوالي', 'تقريباً', 'بالتحديد']) {
      final r = await router.parseInput(
          text: 'الدكتور محمود الساعه $filler 11:49', localOnly: true);
      expect(r.events.single.startTime.hour, 23, reason: filler);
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

  test('المواعيد القديمة زي ما هي', () async {
    final r = await router.parseInput(
        text: 'عندي موعد دكتور بكرة الساعة 10', localOnly: true);
    final e = r.events.single;
    expect(e.startTime.hour, 22);
    expect(e.timeNeedsConfirm, isFalse);
  });
}
