import 'dart:async';
import 'dart:convert';
import 'package:drift/drift.dart';
import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:uuid/uuid.dart';

import '../../../database/app_database.dart';
import '../models/skill_roadmap_models.dart';

const _uuid = Uuid();

class SkillRoadmapService {
  final SupabaseClient supabase;
  final AppDatabase db;

  SkillRoadmapService({
    required this.supabase,
    required this.db,
  });

  /// 1. Generate full curriculum via Gemini 2.5 Flash Edge Function with resilient offline fallback
  Future<SkillRoadmapItem> generateRoadmap({
    required String skillTitle,
    String currentLevel = 'beginner',
    int dailyMinutes = 60,
    int targetWeeks = 4,
    String preferredAnchor = 'evening',
    String? customCourseUrl,
  }) async {
    final roadmapId = _uuid.v4();
    String? userId;
    try {
      userId = supabase.auth.currentUser?.id;
    } catch (_) {}

    try {
      final response = await supabase.functions.invoke(
        'generate-skill-roadmap',
        body: {
          'skill_title': skillTitle,
          'current_level': currentLevel,
          'daily_minutes': dailyMinutes,
          'target_weeks': targetWeeks,
          'custom_course_url': customCourseUrl,
        },
      );

      if (response.status == 200 && response.data != null) {
        dynamic data = response.data;
        if (data is String) data = jsonDecode(data);

        final payload = data['data'] ?? data;
        final rawWeeks = payload['weeks'] as List? ?? [];

        final steps = <SkillStepItem>[];
        final extras = <WeeklyProjectAndQuiz>[];

        for (final w in rawWeeks) {
          final wMap = Map<String, dynamic>.from(w as Map);
          final wNum = wMap['week_number'] is num ? (wMap['week_number'] as num).toInt() : 1;

          extras.add(WeeklyProjectAndQuiz.fromJson(wMap));

          final rawSteps = wMap['steps'] as List? ?? [];
          for (final s in rawSteps) {
            final sMap = Map<String, dynamic>.from(s as Map);
            steps.add(SkillStepItem.fromJson(sMap, roadmapId: roadmapId, weekNumber: wNum));
          }
        }

        return SkillRoadmapItem(
          id: roadmapId,
          userId: userId,
          skillTitle: payload['skill_title']?.toString() ?? skillTitle,
          currentLevel: currentLevel,
          dailyMinutes: dailyMinutes,
          targetWeeks: targetWeeks,
          preferredAnchor: preferredAnchor,
          progressPercent: 0.0,
          steps: steps,
          weeklyExtras: extras,
        );
      }
    } catch (e) {
      debugPrint('Edge function generate-skill-roadmap fallback: $e');
    }

    // High quality offline curriculum generator
    return _generateOfflineCurriculum(
      roadmapId: roadmapId,
      userId: userId,
      skillTitle: skillTitle,
      currentLevel: currentLevel,
      dailyMinutes: dailyMinutes,
      targetWeeks: targetWeeks,
      preferredAnchor: preferredAnchor,
      customCourseUrl: customCourseUrl,
    );
  }

  static const _dayToWeekday = {
    'الإثنين': 1, 'الاثنين': 1,
    'الثلاثاء': 2,
    'الأربعاء': 3, 'الاربعاء': 3,
    'الخميس': 4,
    'الجمعة': 5,
    'السبت': 6,
    'الأحد': 7, 'الاحد': 7,
  };

