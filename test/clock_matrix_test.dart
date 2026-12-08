import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:fekra/database/app_database.dart';
import 'package:fekra/features/ai_router/services/command_execution_router.dart';

String two(int v) => v.toString().padLeft(2, '0');

void main() {
  late AppDatabase db;
  late CommandExecutionRouter router;
  setUp(() {
    db = AppDatabase.forTesting(NativeDatabase.memory());
    router = CommandExecutionRouter(
        supabase: SupabaseClient('https://example.supabase.co', 'anon-key'), db: db);
  });
  tearDown(() async => db.close());

  final failures = <String>[];

  Future<void> show(String label, String text, {int? expectHour, int? expectMinute}) async {
    final r = await router.parseInput(text: text, localOnly: true);
    if (r.events.isEmpty) {
      print('MATRIX | $label | $text | NO EVENT');
      if (expectHour != null) failures.add('$text -> NO EVENT (expected ${two(expectHour)}:${two(expectMinute!)})');
      return;
    }
    final e = r.events.first;
    print('MATRIX | $label | $text | ${two(e.startTime.hour)}:${two(e.startTime.minute)} '
        '| dur=${e.durationMinutes} | confirm=${e.timeNeedsConfirm}');
    if (expectHour != null && (e.startTime.hour != expectHour || e.startTime.minute != expectMinute)) {
      failures.add('$text -> ${two(e.startTime.hour)}:${two(e.startTime.minute)} '
          '(expected ${two(expectHour)}:${two(expectMinute!)})');
    }
  }

  test('matrix: every hour, with and without الساعة, with بالظبط', () async {
    for (var h = 0; h < 24; h++) {
      for (final m in [5, 30]) {
        final clock = '${two(h)}:${two(m)}';
        final exact = (h >= 13 || h == 0);
        // 13:00..23:59 و 00:xx: 24 ساعة، لازم تخرج زي ما اتكتبت.
        await show('bare', 'تسجيل ميعاد دكتور أسنان الساعة $clock',
            expectHour: exact ? h : null, expectMinute: exact ? m : null);
        await show('no-ساعة', 'تسجيل ميعاد دكتور أسنان $clock',
            expectHour: exact ? h : null, expectMinute: exact ? m : null);
        await show('بالظبط', 'تسجيل ميعاد دكتور أسنان الساعة $clock بالظبط',
            expectHour: exact ? h : null, expectMinute: exact ? m : null);
      }
    }
    print('MATRIX-FAILURES | ${failures.length}');
    for (final f in failures) {
      print('MATRIX-FAIL | $f');
    }
    expect(failures, isEmpty);
  });

  test('matrix: 12 and the meridiem words', () async {
    await show('12:05 الصبح', 'تسجيل ميعاد دكتور أسنان الساعة 12:05 الصبح', expectHour: 0, expectMinute: 5);
    await show('12:05 بعد الضهر', 'تسجيل ميعاد دكتور أسنان الساعة 12:05 بعد الضهر', expectHour: 12, expectMinute: 5);
    await show('12:05 بالليل', 'تسجيل ميعاد دكتور أسنان الساعة 12:05 بالليل', expectHour: 0, expectMinute: 5);
    await show('12:30 الصبح', 'تسجيل ميعاد دكتور أسنان الساعة 12:30 الصبح', expectHour: 0, expectMinute: 30);
    await show('12:30 بالليل', 'تسجيل ميعاد دكتور أسنان الساعة 12:30 بالليل', expectHour: 0, expectMinute: 30);
    await show('12:45 الصبح', 'تسجيل ميعاد دكتور أسنان الساعة 12:45 الصبح', expectHour: 0, expectMinute: 45);
    await show('11:59 بالليل', 'تسجيل ميعاد دكتور أسنان الساعة 11:59 بالليل', expectHour: 23, expectMinute: 59);
    await show('00:05', 'تسجيل ميعاد دكتور أسنان الساعة 00:05', expectHour: 0, expectMinute: 5);
    await show('00:05 الصبح', 'تسجيل ميعاد دكتور أسنان الساعة 00:05 الصبح', expectHour: 0, expectMinute: 5);
    await show('9:00 الصبح', 'تسجيل ميعاد دكتور أسنان الساعة 9:00 الصبح', expectHour: 9, expectMinute: 0);
    await show('9:00 بالليل', 'تسجيل ميعاد دكتور أسنان الساعة 9:00 بالليل', expectHour: 21, expectMinute: 0);
    await show('12:05 bare', 'تسجيل ميعاد دكتور أسنان الساعة 12:05');
    print('MATRIX-FAILURES-2 | ${failures.length}');
    for (final f in failures) {
      print('MATRIX-FAIL | $f');
    }
    expect(failures, isEmpty);
  });
}
