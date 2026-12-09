import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:fekra/database/app_database.dart';
import 'package:fekra/features/ai_router/services/command_execution_router.dart';

/// مكان ومادة من عندنا ممنوعين: «العيادة»، «مادة دراسية»، «موعد كشف طبي وعيادة».
/// لو مقلش مكان، المكان يبقى null والشاشة تقول «مش محدد».
void main() {
  late AppDatabase db;
  late CommandExecutionRouter router;
  setUp(() {
    db = AppDatabase.forTesting(NativeDatabase.memory());
    router = CommandExecutionRouter(
        supabase: SupabaseClient('https://example.supabase.co', 'anon-key'), db: db);
  });
  tearDown(() async => db.close());

  test('«دكتور أسنان» من غير مكان: مفيش «عيادة الأسنان» ولا «العيادة»', () async {
    final r = await router.parseInput(
        text: 'تسجيل ميعاد دكتور أسنان الساعة 12:05', localOnly: true);
    final e = r.events.single;
    expect(e.instructorOrPlace, isNull);
    expect(e.title, 'موعد دكتور أسنان');
    expect(e.title, isNot(contains('كشف طبي')));
  });

  test('«الدكتور محمود»: الاسم هو الأستاذ، ومفيش مكان مخترع', () async {
    final r = await router.parseInput(
        text: 'الدكتور محمود الساعه بالظبط 11:49', localOnly: true);
    final e = r.events.single;
    expect(e.title, contains('محمود'));
    expect(e.instructorOrPlace, 'الدكتور محمود');
  });

  test('«موعد» لوحدها: مفيش كشف طبي ولا عيادة', () async {
    final r = await router.parseInput(text: 'عندي موعد بكرة الساعة 5', localOnly: true);
    final e = r.events.single;
    expect(e.title, 'موعد');
    expect(e.instructorOrPlace, isNull);
  });

  test('حصة من غير مادة: «مادة دراسية» مش بتتكتب', () async {
    final r = await router.parseInput(text: 'حصة بكرة الساعة 4', localOnly: true);
    final e = r.events.single;
    expect(e.subjectName, isNull);
    expect(e.title, isNot(contains('مادة دراسية')));
  });

  test('حصة كيمياء: المادة اللي قالها بتفضل', () async {
    final r = await router.parseInput(text: 'حصة كيمياء بكرة الساعة 4', localOnly: true);
    final e = r.events.single;
    expect(e.subjectName, 'كيمياء');
    expect(e.title, contains('كيمياء'));
  });
}