  /// 2. Atomic Save to Drift SQLite and Auto-Scheduling into EventsTable.
  /// On days that are not work days, sessions use [vacationMinutes] (the
  /// profile's holiday-learning minutes) instead of the weekday duration.
  Future<void> saveRoadmapAndSchedule({
    required SkillRoadmapItem roadmap,
    Map<String, String>? prayerTimes,
    List<String> workDays = const [],
    int? vacationMinutes,
  }) async {
    final now = DateTime.now();

    await db.transaction(() async {
      // A. Insert Roadmap
      await db.into(db.skillRoadmapsTable).insert(
            SkillRoadmapsTableCompanion.insert(
              id: roadmap.id,
              userId: Value(roadmap.userId),
              skillTitle: roadmap.skillTitle,
              currentLevel: Value(roadmap.currentLevel),
              dailyMinutes: Value(roadmap.dailyMinutes),
              targetWeeks: Value(roadmap.targetWeeks),
              preferredAnchor: Value(roadmap.preferredAnchor),
              progressPercent: const Value(0.0),
              createdAt: Value(roadmap.createdAt),
            ),
            mode: InsertMode.insertOrReplace,
          );

      // B. Schedule study sessions into EventsTable and save Steps
      int dayOffset = 1;
      for (final step in roadmap.steps) {
        final sessionDate = now.add(Duration(days: dayOffset));
        final startTime = _computeStartTime(sessionDate, roadmap.preferredAnchor, prayerTimes);
        final isWorkDay = workDays.isEmpty ||
            workDays.any((d) => _dayToWeekday[d] == sessionDate.weekday);
        final minutes =
            (!isWorkDay && vacationMinutes != null) ? vacationMinutes : roadmap.dailyMinutes;
        final endTime = startTime.add(Duration(minutes: minutes));

        final eventId = _uuid.v4();

        // Insert into EventsTable
        await db.into(db.eventsTable).insert(
              EventsTableCompanion.insert(
                id: eventId,
                userId: Value(roadmap.userId),
                title: '🎯 ${roadmap.skillTitle}: ${step.title}',
                category: 'career_skill',
                subjectName: Value(roadmap.skillTitle),
                instructorOrPlace: Value(step.resourcePlatform),
                startTime: startTime,
                endTime: endTime,
                isRecurring: const Value(false),
                reminderMinutesBefore: const Value(30),
                reminderType: const Value('voice_call'),
                isCompleted: const Value(false),
                updatedAt: Value(DateTime.now()),
              ),
              mode: InsertMode.insertOrReplace,
            );

        // Insert Step with linked scheduledEventId
        await db.into(db.skillStepsTable).insert(
              SkillStepsTableCompanion.insert(
                id: step.id,
                roadmapId: roadmap.id,
                weekNumber: step.weekNumber,
                stepOrder: step.stepOrder,
                title: step.title,
                description: step.description,
                resourcePlatform: Value(step.resourcePlatform),
                resourceSearchQuery: step.resourceSearchQuery,
                customUrl: Value(step.customUrl),
                isCompleted: Value(step.isCompleted),
                scheduledEventId: Value(eventId),
              ),
              mode: InsertMode.insertOrReplace,
            );

        dayOffset++;
      }
    });

    // C. Non-blocking cloud sync if Supabase is connected
    unawaited(pushAll());
  }

  /// 3. Toggle step completion & update progress percent
  Future<void> toggleStepCompletion({
    required String roadmapId,
    required String stepId,
    required bool isCompleted,
    String? scheduledEventId,
  }) async {
    await db.transaction(() async {
      // Update step
      await (db.update(db.skillStepsTable)..where((t) => t.id.equals(stepId))).write(
        SkillStepsTableCompanion(isCompleted: Value(isCompleted)),
      );

      // Update linked event if present
      if (scheduledEventId != null) {
        await (db.update(db.eventsTable)..where((t) => t.id.equals(scheduledEventId))).write(
          EventsTableCompanion(isCompleted: Value(isCompleted)),
        );
      }

      // Recalculate roadmap progress
      final allSteps = await (db.select(db.skillStepsTable)..where((t) => t.roadmapId.equals(roadmapId))).get();
      if (allSteps.isNotEmpty) {
        final completed = allSteps.where((s) => s.isCompleted).length;
        final percent = (completed / allSteps.length) * 100.0;
        await (db.update(db.skillRoadmapsTable)..where((t) => t.id.equals(roadmapId))).write(
          SkillRoadmapsTableCompanion(progressPercent: Value(percent)),
        );
      }
    });
    unawaited(pushAll());
  }

  /// 4. Delete Roadmap, steps, and linked events
  Future<void> deleteRoadmap(String roadmapId) async {
    await db.transaction(() async {
      final steps = await (db.select(db.skillStepsTable)..where((t) => t.roadmapId.equals(roadmapId))).get();
      for (final s in steps) {
        if (s.scheduledEventId != null) {
          await (db.delete(db.eventsTable)..where((t) => t.id.equals(s.scheduledEventId!))).go();
        }
      }
      await (db.delete(db.skillStepsTable)..where((t) => t.roadmapId.equals(roadmapId))).go();
      await (db.delete(db.skillRoadmapsTable)..where((t) => t.id.equals(roadmapId))).go();
    });
    try {
      await supabase.from('skill_steps').delete().eq('roadmap_id', roadmapId);
      await supabase.from('skill_roadmaps').delete().eq('id', roadmapId);
    } catch (e) {
      debugPrint('SkillRoadmapService delete sync failed: $e');
    }
  }

