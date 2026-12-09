// مواعيد الأكل بتيجي من إيه: بيتأكد إن كل وقت متحسوب من مدخل حقيقي،
// وإن المدخل الناقص بيتقال مش بيتخترع.
import 'package:fekra/features/meals/meal_time_planner.dart';
import 'package:fekra/models/fekra_models.dart';
import 'package:flutter_test/flutter_test.dart';

const _profile = UserProfile(
  fullName: 'مصطفى ابو الدهب',
  profession: 'مبرمج',
  currency: 'ج.م',
  monthlySalary: 12000,
  salaryDay: 1,
  workDays: ['الأحد', 'الإثنين', 'الثلاثاء', 'الأربعاء', 'الخميس', 'السبت'],
  workStartHour: 0,
  workEndHour: 22,
  targetSkill: 'Flutter',
);

final _day = DateTime(2026, 12, 9);

void main() {
  test('إعداداته الحقيقية: موجز 7:00 ص + تنبيه ليل 9:00 م', () {
    final plan = planMealTimes(
      profile: _profile,
      settings: AppSettings(lastSyncTime: _day, nightlyCheckIn: true, nightlyHour: 21),
      transactions: const [],
      day: _day,
      now: _day,
    );
    for (final s in plan.slots) {
      // ignore: avoid_print
      print('${s.name} ${s.start.hour}:${s.start.minute.toString().padLeft(2, '0')} — ${s.reason} [${s.source}]');
    }
    // ignore: avoid_print
    print('known: ${plan.knownInputs}\nmissing: ${plan.missingInputs}');

    expect(plan.slots.map((s) => s.name).toList(),
        ['فطار', 'سناك', 'غدا', 'سناك', 'عشا']);
    final f = plan.slots.first;
    expect(f.startMinute, 7 * 60 + 30);
    expect(f.reason, contains('موجزك الصباحي'));
    final d = plan.slots.last;
    expect(d.startMinute, 20 * 60 + 30);
    expect(d.reason, contains('تنبيه الليل'));
    expect(plan.missingInputs.join(' '), contains('ساعات الشغل'));
  });

  test('شغل متظبط 9-5: الفطار والغدا مربوطين بالشغل', () {
    final plan = planMealTimes(
      profile: const UserProfile(
        fullName: 'مصطفى',
        profession: 'مبرمج',
        monthlySalary: 12000,
        salaryDay: 1,
        workDays: ['الأحد', 'الإثنين', 'الثلاثاء'],
        workStartHour: 9,
        workEndHour: 17,
        targetSkill: 'Flutter',
      ),
      settings: AppSettings(
        lastSyncTime: _day,
        nightlyCheckIn: true,
        nightlyHour: 22,
        quietHoursEnabled: true,
        quietStartHour: 23,
        quietEndHour: 7,
      ),
      transactions: const [],
      day: _day,
      now: _day,
    );
    for (final s in plan.slots) {
      // ignore: avoid_print
      print('${s.name} ${s.start.hour}:${s.start.minute.toString().padLeft(2, '0')} — ${s.reason} [${s.source}]');
    }
    expect(plan.slots.first.startMinute, 7 * 60 + 30); // بعد آخر ساعات الهدوء
    expect(plan.slots.first.reason, contains('ما تصحى'));
    expect(plan.slots[2].startMinute, 13 * 60);
    expect(plan.slots[2].reason, contains('نص يوم شغلك'));
    expect(plan.knownInputs.join(' '), contains('ساعات الشغل'));
  });

  test('تأجيل ربع ساعة بيحرّك الوجبة نفسها', () {
    final plan = planMealTimes(
      profile: _profile,
      settings: AppSettings(lastSyncTime: _day, nightlyCheckIn: true, nightlyHour: 21),
      transactions: const [],
      day: _day,
      now: _day,
    );
    final lunch = plan.slots[2];
    final moved = postponeMeal(lunch, const Duration(minutes: 15));
    // ignore: avoid_print
    print('${lunch.name}: ${lunch.start} -> ${moved.start} (${moved.reason})');
    expect(moved.start, lunch.start.add(const Duration(minutes: 15)));
    expect(moved.end.difference(moved.start), lunch.end.difference(lunch.start));
    expect(moved.source, 'postponed');
  });

  test('مفيش أي مدخل: بيقول إنه افتراض مش بيسكت', () {
    final plan = planMealTimes(
      profile: const UserProfile(
        fullName: 'مصطفى',
        profession: 'مبرمج',
        monthlySalary: 12000,
        salaryDay: 1,
        workDays: [],
        workStartHour: 0,
        workEndHour: 0,
        targetSkill: 'Flutter',
      ),
      settings: AppSettings(
        lastSyncTime: _day,
        dailyBriefEnabled: false,
        nightlyCheckIn: false,
        quietHoursEnabled: false,
      ),
      transactions: const [],
      day: _day,
      now: _day,
    );
    for (final s in plan.slots) {
      // ignore: avoid_print
      print('${s.name} — ${s.reason} [${s.source}]');
    }
    expect(plan.slots.first.source, 'assumption');
    expect(plan.slots.last.source, 'assumption');
    expect(plan.missingInputs.length, greaterThanOrEqualTo(2));
  });
}
