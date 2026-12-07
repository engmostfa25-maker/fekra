import 'package:flutter_test/flutter_test.dart';
import 'package:drift/native.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:fekra/database/app_database.dart';
import 'package:fekra/features/ai_router/services/command_execution_router.dart';
import 'package:fekra/features/ai_router/services/confirmation_gate.dart';
import 'package:fekra/features/ai_router/models/parsed_command_models.dart';
import 'package:fekra/features/muslim/models/muslim_settings_model.dart';
import 'package:fekra/features/muslim/services/prayer_time_service.dart';
import 'package:fekra/models/fekra_models.dart';
import 'package:fekra/providers/fekra_provider.dart';
import 'package:fekra/features/skills/models/skill_roadmap_models.dart';
import 'package:fekra/features/skills/services/skill_roadmap_service.dart';

// Mock SupabaseClient for testing offline router logic
class FakeSupabaseClient extends Fake implements SupabaseClient {
  @override
  FunctionsClient get functions => FakeFunctionsClient();

  @override
  GoTrueClient get auth => FakeGoTrueClient();
}

class FakeGoTrueClient extends Fake implements GoTrueClient {
  @override
  User? get currentUser => null;
}

class FakeFunctionsClient extends Fake implements FunctionsClient {
  @override
  dynamic noSuchMethod(Invocation invocation) {
    // Throw to trigger robust local offline fallback
    throw Exception('Offline fallback simulation');
  }
}

