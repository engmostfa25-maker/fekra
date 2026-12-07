/// Plain inputs so the builder is pure and easy to test.
class StudyEventInput {
  final String title;
  final String category; // study_session, career_skill, class_lesson, ...
  final DateTime start;
  final DateTime end;
  final bool completed;
  const StudyEventInput({
    required this.title,
    required this.category,
    required this.start,
    required this.end,
    required this.completed,
  });
}

class SkillInput {
  final String title;
  final int stepsDone;
  final int stepsTotal;
  final String? nextStep;
  final int? nextStepWeek;
  final int dailyMinutes;
  const SkillInput({
    required this.title,
    required this.stepsDone,
    required this.stepsTotal,
    this.nextStep,
    this.nextStepWeek,
    this.dailyMinutes = 0,
  });
}

const _studyCategories = {'study_session', 'career_skill', 'class_lesson'};
const _deadlineWords = ['امتحان', 'اختبار', 'ديدلاين', 'تسليم', 'exam', 'deadline'];

/// Study and skills snapshot for the companion. Every number is derived from
/// the inputs; the server prompt forbids inventing any other.
Map<String, dynamic> buildStudyContext({
  required List<StudyEventInput> events,
  required List<SkillInput> skills,
  required DateTime now,
}) {
  DateTime day(DateTime d) => DateTime(d.year, d.month, d.day);
  final today = day(now);
  final study = events.where((e) => _studyCategories.contains(e.category)).toList();

  // Week starts on Saturday (Egypt).
  final sinceSaturday = (now.weekday - DateTime.saturday + 7) % 7;
  final weekStart = today.subtract(Duration(days: sinceSaturday));
  final weekEnd = weekStart.add(const Duration(days: 7));

  bool onDay(StudyEventInput e, DateTime d) => day(e.start) == d;
  final todays = study.where((e) => onDay(e, today)).toList()
    ..sort((a, b) => a.start.compareTo(b.start));
  final week = study.where((e) => !e.start.isBefore(weekStart) && e.start.isBefore(weekEnd)).toList();

  // Missed: ended already, not completed, within the last 14 days.
  final missed = study
      .where((e) => !e.completed && e.end.isBefore(now) && e.end.isAfter(now.subtract(const Duration(days: 14))))
      .toList()
    ..sort((a, b) => b.start.compareTo(a.start));

  // Streak: consecutive days with at least one completed study event, counting
  // back from today (or from yesterday if today has none yet).
  final doneDays = study.where((e) => e.completed).map((e) => day(e.start)).toSet();
  var cursor = doneDays.contains(today) ? today : today.subtract(const Duration(days: 1));
  var streak = 0;
  while (doneDays.contains(cursor)) {
    streak++;
    cursor = cursor.subtract(const Duration(days: 1));
  }

  final upcoming = study.where((e) => !e.completed && e.start.isAfter(now)).toList()
    ..sort((a, b) => a.start.compareTo(b.start));
  final deadline = upcoming.where((e) {
    final t = e.title.toLowerCase();
    return _deadlineWords.any(t.contains);
  }).toList();

  String ymd(DateTime d) => d.toIso8601String().substring(0, 10);
  const weekdaysAr = ['الاتنين', 'التلات', 'الأربع', 'الخميس', 'الجمعة', 'السبت', 'الحد'];
  Map<String, dynamic> brief(StudyEventInput e) => {
        'title': e.title,
        'date': ymd(e.start),
        'weekday': weekdaysAr[e.start.weekday - 1],
        'days_away': day(e.start).difference(today).inDays,
        'time': e.start.toIso8601String().substring(11, 16),
        'minutes': e.end.difference(e.start).inMinutes,
      };

  // المواد المسجلة والمواعيد الجاية بالاسم، عشان المساعد يرد من اللي عند
  // المستخدم فعلاً بدل ما يقول مفيش حاجة.
  final subjects = <String>{};
  for (final e in study) {
    final title = e.title.trim();
    if (title.isEmpty) continue;
    subjects.add(title.contains(':') ? title.split(':').first.trim() : title);
  }

  return {
    'subjects': subjects.take(10).toList(),
    'upcoming_schedule': [for (final e in upcoming.take(10)) brief(e)],
    'sessions_today_done': todays.where((e) => e.completed).length,
    'sessions_today_planned': todays.length,
    'due_today': [
      for (final e in todays.where((e) => !e.completed).take(5)) brief(e)
    ],
    'sessions_this_week_done': week.where((e) => e.completed).length,
    'sessions_this_week_planned': week.length,
    'minutes_left_planned_this_week': week
        .where((e) => !e.completed && e.end.isAfter(now))
        .fold<int>(0, (a, e) => a + e.end.difference(e.start).inMinutes),
    'missed_sessions_count': missed.length,
    'missed_sessions': [for (final e in missed.take(3)) brief(e)],
    'study_streak_days': streak,
    'next_session': upcoming.isEmpty ? null : brief(upcoming.first),
    'next_deadline': deadline.isEmpty ? null : brief(deadline.first),
    'skills': [
      for (final s in skills.take(4))
        {
          'title': s.title,
          'steps_done': s.stepsDone,
          'steps_total': s.stepsTotal,
          if (s.nextStep != null) 'next_step': s.nextStep,
          if (s.nextStepWeek != null) 'next_step_week': s.nextStepWeek,
          if (s.dailyMinutes > 0) 'daily_minutes': s.dailyMinutes,
        }
    ],
  };
}
