// العادات كسجلات في الحساب: الدمج بين جهازين، والسلسلة بعد الدمج.
import 'package:fekra/features/ideas/habit_models.dart';
import 'package:fekra/features/ideas/ideas_logic.dart';
import 'package:fekra/features/sync/state_merge.dart';
import 'package:flutter_test/flutter_test.dart';

Map<String, dynamic> _snap({
  required List<String> days,
  String habitId = 'h1',
  String title = 'مشي نص ساعة',
}) =>
    {
      'profile': {'name': 'مصطفى'},
      'habits': [
        {'id': habitId, 'title': title}
      ],
      'habitDays': [
        for (final d in days)
          {'id': '$habitId|$d', 'habitId': habitId, 'day': d}
      ],
    };

void main() {
  test('جهازين: أيام الاتنين بتتجمع والسلسلة بتتحسب على المجموع', () {
    // الجهاز أ عمل ١٣ و١٤، والجهاز ب (بعد ما نزلت نسخة أ) عمل ١٥.
    final a = _snap(days: ['2026-12-13', '2026-12-14']);
    final b = _snap(days: ['2026-12-13', '2026-12-14', '2026-12-15']);
    final merged = mergeSnapshots(
      local: b,
      remote: a,
      base: a,
      localAt: DateTime(2026, 12, 15, 20),
      remoteAt: DateTime(2026, 12, 15, 9),
    );
    final habits = habitsFrom(
      HabitDef.listFromJson(merged['habits']),
      HabitDay.listFromJson(merged['habitDays']),
    );
    expect(habits, hasLength(1));
    expect(habits.single.done, hasLength(3));
    expect(habits.single.streakOn(DateTime(2026, 12, 15)), 3);
    expect(habits.single.rate(days: 7, now: DateTime(2026, 12, 15)),
        closeTo(3 / 7, 1e-9));
  });

  test('يوم اتشال على جهاز بيفضل مشال بعد الدمج', () {
    final base = _snap(days: ['2026-12-13', '2026-12-14']);
    // الجهاز ب شال يوم ١٤.
    final b = _snap(days: ['2026-12-13']);
    final merged = mergeSnapshots(
      local: b,
      remote: base,
      base: base,
      localAt: DateTime(2026, 12, 15, 20),
      remoteAt: DateTime(2026, 12, 15, 9),
    );
    final days = HabitDay.listFromJson(merged['habitDays']);
    expect(days.map((d) => d.id).toList(), ['h1|2026-12-13']);
    final deleted = merged['deleted'];
    expect(deleted.toString().contains('h1|2026-12-14'), isTrue,
        reason: 'المسح لازم يتسجل عشان ما يرجعش من الجهاز التاني');
  });

  test('يوم يتيم من عادة اتمسحت مش بيظهرش في الشاشة', () {
    final habits = habitsFrom(
      const [HabitDef(id: 'h1', title: 'مشي')],
      [
        HabitDay(habitId: 'h1', day: DateTime(2026, 12, 15)),
        HabitDay(habitId: 'h9', day: DateTime(2026, 12, 15)),
      ],
    );
    expect(habits, hasLength(1));
    expect(habits.single.done, hasLength(1));
  });

  test('حساب فيه عادات بس يعتبر فيه داتا ومش بيتلغى في أول مزامنة', () {
    expect(hasUserData(_snap(days: ['2026-12-15'])), isTrue);
  });

  test('الملخص بيمشي وييجي زي ما هو (عادات + أيام)', () {
    final snap = _snap(days: ['2026-12-14', '2026-12-15']);
    final defs = HabitDef.listFromJson(snap['habits']);
    final days = HabitDay.listFromJson(snap['habitDays']);
    final again = habitsFrom(
      HabitDef.listFromJson(defs.map((d) => d.toJson()).toList()),
      HabitDay.listFromJson(days.map((d) => d.toJson()).toList()),
    );
    expect(again.single.streakOn(DateTime(2026, 12, 15)), 2);
    expect(again.single.title, 'مشي نص ساعة');
  });
}
