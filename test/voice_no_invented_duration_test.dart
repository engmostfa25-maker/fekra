import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:fekra/database/app_database.dart';
import 'package:fekra/features/ai_router/models/parsed_command_models.dart';
import 'package:fekra/features/ai_router/services/command_execution_router.dart';

/// المدة اللي المستخدم مقلش عنها حاجة متتخترعش (45 دقيقة للدكتور، 60 للمذاكرة).
/// لو مقلش: durationMinutes = 0 و durationNeedsConfirm = true، والشاشة بتقول
/// «المدة: مش محددة» وتطلبها منه.
void main() {
  late AppDatabase db;
  late CommandExecutionRouter router;
  setUp(() {
    db = AppDatabase.forTesting(NativeDatabase.memory());
    router = CommandExecutionRouter(
        supabase: SupabaseClient('https://example.supabase.co', 'anon-key'), db: db);
  });
  tearDown(() async => db.close());

  Future<ParsedEventItem> one(String text) async {
    final r = await router.parseInput(text: text, localOnly: true);
    return r.events.single;
  }

  test('ميعاد من غير مدة: مش محددة، مش 45', () async {
    final e = await one('تسجيل ميعاد دكتور أسنان الساعة 12:05');
    expect(e.durationMinutes, 0);
    expect(e.durationNeedsConfirm, isTrue);
  });

  test('مذاكرة من غير مدة: مش محددة، مش 60', () async {
    final e = await one('مذاكرة فيزياء بكرة الساعة 6');
    expect(e.durationNeedsConfirm, isTrue);
    expect(e.durationMinutes, 0);
  });

  test('«ساعة» و«ساعتين» و«نص ساعة» اللي قالهم بنفسه', () async {
    expect((await one('مذاكرة ساعة')).durationMinutes, 60);
    expect((await one('مذاكرة ساعة')).durationNeedsConfirm, isFalse);
    expect((await one('حصة كيمياء ساعتين')).durationMinutes, 120);
    expect((await one('موعد دكتور نص ساعة')).durationMinutes, 30);
    expect((await one('مذاكرة ساعة ونص')).durationMinutes, 90);
  });

  test('«45 دقيقة» صريحة', () async {
    final e = await one('موعد دكتور الساعة 9 لمدة 45 دقيقة');
    expect(e.durationMinutes, 45);
    expect(e.durationNeedsConfirm, isFalse);
  });

  test('«الساعة 9» مش مدة ساعة', () async {
    final e = await one('موعد دكتور الساعة 9');
    expect(e.durationNeedsConfirm, isTrue);
  });

  test('رد الموديل من غير duration_minutes: مش محددة', () {
    final e = ParsedEventItem.fromJson({
      'title': 'موعد دكتور أسنان',
      'category': 'appointment',
      'start_time': '2026-12-09T12:05:00+02:00',
    });
    expect(e.durationMinutes, 0);
    expect(e.durationNeedsConfirm, isTrue);
  });

  test('رد الموديل بمدة: بتتحفظ زي ما هي', () {
    final e = ParsedEventItem.fromJson({
      'title': 'موعد دكتور أسنان',
      'category': 'appointment',
      'start_time': '2026-12-09T12:05:00+02:00',
      'duration_minutes': 30,
    });
    expect(e.durationMinutes, 30);
    expect(e.durationNeedsConfirm, isFalse);
  });
}