  // ---------------------------------------------------------------------------
  // Internal Helpers
  // ---------------------------------------------------------------------------

  DateTime _computeStartTime(DateTime targetDate, String anchor, Map<String, String>? prayerTimes) {
    int hour = 20; // Default: 8:00 PM
    int minute = 0;

    if (anchor == 'after_isha' && prayerTimes != null && prayerTimes.containsKey('isha')) {
      final parts = prayerTimes['isha']!.split(':');
      hour = int.tryParse(parts[0]) ?? 19;
      minute = (int.tryParse(parts[1]) ?? 0) + 25;
      if (minute >= 60) {
        hour += minute ~/ 60;
        minute %= 60;
      }
    } else if (anchor == 'morning' || anchor == 'after_fajr') {
      hour = 7;
      minute = 30;
      if (prayerTimes != null && prayerTimes.containsKey('fajr')) {
        final parts = prayerTimes['fajr']!.split(':');
        hour = (int.tryParse(parts[0]) ?? 5) + 1;
        minute = int.tryParse(parts[1]) ?? 0;
      }
    } else if (anchor == 'afternoon' || anchor == 'after_asr') {
      hour = 16;
      minute = 0;
    } else {
      // evening
      hour = 20;
      minute = 0;
    }

    return DateTime(targetDate.year, targetDate.month, targetDate.day, hour, minute);
  }

