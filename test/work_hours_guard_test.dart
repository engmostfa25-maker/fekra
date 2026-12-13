// حارسين على وقت الشغل: (1) ما نرسمش بلوك مستحيل زي 12:00 ص - 10:00 م،
// (2) اختيار الساعة 12 لوحده ما يحفظش قيمة، لازم ص/م بنفسه.
import 'package:fekra/features/agenda/work_hours.dart';
import 'package:fekra/models/fekra_models.dart';
import 'package:fekra/widgets/time_picker_12h.dart';
import 'package:flutter/material.dart';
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
  // 2026-12-07 يوم إثنين (weekday = 1)، 2026-12-11 جمعة.
  final monday = DateTime(2026, 12, 7);
  final friday = DateTime(2026, 12, 11);
  const workDays = [
    'الإثنين',
    'الثلاثاء',
    'الأربعاء',
    'الخميس',
    'الجمعة',
    'السبت',
    'الأحد'
  ];

  group('حد النافذة المعقولة', () {
    test('الحالة اللي شافها المستخدم: 12:00 ص - 10:00 م (22 ساعة) مش بلوك', () {
      final p = profile(start: 0, end: 22, days: workDays);
      expect(workHoursOn(monday, p), isNull);
      expect(hasWorkHoursOn(monday, p), isFalse);
      expect(workHoursNeedSetup(monday, p), isTrue);
    });

    test('0 - 24 كمان مستحيلة', () {
      final p = profile(start: 0, end: 24, days: workDays);
      expect(workHoursOn(monday, p), isNull);
      expect(workHoursNeedSetup(monday, p), isTrue);
    });

    test('شيفت طويل 14 ساعة لسه بيتحسب يوم شغل', () {
      final p = profile(start: 8, end: 22, days: workDays);
      final w = workHoursOn(monday, p);
      expect(w, isNotNull);
      expect(w!.start, DateTime(2026, 12, 7, 8));
      expect(w.end, DateTime(2026, 12, 7, 22));
      expect(workHoursNeedSetup(monday, p), isFalse);
    });

    test('أي حاجة فوق 14 ساعة بتتقفل', () {
      expect(workHoursOn(monday, profile(start: 8, end: 23, days: workDays)),
          isNull);
      expect(
          workHoursNeedSetup(
              monday, profile(start: 8, end: 23, days: workDays)),
          isTrue);
    });

    test('يوم مش شغل: مفيش دعوة ظبط كمان', () {
      final p = profile(start: 0, end: 22, days: const ['الإثنين']);
      expect(workHoursNeedSetup(friday, p), isFalse);
    });

    test('ساعات مظبوطة 9 - 17 زي ما هي', () {
      final p = profile(start: 9, end: 17, days: workDays);
      expect(workHoursOn(monday, p)?.rangeLabel, 'من 9:00 ص لـ 5:00 م');
      expect(workHoursNeedSetup(monday, p), isFalse);
    });
  });

  group('اختيار ص/م صريح للساعة 12', () {
    Future<List<List<int>>> pump(WidgetTester tester,
        {required bool requireExplicitPeriod, int hour24 = 9}) async {
      final calls = <List<int>>[];
      await tester.pumpWidget(MaterialApp(
        home: Scaffold(
          body: Time12Field(
            hour24: hour24,
            showMinutes: false,
            requireExplicitPeriod: requireExplicitPeriod,
            onChanged: (h, m) => calls.add([h, m]),
          ),
        ),
      ));
      return calls;
    }

    DropdownButton<int> hourDropdown(WidgetTester tester) => tester
        .widgetList<DropdownButton<int>>(find.byType(DropdownButton<int>))
        .first;
    DropdownButton<bool> periodDropdown(WidgetTester tester) =>
        tester.widget<DropdownButton<bool>>(find.byType(DropdownButton<bool>));

    testWidgets('دوسة على 12 لوحدها ما بتحفظش 12 بالليل', (tester) async {
      final calls = await pump(tester, requireExplicitPeriod: true);
      hourDropdown(tester).onChanged!(12);
      await tester.pump();
      expect(calls, isEmpty, reason: 'مفيش قيمة اتحفظت من غير ص/م');

      periodDropdown(tester).onChanged!(false); // ص
      await tester.pump();
      expect(calls, [
        [0, 0]
      ]);
    });

    testWidgets('وبعدها اختيار م بيحفظ 12 الظهر', (tester) async {
      final calls = await pump(tester, requireExplicitPeriod: true);
      hourDropdown(tester).onChanged!(12);
      await tester.pump();
      periodDropdown(tester).onChanged!(true); // م
      await tester.pump();
      expect(calls, [
        [12, 0]
      ]);
    });

    testWidgets('ساعة عادية (9) لسه بتتحفظ فوراً', (tester) async {
      final calls = await pump(tester, requireExplicitPeriod: true);
      hourDropdown(tester).onChanged!(9);
      await tester.pump();
      expect(calls, [
        [9, 0]
      ]);
    });

    testWidgets(
        'من غير الحارس: 12 بتحفظ زي الأول (ما اتغيرش سلوك باقي الشاشات)',
        (tester) async {
      final calls = await pump(tester, requireExplicitPeriod: false);
      hourDropdown(tester).onChanged!(12);
      await tester.pump();
      expect(calls, [
        [0, 0]
      ]);
    });
  });
}
