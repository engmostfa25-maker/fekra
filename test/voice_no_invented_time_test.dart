import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:fekra/database/app_database.dart';
import 'package:fekra/features/ai_router/services/command_execution_router.dart';

/// قاعدة واحدة: لو المستخدم مقلش الوقت، مفيش وقت يتحسب مكانه.
/// قبل كده: «الدكتور محمود» كانت بتبقى now + ساعتين، و«بكرة» من غير ساعة
/// كانت 18:00 ثابتة، والاتنين بيتحفظوا كأنه قالهم.
void main() {
  late AppDatabase db;
  late CommandExecutionRouter router;
  setUp(() {
    db = AppDatabase.forTesting(NativeDatabase.memory());
    router = CommandExecutionRouter(
        supabase: SupabaseClient('https://example.supabase.co', 'anon-key'), db: db);
  });
  tearDown(() async => db.close());

  test('مفيش وقت خالص: يتساب للمستخدم', () async {
    final r = await router.parseInput(text: 'الدكتور محمود', localOnly: true);
    final e = r.events.single;
    expect(e.timeNeedsConfirm, isTrue);
    expect(e.title, contains('محمود'));
  });

  test('«بكرة» من غير ساعة: اليوم محفوظ والوقت بيتساب', () async {
    final r = await router.parseInput(text: 'الدكتور محمود بكرة', localOnly: true);
    final e = r.events.single;
    expect(e.timeNeedsConfirm, isTrue);
    final tomorrow = DateTime.now().add(const Duration(days: 1));
    expect(e.startTime.day, tomorrow.day);
  });

  test('حصة من غير وقت: يتساب للمستخدم', () async {
    final r = await router.parseInput(text: 'حصه كيمياء', localOnly: true);
    expect(r.events.single.timeNeedsConfirm, isTrue);
  });

  test('وقت الصلاة اللي قاله مش اختراع', () async {
    final r = await router.parseInput(text: 'الدكتور محمود بعد العصر', localOnly: true);
    final e = r.events.single;
    expect(e.timeNeedsConfirm, isFalse);
    expect(e.startTime.hour, 15);
  });

  test('الساعة اللي قالها زي ما هي، ومتعلّمة كتخمين لو مفيش ص/م', () async {
    final r = await router.parseInput(
        text: 'عندي موعد دكتور بكرة الساعة 10', localOnly: true);
    final e = r.events.single;
    // ص/م قراءة بيأكدها هو في شاشة المراجعة، فالمهم إن الساعة متعلّمة
    // كتخمين ومش متقدّمة كأنها حقيقة.
    expect(e.startTime.hour % 12, 10);
    expect(e.timeNeedsConfirm, isTrue);
    // ولو قال «الصبح» بتبقى مؤكدة من غير أي تخمين.
    final r2 = await router.parseInput(
        text: 'عندي موعد دكتور بكرة الساعة 10 الصبح', localOnly: true);
    expect(r2.events.single.timeNeedsConfirm, isFalse);
    expect(r2.events.single.startTime.hour, 10);
  });
}