  SkillRoadmapItem _generateOfflineCurriculum({
    required String roadmapId,
    String? userId,
    required String skillTitle,
    required String currentLevel,
    required int dailyMinutes,
    required int targetWeeks,
    required String preferredAnchor,
    String? customCourseUrl,
  }) {
    final steps = <SkillStepItem>[];
    final extras = <WeeklyProjectAndQuiz>[];

    final isFlutter = skillTitle.toLowerCase().contains('flutter') || skillTitle.contains('فلاتر');
    final isPython = skillTitle.toLowerCase().contains('python') || skillTitle.contains('بايثون');

    for (int w = 1; w <= targetWeeks; w++) {
      String weekGoal = 'المفاهيم التأسيسية للأسبوع $w في $skillTitle';
      String project = 'تطبيق عملي لمفاهيم الأسبوع $w';
      List<String> quiz = [
        'ما هي الفائدة الأساسية لما تعلمته في هذا الأسبوع؟',
        'كيف يمكنك تطبيق هذه المفاهيم في مشروع حقيقي؟',
        'ما هو الفرق بين الطرق القديمة والحديثة في هذه التقنية؟',
      ];

      if (w == 1) {
        weekGoal = isFlutter
            ? 'أساسيات لغة Dart وبيئة العمل وتركيب Widgets'
            : (isPython ? 'أساسيات Python وهياكل البيانات والتعامل مع الدوال' : 'الأساسيات والمفاهيم الأولية وإعداد البيئة');
        project = isFlutter
            ? 'تطبيق واجهة بروفايل وبطاقات أعمال شخصية (Soft UI Cards)'
            : (isPython ? 'برنامج آلة حاسبة ذكية وتحليل نصوص' : 'مشروع تطبيقي أولي لإثبات الفهم');
        quiz = [
          'ما هو الفرق بين StatelessWidget و StatefulWidget؟',
          'كيف يتم تنظيم هيكل الملفات في المشروع؟',
          'ما هي أهمية إدارة الحالة (State Management)؟',
        ];
      } else if (w == 2) {
        weekGoal = isFlutter ? 'إدارة الحالة المتقدمة والتعامل مع Riverpod' : 'المفاهيم المتقدمة وبناء الدوال وهياكل البيانات';
        project = isFlutter ? 'تطبيق قائمة مهام ديناميكية مع فلاتر وبحث لحظي' : 'تطبيق تفاعلي يقرأ ويكتب البيانات';
        quiz = [
          'ما هو الفرق بين Provider و Notifier؟',
          'كيف نتجنب إعادة بناء الواجهات غير الضرورية؟',
          'كيف يتم التعامل مع الحالات غير المتزامنة (AsyncValue)؟',
        ];
      } else if (w == 3) {
        weekGoal = isFlutter ? 'الربط بقواعد البيانات Drift SQLite والـ APIs السحابية' : 'الاتصال بقواعد البيانات وقراءة الـ APIs';
        project = isFlutter ? 'تطبيق محفظة مالية كامل مع حفظ غير متصل بالإنترنت' : 'نظام تتبع وإحصائيات متصل بقاعدة بيانات';
        quiz = [
          'لماذا نفضل التخزين المحلي Offline-First؟',
          'كيف يتم تأمين مفاتيح الـ API؟',
          'ما هو دور الـ Streams في تحديث الواجهة فورياً؟',
        ];
      } else {
        weekGoal = 'المشروع الختامي الشامل والنشر وتجهيز معرض الأعمال';
        project = 'بناء ورفع تطبيق متكامل على GitHub مع توثيق README احترافي';
        quiz = [
          'كيف يتم تقليل حجم حزمة التطبيق النهائية (Tree-shaking)؟',
          'ما هي أهم معايير كتابة كود نظيف (Clean Architecture)؟',
          'كيف تستعد للمقابلات التقنية في هذه المهارة؟',
        ];
      }

      extras.add(WeeklyProjectAndQuiz(
        weekNumber: w,
        weekGoal: weekGoal,
        weeklyProject: project,
        reviewQuestions: quiz,
      ));

      // 5 daily steps per week (with weekend project)
      for (int s = 1; s <= 5; s++) {
        String title = 'درس اليوم $s: خطوة عملية في $skillTitle';
        String desc = 'دراسة وتطبيق مفاهيم اليوم لمدة $dailyMinutes دقيقة على المحرر';
        String platform = s % 2 == 0 ? 'Maharah-Tech' : 'YouTube';
        String query = '$skillTitle tutorial week $w day $s arabic';

        if (isFlutter) {
          if (w == 1) {
            title = ['تثبيت Flutter SDK وبيئة العمل', 'مفاهيم Dart OOP و Async', 'بناء أول شاشة بـ Layouts', 'الألوان والـ Soft UI Styling', 'مشروع الأسبوع: واجهة البروفايل'][s - 1];
            desc = 'فهم وتطبيق عملي لكتابة الكود وتشغيله على المحاكي';
            query = 'Flutter $title شرح عربي';
          }
        }

        steps.add(SkillStepItem(
          roadmapId: roadmapId,
          weekNumber: w,
          stepOrder: s,
          title: title,
          description: desc,
          resourcePlatform: platform,
          resourceSearchQuery: query,
          customUrl: customCourseUrl,
          isCompleted: false,
        ));
      }
    }

    return SkillRoadmapItem(
      id: roadmapId,
      userId: userId,
      skillTitle: skillTitle,
      currentLevel: currentLevel,
      dailyMinutes: dailyMinutes,
      targetWeeks: targetWeeks,
      preferredAnchor: preferredAnchor,
      progressPercent: 0.0,
      steps: steps,
      weeklyExtras: extras,
    );
  }

  /// Pushes every local roadmap and its steps to the account, so a reinstall
  /// or a second phone can restore them. Never throws.
  Future<void> pushAll() async {
    try {
      final user = supabase.auth.currentUser;
      if (user == null) return;
      final roadmaps = await db.select(db.skillRoadmapsTable).get();
      if (roadmaps.isEmpty) return;
      final ids = roadmaps.map((r) => r.id).toSet();

      await supabase.from('skill_roadmaps').upsert([
        for (final r in roadmaps)
          {
            'id': r.id,
            'user_id': user.id,
            'skill_title': r.skillTitle,
            'current_level': r.currentLevel,
            'daily_minutes': r.dailyMinutes,
            'target_weeks': r.targetWeeks,
            'preferred_anchor': r.preferredAnchor,
            'progress_percent': r.progressPercent,
          }
      ]);

      final steps = await db.select(db.skillStepsTable).get();
      final rows = [
        for (final s in steps)
          if (ids.contains(s.roadmapId))
            {
              'id': s.id,
              'roadmap_id': s.roadmapId,
              'week_number': s.weekNumber,
              'step_order': s.stepOrder,
              'title': s.title,
              'description': s.description,
              'resource_platform': s.resourcePlatform,
              'resource_search_query': s.resourceSearchQuery,
              'custom_url': s.customUrl,
              // The event link is device-side only, so it is not uploaded.
              'scheduled_event_id': null,
              'is_completed': s.isCompleted,
            }
      ];
      if (rows.isNotEmpty) await supabase.from('skill_steps').upsert(rows);
    } catch (e) {
      debugPrint('SkillRoadmapService push failed (retries on next change): $e');
    }
  }

