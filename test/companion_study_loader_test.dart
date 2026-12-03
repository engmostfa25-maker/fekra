import 'package:drift/drift.dart' hide isNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fekra/database/app_database.dart';
import 'package:fekra/features/ai_companion/services/companion_study_loader.dart';

void main() {
  test('loads study sessions and skill progress from the database', () async {
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(db.close);
    final now = DateTime(2026, 12, 3, 16);
    await db.into(db.eventsTable).insert(EventsTableCompanion.insert(
          id: 'e1',
          title: 'مذاكرة كيمياء',
          category: 'study_session',
          startTime: DateTime(2026, 12, 2, 18),
          endTime: DateTime(2026, 12, 2, 19),
        ));
    await db.into(db.skillRoadmapsTable).insert(SkillRoadmapsTableCompanion.insert(id: 'r1', skillTitle: 'فلاتر'));
    await db.into(db.skillStepsTable).insert(SkillStepsTableCompanion.insert(
        id: 's1', roadmapId: 'r1', weekNumber: 1, stepOrder: 1, title: 'Widgets', description: 'd', resourceSearchQuery: 'q',
        isCompleted: const Value(true)));
    await db.into(db.skillStepsTable).insert(SkillStepsTableCompanion.insert(
        id: 's2', roadmapId: 'r1', weekNumber: 1, stepOrder: 2, title: 'State', description: 'd', resourceSearchQuery: 'q'));
    final c = await loadStudyContext(db, now);
    expect(c['missed_sessions_count'], 1);
    final s = (c['skills'] as List).single as Map;
    expect(s['steps_done'], 1);
    expect(s['steps_total'], 2);
    expect(s['next_step'], 'State');
  });
}
