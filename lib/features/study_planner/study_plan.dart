/// Pure planning logic (no Flutter/DB), so it can be tested.
class ExamInput {
  final String subject;
  final DateTime examDate; // date of the exam (time ignored)
  const ExamInput(this.subject, this.examDate);
}

class PlannedSession {
  final String subject;
  final DateTime start;
  final DateTime end;
  const PlannedSession(this.subject, this.start, this.end);
}

class BusySlot {
  final DateTime start;
  final DateTime end;
  const BusySlot(this.start, this.end);
}

/// Spreads study sessions over the days before the exams.
/// One session per day, the subject with the nearest exam (weighted by how few
/// sessions it already got) goes first. Sessions never overlap [busy] slots.
List<PlannedSession> buildStudyPlan({
  required List<ExamInput> exams,
  required DateTime today,
  required int minutesPerDay,
  required int startHour,
  List<BusySlot> busy = const [],
}) {
  if (exams.isEmpty || minutesPerDay <= 0) return [];
  final day0 = DateTime(today.year, today.month, today.day);
  final upcoming = exams.where((e) => !_d(e.examDate).isBefore(day0.add(const Duration(days: 1)))).toList();
  if (upcoming.isEmpty) return [];
  final lastExam = upcoming.map((e) => _d(e.examDate)).reduce((a, b) => a.isAfter(b) ? a : b);

  final counts = {for (final e in upcoming) e.subject: 0};
  final out = <PlannedSession>[];

  for (var day = day0.add(const Duration(days: 1)); day.isBefore(lastExam); day = day.add(const Duration(days: 1))) {
    // subjects whose exam is still ahead of this day
    final open = upcoming.where((e) => _d(e.examDate).isAfter(day)).toList();
    if (open.isEmpty) continue;
    // priority: fewest sessions per remaining day, ties go to the nearest exam
    open.sort((a, b) {
      final ra = counts[a.subject]! / _d(a.examDate).difference(day).inDays;
      final rb = counts[b.subject]! / _d(b.examDate).difference(day).inDays;
      final c = ra.compareTo(rb);
      return c != 0 ? c : _d(a.examDate).compareTo(_d(b.examDate));
    });
    final pick = open.first;

    DateTime? start;
    for (var h = startHour; h <= 21; h++) {
      final s = DateTime(day.year, day.month, day.day, h);
      final e = s.add(Duration(minutes: minutesPerDay));
      final clash = busy.any((b) => s.isBefore(b.end) && e.isAfter(b.start));
      if (!clash && e.hour < 24 && e.day == s.day) {
        start = s;
        break;
      }
    }
    if (start == null) continue; // fully booked day
    out.add(PlannedSession(pick.subject, start, start.add(Duration(minutes: minutesPerDay))));
    counts[pick.subject] = counts[pick.subject]! + 1;
  }
  return out;
}

DateTime _d(DateTime t) => DateTime(t.year, t.month, t.day);