  /// Reads the account's roadmaps and steps and fills in what this device is
  /// missing. Never removes or un-completes anything locally. Never throws.
  Future<void> pullAll() async {
    try {
      final user = supabase.auth.currentUser;
      if (user == null) return;
      final rawRoadmaps =
          await supabase.from('skill_roadmaps').select().eq('user_id', user.id);
      if (rawRoadmaps is! List || rawRoadmaps.isEmpty) return;

      final localRoadmaps = await db.select(db.skillRoadmapsTable).get();
      final localById = {for (final r in localRoadmaps) r.id: r};
      final cloudIds = <String>[];

      for (final raw in rawRoadmaps) {
        final m = Map<String, dynamic>.from(raw as Map);
        final id = m['id']?.toString() ?? '';
        if (id.isEmpty) continue;
        cloudIds.add(id);
        final progress = (m['progress_percent'] as num?)?.toDouble() ?? 0;
        final existing = localById[id];
        if (existing == null) {
          await db.into(db.skillRoadmapsTable).insertOnConflictUpdate(
                SkillRoadmapsTableCompanion.insert(
                  id: id,
                  userId: Value(user.id),
                  skillTitle: m['skill_title']?.toString() ?? 'مهارة',
                  currentLevel: Value(m['current_level']?.toString() ?? 'beginner'),
                  dailyMinutes: Value((m['daily_minutes'] as num?)?.toInt() ?? 60),
                  targetWeeks: Value((m['target_weeks'] as num?)?.toInt() ?? 4),
                  preferredAnchor: Value(m['preferred_anchor']?.toString() ?? 'evening'),
                  progressPercent: Value(progress),
                  createdAt: Value(
                    DateTime.tryParse(m['created_at']?.toString() ?? '') ?? DateTime.now(),
                  ),
                ),
              );
        } else if (progress > existing.progressPercent) {
          await (db.update(db.skillRoadmapsTable)..where((t) => t.id.equals(id))).write(
            SkillRoadmapsTableCompanion(progressPercent: Value(progress)),
          );
        }
      }

      if (cloudIds.isEmpty) return;
      final rawSteps = await supabase
          .from('skill_steps')
          .select()
          .inFilter('roadmap_id', cloudIds);
      if (rawSteps is! List) return;

      final localSteps = await db.select(db.skillStepsTable).get();
      final stepById = {for (final s in localSteps) s.id: s};

      for (final raw in rawSteps) {
        final m = Map<String, dynamic>.from(raw as Map);
        final id = m['id']?.toString() ?? '';
        final roadmapId = m['roadmap_id']?.toString() ?? '';
        if (id.isEmpty || roadmapId.isEmpty || !cloudIds.contains(roadmapId)) continue;
        final done = m['is_completed'] == true;
        final existing = stepById[id];
        if (existing == null) {
          await db.into(db.skillStepsTable).insertOnConflictUpdate(
                SkillStepsTableCompanion.insert(
                  id: id,
                  roadmapId: roadmapId,
                  weekNumber: (m['week_number'] as num?)?.toInt() ?? 1,
                  stepOrder: (m['step_order'] as num?)?.toInt() ?? 1,
                  title: m['title']?.toString() ?? '',
                  description: m['description']?.toString() ?? '',
                  resourcePlatform: Value(m['resource_platform']?.toString() ?? 'YouTube'),
                  resourceSearchQuery: m['resource_search_query']?.toString() ?? '',
                  customUrl: Value(m['custom_url']?.toString()),
                  isCompleted: Value(done),
                ),
              );
        } else if (done && !existing.isCompleted) {
          await (db.update(db.skillStepsTable)..where((t) => t.id.equals(id))).write(
            const SkillStepsTableCompanion(isCompleted: Value(true)),
          );
        }
      }
    } catch (e) {
      debugPrint('SkillRoadmapService pull failed (retries on next open): $e');
    }
  }
}