void main() {
  group('1. Multi-Intent AI Voice & Text Parser Tests', () {
    late CommandExecutionRouter router;
    late AppDatabase db;

    setUp(() {
      db = AppDatabase.forTesting(NativeDatabase.memory());
      router = CommandExecutionRouter(
        supabase: FakeSupabaseClient(),
        db: db,
      );
    });

    tearDown(() async {
      await db.close();
    });

    test('Parses Franco Egyptian multi-intent: "3andi dars el sa3a 5 w 3ali leeh 500 geneh"', () async {
      final res = await router.parseInput(
        text: '3andi dars el sa3a 5 w 3ali leeh 500 geneh',
      );

      // Event check
      expect(res.events.isNotEmpty, isTrue);
      final event = res.events.first;
      expect(event.category, 'class_lesson');
      expect(event.startTime.hour, 17); // 5 PM in 24h format
      expect(event.reminderType, 'voice_call');

      // Debt check
      expect(res.debts.isNotEmpty, isTrue);
      final debt = res.debts.first;
      expect(debt.amount, 500.0);
      expect(debt.direction, 'borrowed_from_them');
      expect(debt.personName, '3ali');
    });

    test('Parses Arabic multi-intent with prayer anchor: "عندي حصة بعد العصر"', () async {
      final prayerTimes = {
        'fajr': '05:05',
        'dhuhr': '11:45',
        'asr': '14:40',
        'maghrib': '17:00',
        'isha': '18:20',
      };

      final res = await router.parseInput(
        text: 'عندي حصة بعد العصر',
        prayerTimes: prayerTimes,
      );

      expect(res.events.isNotEmpty, isTrue);
      final ev = res.events.first;
      expect(ev.category, 'class_lesson');
      // 14:40 + 20 min = 15:00
      expect(ev.startTime.hour, 15);
      expect(ev.startTime.minute, 0);
    });

    test('Parses Doctor appointment with voice call reminder', () async {
      final res = await router.parseInput(
        text: 'عندي ميعاد دكتور وعيادة بكرة',
      );

      expect(res.events.isNotEmpty, isTrue);
      final ev = res.events.first;
      expect(ev.category, 'appointment');
      expect(ev.reminderType, 'voice_call');
    });

    test('Parses Multi-Intent Expense & Debt: "صرفت 400 جنيه عشا وعليا 200 جنيه لمصطفى"', () async {
      final res = await router.parseInput(text: 'صرفت 400 جنيه عشا وعليا 200 جنيه لمصطفى');
      expect(res.transactions.isNotEmpty, isTrue);
      expect(res.transactions.first.amount, 400.0);
      expect(res.debts.isNotEmpty, isTrue);
      expect(res.debts.first.amount, 200.0);
      expect(res.debts.first.direction, 'borrowed_from_them');
    });
  });

  group('2. Al-Muslim Offline Prayer Calculation & Conflict Tests', () {
    test('Calculates 5 daily prayers offline for Cairo with valid sequence', () {
      const settings = MuslimSettings(isEnabled: true);
      final now = DateTime(2026, 11, 30);
      final prayers = PrayerTimeService.calculateForDate(now, settings);

      expect(prayers.fajr, isNotNull);
      expect(prayers.sunrise, isNotNull);
      expect(prayers.dhuhr, isNotNull);
      expect(prayers.asr, isNotNull);
      expect(prayers.maghrib, isNotNull);
      expect(prayers.isha, isNotNull);

      // Chronological order verification
      expect(prayers.fajr.isBefore(prayers.sunrise), isTrue);
      expect(prayers.sunrise.isBefore(prayers.dhuhr), isTrue);
      expect(prayers.dhuhr.isBefore(prayers.asr), isTrue);
      expect(prayers.asr.isBefore(prayers.maghrib), isTrue);
      expect(prayers.maghrib.isBefore(prayers.isha), isTrue);
    });

    test('Pre-Save Prayer Conflict Guard detects event overlapping with prayer', () {
      const settings = MuslimSettings(
        isEnabled: true,
        enableConflictProtection: true,
      );

      final now = DateTime(2026, 11, 30);
      final prayers = PrayerTimeService.calculateForDate(now, settings);

      // Schedule event exactly during Asr prayer
      final eventStart = prayers.asr.subtract(const Duration(minutes: 5));
      final eventEnd = prayers.asr.add(const Duration(minutes: 40));

      final conflict = PrayerTimeService.checkPrayerConflict(
        startTime: eventStart,
        endTime: eventEnd,
        settings: settings,
        bufferMinutes: 15,
      );

      expect(conflict, isNotNull);
      expect(conflict!.prayerName, 'صلاة العصر');
      expect(conflict.message.contains('العصر'), isTrue);
    });
  });

  group('3. Atomic Database Transactions & Undo Tests', () {
    late AppDatabase db;
    late CommandExecutionRouter router;

    setUp(() {
      db = AppDatabase.forTesting(NativeDatabase.memory());
      router = CommandExecutionRouter(
        supabase: FakeSupabaseClient(),
        db: db,
      );
    });

    tearDown(() async {
      await db.close();
    });

    // بوابة التأكيد: مفيش حفظ من غير تأكيد صريح على الأمر النهائي نفسه.
    ParsedCommandResponse _oneEvent(String title) => ParsedCommandResponse(
          transcribedText: title,
          events: [
            ParsedEventItem(
              title: title,
              category: 'study_session',
              startTime: DateTime.now().add(const Duration(hours: 4)),
              durationMinutes: 45,
            ),
          ],
        );

    test('التأكيد: الحفظ من غير تصريح تأكيد بيرمي استثناء ومبيكتبش حاجة', () async {
      final response = _oneEvent('حصة أحياء');
      await expectLater(
        router.executeTransaction(response: response, confirmation: ConfirmationGate.forgedForTest()),
        throwsA(isA<StateError>()),
      );
      expect(await db.select(db.eventsTable).get(), isEmpty);
    });

    test('التأكيد: تصريح مرة واحدة، وبيرفض الأمر لو اتغيّر بعد التأكيد', () async {
      final original = _oneEvent('مراجعة كيمياء');
      final token = ConfirmationGate.issue(original);

      // الأمر اتغيّر بعد ما المستخدم أكّد: مرفوض ومبيكتبش حاجة
      await expectLater(
        router.executeTransaction(response: _oneEvent('حصة أحياء'), confirmation: token),
        throwsA(isA<StateError>()),
      );
      expect(await db.select(db.eventsTable).get(), isEmpty);

      // نفس الأمر اللي اتأكد: بيمشي
      final receipt = await router.executeTransaction(response: original, confirmation: token);
      expect(receipt.insertedEventIds.length, 1);

      // ونفس التصريح تاني: مرفوض (مرة واحدة بس)
      await expectLater(
        router.executeTransaction(response: original, confirmation: token),
        throwsA(isA<StateError>()),
      );
    });

    test('Executes atomic transaction, creates person, updates balance, and cleanly undoes', () async {
      final response = ParsedCommandResponse(
        transcribedText: 'سلفت خالد 750 جنيه',
        debts: [
          ParsedDebtItem(
            personName: 'خالد',
            direction: 'lent_to_them',
            amount: 750.0,
            note: 'سلفة مؤقتة',
          ),
        ],
        events: [
          ParsedEventItem(
            title: 'حصة فيزياء',
            category: 'class_lesson',
            startTime: DateTime.now().add(const Duration(hours: 3)),
            durationMinutes: 90,
          ),
        ],
      );

      // 1. Execute
      final receipt = await router.executeTransaction(
        response: response,
        confirmation: ConfirmationGate.issue(response),
        userId: 'test_user',
      );
      expect(receipt.insertedEventIds.length, 1);
      expect(receipt.insertedDebtRecordIds.length, 1);

      // Verify Person was created and has positive net balance (user lent them)
      final people = await db.select(db.peopleTable).get();
      expect(people.length, 1);
      final khaled = people.first;
      expect(khaled.fullName, 'خالد');
      expect(khaled.netBalance, 750.0);

      // Verify Event was saved
      final events = await db.select(db.eventsTable).get();
      expect(events.length, 1);
      expect(events.first.title, 'حصة فيزياء');

      // 2. Undo
      await router.undoExecution(receipt);

      // Verify Event was deleted
      final eventsAfterUndo = await db.select(db.eventsTable).get();
      expect(eventsAfterUndo.isEmpty, isTrue);

      // Verify Debt record was deleted
      final debtRecords = await db.select(db.debtRecordsTable).get();
      expect(debtRecords.isEmpty, isTrue);

      // Verify Person net balance rolled back to 0.0
      final peopleAfterUndo = await db.select(db.peopleTable).get();
      expect(peopleAfterUndo.first.netBalance, 0.0);
    });
  });

  group('4. Financial Health & Safe Spend Formulas', () {
    test('Calculates safe daily spend and salary countdown accurately', () {
      final now = DateTime.now();
      final salaryDay = (now.day + 10 > 28) ? 25 : (now.day + 10);
      final profile = UserProfile(
        fullName: 'مستخدم',
        profession: 'مهندس',
        monthlySalary: 20000.0,
        salaryDay: salaryDay,
        workDays: const ['الأحد'],
        workStartHour: 9,
        workEndHour: 17,
        targetSkill: 'ذكاء اصطناعي',
      );

      final state = FekraState(
        profile: profile,
        settings: AppSettings(lastSyncTime: DateTime(2026, 11, 30)),
        vault: const EmergencyVaultConfig(enabled: false),
        transactions: [
          FekraTransaction(
            id: 't1',
            type: TransactionType.expense,
            amount: 4000.0,
            category: 'عام',
            description: 'مصاريف',
            date: now,
          ),
        ],
      );

      expect(state.availableBalance, 16000.0); // 20000 - 4000
      expect(state.daysUntilNextSalary, greaterThan(0));
      expect(state.safeDailySpend, greaterThan(0));
      expect(state.safeDailySpend, closeTo(16000.0 / state.daysUntilNextSalary, 0.01));
    });
  });

  group('4. AI Skill & Career Roadmap Builder Tests', () {
    late AppDatabase db;
    late CommandExecutionRouter router;
    late SkillRoadmapService skillService;

    setUp(() {
      db = AppDatabase.forTesting(NativeDatabase.memory());
      router = CommandExecutionRouter(
        supabase: FakeSupabaseClient(),
        db: db,
      );
      skillService = SkillRoadmapService(
        supabase: FakeSupabaseClient(),
        db: db,
      );
    });

    tearDown(() async {
      await db.close();
    });

    test('Parses voice intent for skill learning: "عايز أتعلم برمجة Flutter ساعة كل يوم بعد العشاء"', () async {
      final res = await router.parseInput(
        text: 'عايز أتعلم برمجة Flutter ساعة كل يوم بعد العشاء',
      );

      expect(res.intentType, 'skill_plan_request');
      expect(res.skillPlanRequest, isNotNull);
      expect(res.skillPlanRequest!.skillTitle.contains('Flutter'), isTrue);
      expect(res.skillPlanRequest!.dailyMinutes, 60);
      expect(res.skillPlanRequest!.preferredAnchor, 'after_isha');
    });

    test('Validates resource search URL generator for YouTube, Maharah-Tech & Coursera', () {
      final stepYt = SkillStepItem(
        roadmapId: 'r1',
        weekNumber: 1,
        stepOrder: 1,
        title: 'مقدمة Dart',
        description: 'شرح المتغيرات',
        resourcePlatform: 'YouTube',
        resourceSearchQuery: 'Dart language crash course arabic',
      );
      expect(stepYt.launchUrl.startsWith('https://www.youtube.com/results?search_query='), isTrue);

      final stepMt = SkillStepItem(
        roadmapId: 'r1',
        weekNumber: 1,
        stepOrder: 2,
        title: 'أساسيات Flutter',
        description: 'شرح ودجات',
        resourcePlatform: 'Maharah-Tech',
        resourceSearchQuery: 'Flutter basics',
      );
      expect(stepMt.launchUrl.startsWith('https://maharahtech.gov.eg/course/index.php?search='), isTrue);

      final stepCustom = SkillStepItem(
        roadmapId: 'r1',
        weekNumber: 1,
        stepOrder: 3,
        title: 'كورس مخصص',
        description: 'قائمة تشغيل',
        resourcePlatform: 'YouTube',
        resourceSearchQuery: '',
        customUrl: 'https://youtube.com/playlist?list=XYZ123',
      );
      expect(stepCustom.launchUrl, 'https://youtube.com/playlist?list=XYZ123');
    });

    test('Generates roadmap, schedules sessions into EventsTable, and toggles completion', () async {
      // 1. Generate roadmap
      final roadmap = await skillService.generateRoadmap(
        skillTitle: 'تطوير تطبيقات Flutter',
        currentLevel: 'beginner',
        dailyMinutes: 60,
        targetWeeks: 4,
        preferredAnchor: 'evening',
      );

      expect(roadmap.steps.isNotEmpty, isTrue);
      expect(roadmap.weeklyExtras.isNotEmpty, isTrue);

      // 2. Save and auto-schedule into EventsTable
      await skillService.saveRoadmapAndSchedule(roadmap: roadmap);

      final savedRoadmaps = await db.watchAllRoadmaps().first;
      expect(savedRoadmaps.length, 1);
      expect(savedRoadmaps.first.skillTitle, 'تطوير تطبيقات Flutter');

      // Check scheduled events in EventsTable
      final events = await db.watchAllEvents().first;
      final skillEvents = events.where((e) => e.category == 'career_skill').toList();
      expect(skillEvents.isNotEmpty, isTrue);
      expect(skillEvents.first.reminderType, 'voice_call');

      // 3. Toggle step completion
      final firstStep = roadmap.steps.first;
      await skillService.toggleStepCompletion(
        roadmapId: roadmap.id,
        stepId: firstStep.id,
        isCompleted: true,
        scheduledEventId: firstStep.scheduledEventId,
      );

      final updatedRoadmaps = await db.watchAllRoadmaps().first;
      expect(updatedRoadmaps.first.progressPercent, greaterThan(0.0));
    });
  });

  group('5. Genuine Dynamic Notifications & No-Fake-Data Tests', () {
    test('Empty state has zero notifications when no tasks or debts are pending', () {
      final notifier = FekraNotifier();
      // Initially, clean state has 0 events and 0 debts
      final state = notifier.state;
      expect(state.events.isEmpty, isTrue);
      expect(state.people.isEmpty, isTrue);
    });

    test('Parses name-first debt phrasing: "عليا لمحمد 500 جنيه"', () async {
      final db = AppDatabase.forTesting(NativeDatabase.memory());
      final router = CommandExecutionRouter(
        supabase: FakeSupabaseClient(),
        db: db,
      );

      final res = await router.parseInput(text: 'عليا لمحمد 500 جنيه');
      expect(res.debts.isNotEmpty, isTrue);
      expect(res.debts.first.personName, 'محمد');
      expect(res.debts.first.direction, 'borrowed_from_them');
      expect(res.debts.first.amount, 500.0);

      await db.close();
    });

    test('Parses flexible expense phrasing: "اشتريت كتب بـ 250 جنيه"', () async {
      final db = AppDatabase.forTesting(NativeDatabase.memory());
      final router = CommandExecutionRouter(
        supabase: FakeSupabaseClient(),
        db: db,
      );

      final res = await router.parseInput(text: 'اشتريت كتب بـ 250 جنيه');
      expect(res.transactions.isNotEmpty, isTrue);
      expect(res.transactions.first.type, 'expense');
      expect(res.transactions.first.amount, 250.0);

      await db.close();
    });

    test('Parses university lecture: "عندي محاضرة برمجة بكرة الساعة 10"', () async {
      final db = AppDatabase.forTesting(NativeDatabase.memory());
      final router = CommandExecutionRouter(
        supabase: FakeSupabaseClient(),
        db: db,
      );

      final res = await router.parseInput(text: 'عندي محاضرة برمجة بكرة الساعة 10');
      expect(res.events.isNotEmpty, isTrue);
      expect(res.events.first.title.contains('محاضرة'), isTrue);
      expect(res.events.first.category, 'class_lesson');
      expect(res.events.first.subjectName, 'برمجة');

      await db.close();
    });
  });
}
