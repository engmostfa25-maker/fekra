// وقت الشغل كبلوك خلفية: الحالات اللي المفروض تترسم واللي ما تترسمش.
import 'package:fekra/features/agenda/work_hours.dart';
import 'package:fekra/models/fekra_models.dart';
import 'package:flutter_test/flutter_test.dart';

UserProfile profile(
        {required int start, required int end, required List<String> days}) =>
    UserProfile(
      fullName: 'مصطفى',
      profession: 'مبرمج',
      currency: 'ج.م',
      monthlySalary: 12000,
      salaryDay: 1,
      workDays: days,
      workStartHour: start,
      workEndHour: end,
      targetSkill: 'Flutter',
      vacationStudyMinutes: 90,
    );

void main() {
  // 2026-12-07 يوم إثنين (weekday = 1).
  final monday = DateTime(2026, 12, 7);
  final friday = DateTime(2026, 12, 11);

  test('بيرسم البلوك في يوم شغل بساعات مضبوطة', () {
    final w = workHoursOn(
        monday, profile(start: 11, end: 18, days: const ['الإثنين']));
    expect(w, isNotNull);
    expect(w!.start, DateTime(2026, 12, 7, 11));
    expect(w.end, DateTime(2026, 12, 7, 18));
    expect(w.rangeLabel, '11:00 ص - 6:00 م');
  });

  test('ما بيرسمش خالص في يوم مش شغل', () {
    expect(
        workHoursOn(
            friday, profile(start: 11, end: 18, days: const ['الإثنين'])),
        isNull);
    expect(workHoursOn(monday, profile(start: 11, end: 18, days: const [])),
        isNull);
  });

  test('ما بيرسمش بلوك طوله صفر لما البداية = النهاية', () {
    expect(
        workHoursOn(
            monday, profile(start: 11, end: 11, days: const ['الإثنين'])),
        isNull);
  });

  test('ما بيرسمش لما النهاية قبل البداية (نفس شرط حاسبة الفجوات)', () {
    expect(
        workHoursOn(
            monday, profile(start: 18, end: 11, days: const ['الإثنين'])),
        isNull);
  });

  test('يوم كامل 0-24 بيترسم صح', () {
    final w = workHoursOn(
        monday, profile(start: 0, end: 24, days: const ['الإثنين']));
    expect(w, isNotNull);
    expect(w!.end, DateTime(2026, 12, 8));
    expect(w.rangeLabel, '12:00 ص - 12:00 ص');
  });
}
