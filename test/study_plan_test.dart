import 'package:fekra/features/study_planner/study_plan.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final today = DateTime(2026, 12, 2, 23);
  test('spreads sessions, nearest exam first, none on/after exam day', () {
    final plan = buildStudyPlan(
      exams: [ExamInput('فيزياء', DateTime(2026, 12, 6)), ExamInput('كيمياء', DateTime(2026, 12, 9))],
      today: today,
      minutesPerDay: 90,
      startHour: 17,
    );
    expect(plan.length, 6); // Dec 3..8
    expect(plan.first.subject, 'فيزياء');
    expect(plan.where((s) => s.subject == 'فيزياء').every((s) => s.start.isBefore(DateTime(2026, 12, 6))), true);
    expect(plan.where((s) => s.subject == 'كيمياء').length, greaterThan(1));
  });
  test('avoids busy slots', () {
    final plan = buildStudyPlan(
      exams: [ExamInput('x', DateTime(2026, 12, 5))],
      today: today,
      minutesPerDay: 60,
      startHour: 17,
      busy: [BusySlot(DateTime(2026, 12, 3, 17), DateTime(2026, 12, 3, 18, 30))],
    );
    expect(plan.first.start.hour, 19);
  });
  test('past exams ignored', () {
    expect(buildStudyPlan(exams: [ExamInput('x', DateTime(2026, 12, 1))], today: today, minutesPerDay: 60, startHour: 17), isEmpty);
  });
}
