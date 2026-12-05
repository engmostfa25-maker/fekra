import 'package:flutter_test/flutter_test.dart';
import 'package:fekra/features/ai_companion/services/companion_study_context.dart';

StudyEventInput _e(String title, DateTime start, {bool done = false, int mins = 60, String cat = 'study_session'}) =>
    StudyEventInput(title: title, category: cat, start: start, end: start.add(Duration(minutes: mins)), completed: done);

void main() {
  // Thursday 2026-12-03, 16:00. Week starts Saturday 2026-11-28.
  final now = DateTime(2026, 12, 3, 16, 0);

  test('empty input yields zeros and nulls', () {
    final c = buildStudyContext(events: const [], skills: const [], now: now);
    expect(c['sessions_today_planned'], 0);
    expect(c['missed_sessions_count'], 0);
    expect(c['study_streak_days'], 0);
    expect(c['next_session'], isNull);
    expect(c['next_deadline'], isNull);
    expect(c['skills'], isEmpty);
  });

  test('today, week, missed and minutes left', () {
    final c = buildStudyContext(events: [
      _e('كيمياء', DateTime(2026, 12, 2, 18), done: false), // missed
      _e('فيزياء', DateTime(2026, 12, 3, 10), done: true),
      _e('رياضة', DateTime(2026, 12, 3, 19), mins: 90),
      _e('عربي', DateTime(2026, 12, 4, 17)),
      _e('قديمة', DateTime(2026, 11, 1, 17)), // outside week and missed window
    ], skills: const [], now: now);
    expect(c['sessions_today_planned'], 2);
    expect(c['sessions_today_done'], 1);
    expect((c['due_today'] as List).single['title'], 'رياضة');
    expect(c['sessions_this_week_planned'], 4);
    expect(c['sessions_this_week_done'], 1);
    expect(c['minutes_left_planned_this_week'], 150);
    expect(c['missed_sessions_count'], 1);
    expect((c['missed_sessions'] as List).single['title'], 'كيمياء');
    expect((c['next_session'] as Map)['title'], 'رياضة');
  });

  test('streak counts back from today, or from yesterday if today is empty', () {
    final withToday = buildStudyContext(events: [
      _e('a', DateTime(2026, 12, 3, 9), done: true),
      _e('b', DateTime(2026, 12, 2, 9), done: true),
      _e('c', DateTime(2026, 12, 1, 9), done: true),
      _e('d', DateTime(2026, 11, 29, 9), done: true), // gap on 11-30
    ], skills: const [], now: now);
    expect(withToday['study_streak_days'], 3);
    final noToday = buildStudyContext(events: [
      _e('b', DateTime(2026, 12, 2, 9), done: true),
      _e('c', DateTime(2026, 12, 1, 9), done: true),
    ], skills: const [], now: now);
    expect(noToday['study_streak_days'], 2);
    final broken = buildStudyContext(events: [_e('c', DateTime(2026, 12, 1, 9), done: true)], skills: const [], now: now);
    expect(broken['study_streak_days'], 0);
  });

  test('deadline picks the next exam keyword; non-study events ignored', () {
    final c = buildStudyContext(events: [
      _e('اجتماع', DateTime(2026, 12, 5, 9), cat: 'appointment'),
      _e('مذاكرة', DateTime(2026, 12, 4, 9)),
      _e('امتحان كيمياء', DateTime(2026, 12, 9, 9), cat: 'class_lesson'),
    ], skills: const [], now: now);
    expect((c['next_deadline'] as Map)['title'], 'امتحان كيمياء');
    expect(c['sessions_this_week_planned'], 1);
  });

  test('skills carry steps done vs total', () {
    final c = buildStudyContext(events: const [], now: now, skills: const [
      SkillInput(title: 'فلاتر', stepsDone: 3, stepsTotal: 12, nextStep: 'State', nextStepWeek: 2, dailyMinutes: 45),
    ]);
    final s = (c['skills'] as List).single as Map;
    expect(s['steps_done'], 3);
    expect(s['steps_total'], 12);
    expect(s['next_step'], 'State');
  });
}
