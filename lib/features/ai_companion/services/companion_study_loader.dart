import 'package:drift/drift.dart';
import '../../../database/app_database.dart';
import 'companion_study_context.dart';

/// Reads study sessions and skill roadmaps from the local database and builds
/// the study block for the companion. Read-only.
Future<Map<String, dynamic>> loadStudyContext(AppDatabase db, DateTime now) async {
  final from = now.subtract(const Duration(days: 30));
  final to = now.add(const Duration(days: 30));
  final rows = await (db.select(db.eventsTable)
        ..where((t) => t.startTime.isBiggerOrEqualValue(from) & t.startTime.isSmallerOrEqualValue(to)))
      .get();
  final events = [
    for (final r in rows)
      StudyEventInput(
        title: r.title,
        category: r.category,
        start: r.startTime,
        end: r.endTime,
        completed: r.isCompleted,
      )
  ];

  final roadmaps = await db.select(db.skillRoadmapsTable).get();
  final skills = <SkillInput>[];
  for (final rm in roadmaps) {
    final steps = await db.getStepsForRoadmap(rm.id);
    final next = steps.where((s) => !s.isCompleted).toList();
    skills.add(SkillInput(
      title: rm.skillTitle,
      stepsDone: steps.where((s) => s.isCompleted).length,
      stepsTotal: steps.length,
      nextStep: next.isEmpty ? null : next.first.title,
      nextStepWeek: next.isEmpty ? null : next.first.weekNumber,
      dailyMinutes: rm.dailyMinutes,
    ));
  }
  return buildStudyContext(events: events, skills: skills, now: now);
}
