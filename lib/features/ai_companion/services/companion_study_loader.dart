import 'package:drift/drift.dart';
import '../../../database/app_database.dart';
import '../../../models/fekra_models.dart';
import 'companion_study_context.dart';

const _studyCategories = {'study_session', 'career_skill', 'class_lesson'};

/// Reads study sessions and skill roadmaps from the local database and builds
/// the study block for the companion. Read-only.
Future<Map<String, dynamic>> loadStudyContext(
  AppDatabase db,
  DateTime now, {
  List<FekraEvent> memoryEvents = const [],
}) async {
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

  // لو الجدول المحلي فاضي، نستخدم المواعيد اللي في الذاكرة، زي ما شاشة
  // منظم الطلاب بتعمل بالظبط، عشان المساعد يشوف نفس اللي المستخدم شايفه.
  if (!events.any((e) => _studyCategories.contains(e.category))) {
    for (final e in memoryEvents) {
      if (e.startTime.isBefore(from) || e.startTime.isAfter(to)) continue;
      events.add(StudyEventInput(
        title: e.title,
        category: e.type == EventType.skill ? 'career_skill' : 'class_lesson',
        start: e.startTime,
        end: e.endTime,
        completed: e.isCompleted,
      ));
    }
  }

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
