import 'package:fekra/features/agenda/agenda_expander.dart';
import 'package:fekra/features/agenda/recurrence.dart';
import 'package:fekra/features/meals/meal_entries.dart';
import 'package:fekra/features/meals/meal_migration.dart';
import 'package:fekra/models/fekra_models.dart';
import 'package:fekra/providers/fekra_provider.dart';
import 'package:flutter_test/flutter_test.dart';

UserProfile _profile({int start = 12, int end = 22}) => UserProfile(
      fullName: 'مصطفي',
      profession: 'مبرمج',
      monthlySalary: 12000,
      salaryDay: 1,
      workDays: const ['السبت', 'الأحد', 'الإثنين', 'الثلاثاء', 'الأربعاء'],
      workStartHour: start,
      workEndHour: end,
      targetSkill: 'Flutter',
    );

FekraEvent _series({
  required String id,
  required String rule,
  required DateTime start,
  String title = 'دكتور',
}) =>
    FekraEvent(
      id: id,
      title: title,
      type: EventType.medical,
      startTime: start,
      endTime: start.add(const Duration(hours: 1)),
      recurrenceRule: rule,
    );

void main() {
  group('قاعدة التكرار', () {
    test('كل يوم من يوم البداية، ومش قبلها', () {
      final r = Recurrence.daily();
      final start = DateTime(2026, 12, 10, 8);
      expect(r.occursOn(start, DateTime(2026, 12, 9)), isFalse);
      expect(r.occursOn(start, DateTime(2026, 12, 10)), isTrue);
      expect(r.occursOn(start, DateTime(2027, 3, 1)), isTrue);
    });

    test('أسبوعي على أيام مختارة', () {
      final r = Recurrence.weekly({DateTime.saturday, DateTime.monday});
      final start = DateTime(2026, 12, 10);
      expect(r.occursOn(start, DateTime(2026, 12, 12)), isTrue); // سبت
      expect(r.occursOn(start, DateTime(2026, 12, 14)), isTrue); // اثنين
      expect(r.occursOn(start, DateTime(2026, 12, 15)), isFalse); // ثلاثاء
    });

    test('شهري يوم 15 بييجي 15 الشهر اللي بعده', () {
      final r = Recurrence.monthly(15);
      final start = DateTime(2026, 12, 15, 18);
      expect(r.occursOn(start, DateTime(2027, 1, 15)), isTrue);
      expect(r.occursOn(start, DateTime(2027, 1, 16)), isFalse);
      expect(r.occursOn(start, DateTime(2027, 2, 15)), isTrue);
    });

    test('يوم 31 في شهر أقصر بيتحول لآخر يوم فيه', () {
      final r = Recurrence.monthly(31);
      final start = DateTime(2027, 1, 31);
      expect(r.occursOn(start, DateTime(2027, 2, 28)), isTrue);
      expect(r.occursOn(start, DateTime(2027, 4, 30)), isTrue);
    });

    test('القاعدة بتتحفظ وبترجع زي ما هي', () {
      for (final r in [
        Recurrence.daily(),
        Recurrence.weekly({1, 4}),
        Recurrence.monthly(15),
      ]) {
        final back = Recurrence.parse(r.toRule());
        expect(back.kind, r.kind);
        expect(back.toRule(), r.toRule());
      }
      expect(Recurrence.parse('حاجة غريبة').repeats, isFalse);
      expect(Recurrence.parse(null).repeats, isFalse);
    });
  });

  group('توسيع السلاسل', () {
    test('السلسلة بتتولد لكل يوم من غير ما تتخزن', () {
      final start = DateTime(2026, 12, 15, 18);
      final events = [_series(id: 'doctor', rule: 'MONTHLY:15', start: start)];
      final jan = expandStoredForDay(events, DateTime(2027, 1, 15));
      expect(jan.length, 1);
      expect(jan.first.id, occurrenceId('doctor', DateTime(2027, 1, 15)));
      expect(jan.first.startTime, DateTime(2027, 1, 15, 18));
      expect(expandStoredForDay(events, DateTime(2027, 1, 16)), isEmpty);
      // المخزّن لسه صف واحد بس.
      expect(events.length, 1);
    });

    test('استثناء بيستبدل نسخة يومه بس', () {
      final start = DateTime(2026, 12, 15, 18);
      final moved = FekraEvent(
        id: exceptionRowId('doctor', DateTime(2027, 1, 15)),
        title: 'دكتور',
        type: EventType.medical,
        startTime: DateTime(2027, 1, 15, 20),
        endTime: DateTime(2027, 1, 15, 21),
        seriesId: 'doctor',
        occurrenceDate: DateTime(2027, 1, 15),
      );
      final events = [
        _series(id: 'doctor', rule: 'MONTHLY:15', start: start),
        moved,
      ];
      final jan = expandStoredForDay(events, DateTime(2027, 1, 15));
      expect(jan.single.startTime, DateTime(2027, 1, 15, 20));
      final feb = expandStoredForDay(events, DateTime(2027, 2, 15));
      expect(feb.single.startTime, DateTime(2027, 2, 15, 18));
    });

    test('استثناء «اتشالت» بيخفي النسخة', () {
      final events = [
        _series(
            id: 'doctor', rule: 'DAILY', start: DateTime(2026, 12, 15, 18)),
        FekraEvent(
          id: exceptionRowId('doctor', DateTime(2026, 12, 16)),
          title: 'دكتور',
          type: EventType.medical,
          startTime: DateTime(2026, 12, 16, 18),
          endTime: DateTime(2026, 12, 16, 19),
          seriesId: 'doctor',
          occurrenceDate: DateTime(2026, 12, 16),
          isSkipped: true,
        ),
      ];
      expect(expandStoredForDay(events, DateTime(2026, 12, 16)), isEmpty);
      expect(expandStoredForDay(events, DateTime(2026, 12, 17)).length, 1);
    });
  });

  group('الأكل كنسخ مولدة', () {
    test('كل يوم في الأسبوع عنده وجبات، من غير أي ميعاد محفوظ', () {
      final settings = AppSettings(
        lastSyncTime: DateTime(2026, 12, 10),
        mealsEnabled: true,
      );
      final meals = mealEntriesBetween(
        profile: _profile(),
        settings: settings,
        transactions: const [],
        from: DateTime(2026, 12, 12),
        to: DateTime(2026, 12, 18),
        now: DateTime(2026, 12, 12, 9),
      );
      expect(meals, isNotEmpty);
      final days = meals.map((e) => dayKey(e.startTime)).toSet();
      expect(days.length, 7);
      for (final e in meals) {
        expect(e.source, EventSource.meal);
        expect(e.id.startsWith('meal-'), isTrue);
      }
    });

    test('تعديل وجبة يوم واحد ميأثرش على باقي الأيام', () {
      final settings = AppSettings(
        lastSyncTime: DateTime(2026, 12, 10),
        mealsEnabled: true,
        mealDayOverrides: {
          mealOverrideKey('lunch', DateTime(2026, 12, 13)): 16 * 60,
        },
      );
      final day13 = mealEntriesFor(
        profile: _profile(),
        settings: settings,
        transactions: const [],
        day: DateTime(2026, 12, 13),
        now: DateTime(2026, 12, 13, 9),
      );
      final day14 = mealEntriesFor(
        profile: _profile(),
        settings: settings,
        transactions: const [],
        day: DateTime(2026, 12, 14),
        now: DateTime(2026, 12, 14, 9),
      );
      final lunch13 = day13.firstWhere((e) => e.id.startsWith('meal-lunch-'));
      final lunch14 = day14.firstWhere((e) => e.id.startsWith('meal-lunch-'));
      expect(lunch13.startTime.hour, 16);
      expect(lunch14.startTime.hour, isNot(16));
    });
  });

  group('ترحيل الوجبات القديمة', () {
    test('النسخة اللي زي الخطة بتتشال، واللي اتعدلت بتتحفظ كاستثناء', () {
      final settings = AppSettings(
        lastSyncTime: DateTime(2026, 12, 10),
        mealsEnabled: true,
      );
      final derived = mealEntriesFor(
        profile: _profile(),
        settings: settings,
        transactions: const [],
        day: DateTime(2026, 12, 10),
        now: DateTime(2026, 12, 10, 9),
      );
      expect(derived, isNotEmpty);
      // القديم كان بيتحفظ كمواعيد عادية (source = user)، مش مولّد.
      FekraEvent legacy(FekraEvent d, {Duration shift = Duration.zero}) =>
          FekraEvent(
            id: d.id,
            title: d.title,
            type: EventType.personal,
            startTime: d.startTime.add(shift),
            endTime: d.endTime.add(shift),
          );
      final untouched = legacy(derived.first);
      final edited =
          legacy(derived.last, shift: const Duration(hours: 2));
      final result = migrateStoredMeals(
        events: [untouched, edited, _series(
            id: 'doctor', rule: 'MONTHLY:15', start: DateTime(2026, 12, 15))],
        profile: _profile(),
        settings: settings,
        transactions: const [],
      );
      expect(result.report.droppedUntouched, 1);
      expect(result.report.keptAsException, 1);
      expect(result.events.length, 1); // الميعاد بس؛ استثناء الوجبة بقى في الإعدادات
      expect(result.overrides.length, 1);
      expect(lastMealMigrationReport?.droppedUntouched, 1);
    });
  });

  group('الاستثناءات بتعدي التخزين والسحابة', () {
    test('سلسلة + نسخة متحركة بيفضلوا صح بعد encode/decode', () {
      final provider = FekraNotifier();
      final start = DateTime(2026, 12, 15, 18);
      final state = FekraState(
        profile: _profile(),
        settings: AppSettings(lastSyncTime: DateTime(2026, 12, 10)),
        vault: const EmergencyVaultConfig(),
        events: [
          _series(id: 'doctor', rule: 'MONTHLY:15', start: start),
          FekraEvent(
            id: exceptionRowId('doctor', DateTime(2027, 1, 15)),
            title: 'دكتور',
            type: EventType.medical,
            startTime: DateTime(2027, 1, 15, 20),
            endTime: DateTime(2027, 1, 15, 21),
            seriesId: 'doctor',
            occurrenceDate: DateTime(2027, 1, 15),
          ),
        ],
      );

      final encoded = provider.debugEncodeState(state);
      final decoded = provider.debugDecodeState(encoded);

      final jan = decoded.eventsOn(DateTime(2027, 1, 15));
      final doctorJan = jan.where((e) => e.title == 'دكتور').toList();
      expect(doctorJan.single.startTime, DateTime(2027, 1, 15, 20));

      final feb = decoded.eventsOn(DateTime(2027, 2, 15));
      final doctorFeb = feb.where((e) => e.title == 'دكتور').toList();
      expect(doctorFeb.single.startTime, DateTime(2027, 2, 15, 18));
    });

    test('وقت الشغل بيظهر كل يوم شغل، والوجبات معاه', () {
      final state = FekraState(
        profile: _profile(start: 12, end: 22),
        settings: AppSettings(
            lastSyncTime: DateTime(2026, 12, 10), mealsEnabled: true),
        vault: const EmergencyVaultConfig(),
        clock: () => DateTime(2026, 12, 12, 9),
      );
      final saturday = state.eventsOn(DateTime(2026, 12, 12)); // سبت
      final friday = state.eventsOn(DateTime(2026, 12, 18)); // جمعة
      expect(saturday.any((e) => e.source == EventSource.workHours), isTrue);
      expect(friday.any((e) => e.source == EventSource.workHours), isFalse);
      expect(saturday.any((e) => e.source == EventSource.meal), isTrue);
      expect(friday.any((e) => e.source == EventSource.meal), isTrue);
    });
  });
}
