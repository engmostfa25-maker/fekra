import 'dart:async';
import '../core/money/money_out_rule.dart';
import '../features/goals/goal_deposit_rule.dart';
import 'package:drift/drift.dart' show Value;
import 'package:supabase_flutter/supabase_flutter.dart' show Supabase;
import '../features/sync/chat_sync.dart';
import '../features/sync/cloud_sync.dart';
import '../features/ai_companion/services/local_usage_counter.dart';
import '../features/subscription/entitlement_service.dart';
import '../features/vault/vault_watch_service.dart';
import '../features/skills/services/skill_roadmap_service.dart';
import '../features/people/person_ledger.dart';
import '../features/widget/home_widget_service.dart';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../database/app_database.dart';
import '../features/meals/meal_time_planner.dart';
import '../features/meals/meal_entries.dart';
import '../features/meals/meal_migration.dart';
import '../features/agenda/agenda_expander.dart';
import '../features/agenda/recurrence.dart';
import '../features/agenda/fixed_agenda_entries.dart';
import '../models/fekra_models.dart';
import '../models/kids_models.dart';
import '../features/ai_router/services/utterance_classifier.dart';
import '../services/auth_service.dart';
import '../features/ai_router/models/parsed_command_models.dart';
import '../features/ai_router/services/smart_reminder_service.dart';
import '../features/muslim/models/muslim_settings_model.dart';
import '../features/daily_money/services/daily_money_service.dart';
import '../features/azkar/azkar_models.dart';
import '../features/cycle/cycle_models.dart';
import '../features/dated/dated_models.dart';
import '../features/fasting/fasting_models.dart';
import '../features/health/health_models.dart';
import '../features/health/health_vault_service.dart';
import '../features/study_planner/exam_models.dart';
import '../features/ideas/habit_models.dart';
import '../features/medications/models/medication_models.dart';
import '../features/muslim/models/quran_wird_model.dart';
import '../features/templates/template_models.dart';
import '../features/goal_plan/goal_plan_models.dart';
import '../features/suggestions/gap_finder.dart';
import '../features/suggestions/gap_suggestion_service.dart';

class OfflineVoiceLog {
  final String id;
  final String rawText;
  final DateTime createdAt;

  const OfflineVoiceLog({
    required this.id,
    required this.rawText,
    required this.createdAt,
  });
}

class FekraState {
  final UserProfile profile;
  final AppSettings settings;
  final EmergencyVaultConfig vault;
  final List<FekraEvent> events;
  final List<FekraTransaction> transactions;
  final List<PersonAccount> people;
  final List<CommitmentItem> commitments;
  final List<FreelanceProject> projects;
  final List<SavingsGoal> goals;
  final List<OfflineVoiceLog> offlineVoiceLogs;
  final bool hideBalances;
  final bool isGuest;
  final String authProviderName;

  /// Muslim-mode settings including the confirmed location. Kept inside the
  /// synced state so a reinstall gets them back with the rest of the account.
  final Map<String, dynamic> muslim;

  /// ورد القرآن: مقدار يومي وختمة وورد الأولاد. الحساب كله محلي، والبيانات
  /// بتتخزن مع الحالة المتزامنة عشان ترجع بعد إعادة التثبيت.
  final QuranWird quranWird;

  /// دفتر الأدوية: كل دواء بجرعاته اليومية وسجل ما اتاخد. محلي ومتزامن، ومفيش
  /// أي نداء سيرفر ولا استدعاء موديل.
  final MedicationBook medications;

  /// إعدادات تنبيه «فلوس النهاردة»: مفعّل ولا لأ، والساعة.
  final Map<String, dynamic> dailyMoney;

  /// الامتحانات المسجلة: المادة ويوم الامتحان، عشان العد التنازلي.
  final List<ExamEntry> exams;

  /// العادات: تعريفات + أيام اتعملت، الاتنين بيتزامنوا مع الحساب.
  final List<HabitDef> habits;
  final List<HabitDay> habitDays;

  /// متابعة الدورة الشهرية: آخر بداية وطول الدورة. بيانات خاصة، محلية ومتزامنة
  /// مع الحساب بس.
  final CycleLog? cycle;

  /// أذكار الصباح والمساء: العدّاد النهاردة وإعدادات التذكير.
  final AzkarProgress azkar;

  /// المية والوزن. بيانات صحية: على الجهاز بس ومابتترفعش.
  final WaterLog water;
  final WeightLog weight;

  /// إعدادات تذكير وقت الشاشة: مفعّل ولا لأ، والساعة.
  final Map<String, dynamic> screenTime;

  /// الفواتير والأوراق والمناسبات: كلها عناصر بتاريخ.
  final DatedBook dated;

  /// الصيام: الأيام والقضاء.
  final FastingLog fasting;

  /// قوالب العناصر (مصروف/دخل وميعاد). بتتخزن مع الحالة عشان تتزامن وتشتغل أوفلاين.
  final List<ItemTemplate> templates;

  /// خطط التكاليف المرتبطة بالأهداف الكبيرة (مراحل وبنود).
  final List<GoalPlan> goalPlans;

  /// الأولاد ودروسهم: كل ولد لوحده وكل حصة ليها فلوسها.
  final List<Kid> kids;
  final List<KidLesson> kidLessons;

  /// فيه داتا حقيقية على الجهاز من تشغيل سابق؟ الاسم لوحده مش كفاية لأن جوجل
  /// بتملاه في أي تثبيت جديد.
  bool get hasLocalProfile =>
      profile.specialization.trim().isNotEmpty ||
      profile.profession.trim().isNotEmpty ||
      (profile.avatarUrl ?? '').trim().isNotEmpty ||
      profile.targetSkill.trim().isNotEmpty;

  /// هل نعرض أرقام البروفايل والفلوس؟ لأ قبل ما نسخة الحساب توصل، إلا لو فيه
  /// داتا محلية حقيقية من تشغيل سابق (مستخدم أوفلاين). قبل كده الأرقام بتطلع
  /// صفر غلط.
  bool get dataReady =>
      cloudSynced ||
      hasLocalProfile ||
      transactions.isNotEmpty ||
      profile.monthlySalary != 0;

  /// هل نسخة الحساب نزلت على الجهاز في التشغيل ده؟ علامة على الجهاز بس:
  /// مش بتتخزن ولا بتترفع، وبتستخدم عشان الرئيسية ما تعرضش "0%" في الفريم
  /// الأول قبل ما البروفايل يوصل من السيرفر.
  final bool cloudSynced;

  const FekraState({
    required this.profile,
    required this.settings,
    required this.vault,
    this.events = const [],
    this.transactions = const [],
    this.people = const [],
    this.commitments = const [],
    this.projects = const [],
    this.goals = const [],
    this.offlineVoiceLogs = const [],
    this.hideBalances = false,
    this.isGuest = false,
    this.authProviderName = 'Google',
    this.muslim = const {},
    this.quranWird = const QuranWird(),
    this.medications = const MedicationBook(),
    this.dailyMoney = const {'enabled': true, 'hour': 8, 'minute': 0},
    this.exams = const [],
    this.habits = const [],
    this.habitDays = const [],
    this.cycle,
    this.azkar = const AzkarProgress(),
    this.water = const WaterLog(),
    this.weight = const WeightLog(),
    this.screenTime = const {'enabled': false, 'hour': 20},
    this.dated = const DatedBook(),
    this.fasting = const FastingLog(),
    this.templates = const [],
    this.goalPlans = const [],
    this.kids = const [],
    this.kidLessons = const [],
    this.cloudSynced = false,
    this.clock,
  });

  /// ساعة قابلة للتثبيت: التجارب والصور بتديها وقت ثابت، والتطبيق بيسيبها
  /// فاضية فيستخدم ساعة الموبايل. من غيرها أي رقم "باقي كام يوم" بيتغير كل يوم
  /// والصورة الثابتة بتفشل من غير سبب حقيقي.
  final DateTime Function()? clock;

  DateTime get now => (clock ?? DateTime.now)();

  /// كل حاجة اليوم ده بيشوفها المستخدم: مواعيده، نسخ السلاسل، استثناءاتها،
  /// وقت الشغل، والأكل. دي الحقيقة الوحيدة اللي كل الشاشات والتنبيهات
  /// والفجوات والودجت بيسألوا منها.
  List<FekraEvent> eventsOn(DateTime day) {
    final out = <FekraEvent>[
      ...expandStoredForDay(events, day),
      if (workHoursEntryFor(day, profile) != null)
        workHoursEntryFor(day, profile)!,
    ];

    // الأكل: الخطة بتتولد، والاستثناءات المحفوظة بس هي اللي بتستبدلها.
    for (final meal in mealEntriesFor(
      profile: profile,
      settings: settings,
      transactions: transactions,
      day: day,
      now: now,
    )) {
      final slot = meal.id.split('-')[1];
      final exception = mealExceptionOn(events, slot, day);
      if (exception != null) {
        if (!exception.isSkipped) out.add(exception);
        continue;
      }
      out.add(meal);
    }

    out.sort((a, b) => a.startTime.compareTo(b.startTime));
    return out;
  }

  /// نفس الحقيقة بس لكل يوم في المدى (شامل الطرفين).
  List<FekraEvent> eventsBetween(DateTime from, DateTime to) {
    final out = <FekraEvent>[];
    var day = DateTime(from.year, from.month, from.day);
    final last = DateTime(to.year, to.month, to.day);
    while (!day.isAfter(last)) {
      out.addAll(eventsOn(day));
      day = DateTime(day.year, day.month, day.day + 1);
    }
    out.sort((a, b) => a.startTime.compareTo(b.startTime));
    return out;
  }

  /// مواعيد المستخدم بس (من غير وقت الشغل والأكل)، لو محتاجها حاجة.
  List<FekraEvent> storedEventsOn(DateTime day) =>
      expandStoredForDay(events, day);

  // Computed getters
  double get totalExpenses => transactions
      .where((t) => t.type == TransactionType.expense)
      .fold(0.0, (sum, t) => sum + t.amount);

  /// What left the wallet since the first day of the current month. The
  /// monthly budget is compared against this, not against [totalExpenses]:
  /// an account older than a month was showing every pound it ever spent
  /// against one month's limit.
  double expensesInMonth(DateTime month) => transactions
      .where((t) =>
          t.type == TransactionType.expense &&
          t.date.year == month.year &&
          t.date.month == month.month)
      .fold(0.0, (sum, t) => sum + t.amount);

  double get expensesThisMonth => expensesInMonth(DateTime.now());

  double get totalIncome => transactions
      .where((t) => t.type == TransactionType.income)
      .fold(0.0, (sum, t) => sum + t.amount);

  /// Single source of truth for money locked in savings goals. Everything that
  /// shows or uses "available to spend" subtracts exactly this number.
  double get totalLockedInGoals =>
      goals.fold(0.0, (sum, g) => sum + g.savedAmount);

  /// المتاح زي ما بيتعرض في الواجهة: ممنوع رقم سالب على الشاشة.
  ///
  /// لو الحجز أكبر من الفلوس، المتاح بيتعرض صفر، والمشكلة بتتشرح بالأرقام في
  /// [goalOverReserve] (حجز أكبر من فلوسك) — مش كرصيد سالب.
  double get availableForDisplay => availableBalance < 0 ? 0.0 : availableBalance;

  /// قد إيه الحجز زايد عن الفلوس اللي معاه. صفر لو مفيش زيادة.
  double get goalOverReserve =>
      availableBalance < 0 ? -availableBalance : 0.0;

  /// فيه أساس فلوس في الحساب؟ (راتب متسجل أو دخل).
  ///
  /// من غيره مفيش «متاح» يتقاس عليه: حساب جديد لسه مسجلش دخله لازم يقدر يسجل
  /// مصروفه من غير ما حارس الرصيد يمنعه ومن غير تنبيه أحمر.
  bool get hasMoneyBaseline => profile.monthlySalary > 0 || totalIncome > 0;

  /// قد إيه اللي بيتعرض كزيادة في التنبيه. صفر لو مفيش أساس فلوس.
  double get overReserveForDisplay =>
      hasMoneyBaseline && availableBalance < 0 ? -availableBalance : 0.0;

  /// إجمالي الفلوس زي ما بيتعرض: صفر بدل سالب.
  double get moneyForDisplay => totalMoney < 0 ? 0.0 : totalMoney;

  /// Total money before goals take their share.
  double get totalMoney => profile.monthlySalary + totalIncome - totalExpenses;

  /// What is really free to spend. It can be negative: when the money set
  /// aside in goals is more than the account holds, the customer needs to see
  /// the shortfall, not a zero that hides it. Clamping here used to print
  /// "إجمالي فلوسك 36,357 | منها 57,000 محجوزة | المتاح 0" — a contradiction.
  double get availableBalance => totalMoney - totalLockedInGoals;

  double get totalCommitments => commitments
      .where((c) => c.isActive)
      .fold(0.0, (sum, c) => sum + c.monthlyAmount);

  double get totalGoalReserved =>
      goals.fold(0.0, (sum, g) => sum + g.monthlyAllocation);

  double get realSurplus {
    final surplus = availableBalance - totalCommitments - totalGoalReserved;
    return surplus > 0 ? surplus : 0.0;
  }

  /// رقم «فلوس النهاردة» من نفس داتا المستخدم، عشان الشاشة والتنبيه يقولوا
  /// نفس الرقم بالظبط.
  DailyMoneyPlan get dailyMoneyPlan => DailyMoneyService.planFor(
        available: availableBalance,
        commitments: commitments,
        transactions: transactions,
        salaryDay: profile.salaryDay,
        now: now,
      );

  int get daysUntilNextSalary {
    final now = this.now;
    final salDay = profile.salaryDay.clamp(1, 28);
    var target = DateTime(now.year, now.month, salDay);
    if (target.isBefore(now)) {
      target = DateTime(now.year, now.month + 1, salDay);
    }
    final diff = target.difference(now).inDays;
    return diff > 0 ? diff : 1;
  }

  double get safeDailySpend {
    final days = daysUntilNextSalary;
    if (days <= 0) return realSurplus;
    return realSurplus / days;
  }

  double get totalOwedToYou => people
      .where((p) => p.netBalance > 0)
      .fold(0.0, (sum, p) => sum + p.netBalance);

  double get totalYouOwe => people
      .where((p) => p.netBalance < 0)
      .fold(0.0, (sum, p) => sum + p.netBalance.abs());

  double get peopleNetTotal => totalOwedToYou - totalYouOwe;

  int get owedPeopleCount => people.where((p) => p.netBalance > 0).length;

  FekraState copyWith({
    UserProfile? profile,
    AppSettings? settings,
    EmergencyVaultConfig? vault,
    List<FekraEvent>? events,
    List<FekraTransaction>? transactions,
    List<PersonAccount>? people,
    List<CommitmentItem>? commitments,
    List<FreelanceProject>? projects,
    List<SavingsGoal>? goals,
    List<OfflineVoiceLog>? offlineVoiceLogs,
    bool? hideBalances,
    bool? isGuest,
    String? authProviderName,
    Map<String, dynamic>? muslim,
    QuranWird? quranWird,
    MedicationBook? medications,
    Map<String, dynamic>? dailyMoney,
    List<ExamEntry>? exams,
    List<HabitDef>? habits,
    List<HabitDay>? habitDays,
    CycleLog? cycle,
    AzkarProgress? azkar,
    WaterLog? water,
    WeightLog? weight,
    Map<String, dynamic>? screenTime,
    DatedBook? dated,
    FastingLog? fasting,
    List<ItemTemplate>? templates,
    List<GoalPlan>? goalPlans,
    List<Kid>? kids,
    List<KidLesson>? kidLessons,
    bool? cloudSynced,
  }) {
    return FekraState(
      profile: profile ?? this.profile,
      settings: settings ?? this.settings,
      vault: vault ?? this.vault,
      events: events ?? this.events,
      transactions: transactions ?? this.transactions,
      people: people ?? this.people,
      commitments: commitments ?? this.commitments,
      projects: projects ?? this.projects,
      goals: goals ?? this.goals,
      offlineVoiceLogs: offlineVoiceLogs ?? this.offlineVoiceLogs,
      hideBalances: hideBalances ?? this.hideBalances,
      isGuest: isGuest ?? this.isGuest,
      authProviderName: authProviderName ?? this.authProviderName,
      muslim: muslim ?? this.muslim,
      quranWird: quranWird ?? this.quranWird,
      medications: medications ?? this.medications,
      dailyMoney: dailyMoney ?? this.dailyMoney,
      exams: exams ?? this.exams,
      habits: habits ?? this.habits,
      habitDays: habitDays ?? this.habitDays,
      cycle: cycle ?? this.cycle,
      azkar: azkar ?? this.azkar,
      water: water ?? this.water,
      weight: weight ?? this.weight,
      screenTime: screenTime ?? this.screenTime,
      dated: dated ?? this.dated,
      fasting: fasting ?? this.fasting,
      templates: templates ?? this.templates,
      goalPlans: goalPlans ?? this.goalPlans,
      kids: kids ?? this.kids,
      kidLessons: kidLessons ?? this.kidLessons,
      cloudSynced: cloudSynced ?? this.cloudSynced,
    );
  }
}

class FekraNotifier extends StateNotifier<FekraState> {
  static const String _storageKey = 'fekra_app_state_v1';
  bool _hasHydrated = false;

  /// آخر عملية اتضافت: بتمنع إن نفس الأمر يتنفذ مرتين (دبل تاتش أو إعادة إرسال).
  String? _lastAddSignature;
  DateTime? _lastAddAt;
  static const Duration _duplicateWindow = Duration(milliseconds: 800);

  FekraNotifier()
      : super(
          FekraState(
            profile: const UserProfile(
              fullName: '',
              profession: '',
              currency: 'ج.م',
              monthlySalary: 0,
              salaryDay: 1,
              isFreelance: false,
              workDays: ['الأحد', 'الإثنين', 'الثلاثاء', 'الأربعاء', 'الخميس'],
              workStartHour: 9,
              workEndHour: 17,
              targetSkill: '',
              vacationStudyMinutes: 90,
            ),
            settings: AppSettings(
              lastSyncTime: DateTime.now(),
            ),
            vault: const EmergencyVaultConfig(
              enabled: false,
              trustedName: '',
              trustedPhone: '',
              trustedEmail: '',
              inactivityDays: 60,
            ),
            events: const [],
            transactions: const [],
            people: const [],
            commitments: const [],
            projects: const [],
            goals: const [],
            offlineVoiceLogs: const [],
          ),
        );

  /// Hydrate state from SharedPreferences and merge persisted Drift DB rows on app startup.
  AppDatabase? _db;

  /// Skills live in the local database, so the account snapshot carries a
  /// copy of them. These two lists are that copy, refreshed whenever the
  /// database changes and restored into the database after a pull.
  List<Map<String, dynamic>> _skills = [];
  List<Map<String, dynamic>> _skillSteps = [];

  Future<void> hydrateFromLocalAndDb([AppDatabase? db]) async {
    if (_hasHydrated) return;
    _hasHydrated = true;
    _db = db;

    try {
      final prefs = await SharedPreferences.getInstance();
      _prefs = prefs;
      _localSeq = prefs.getInt(CloudSync.localSeqKey) ?? 0;
      // علامة أول التشغيل: أي حفظ بعد النقطة دي يبقى أحدث من أي نسخة سيرفر،
      // مهما كانت ساعة الموبايل.
      unawaited(prefs.setInt(CloudSync.sessionStartSeqKey, _localSeq));
      final rawJson = prefs.getString(_storageKey);
      if (rawJson != null && rawJson.isNotEmpty) {
        final map = jsonDecode(rawJson) as Map<String, dynamic>;
        state = _decodeState(map);
        // "Hide balances by default": start every launch with balances hidden.
        if (state.settings.privacyMaskDefault)
          state = state.copyWith(hideBalances: true);
      }
    } catch (e) {
      debugPrint('FekraNotifier SharedPreferences hydrate warning: $e');
    }

    if (db != null) {
      await _mergeDriftRows(db);
      await importLegacyPeople(db);
      await _loadSkillsFromDb(db);
      // A roadmap or a step changed: refresh the account copy.
      SkillRoadmapService.onChanged = () async {
        final local = _db;
        if (local == null) return;
        await _loadSkillsFromDb(local);
        _setStateAndPersist(state);
      };
    }
    _syncReminders(state);
    // The server owns the paid plan; adopt its answer once we can reach it.
    unawaited(refreshEntitlement());
    // Report the device-side free replies counted since the last report.
    unawaited(LocalUsageCounter.flush());
  }

  /// Ask the server what plan this account has and adopt that answer.
  /// If the server cannot be reached the local value is kept untouched, so an
  /// offline paying user does not lose Pro by opening the app without network.
  Future<void> refreshEntitlement() async {
    final snap = await EntitlementService.fetch();
    if (snap == null) return;
    if (state.settings.isPro == snap.active &&
        state.settings.proExpiresAt == snap.expiresAt) {
      return;
    }
    updateSettings(state.settings.copyWith(
      isPro: snap.active,
      proExpiresAt: snap.expiresAt,
      clearProExpiresAt: !snap.active || snap.expiresAt == null,
    ));
  }

  /// Merge rows that only exist in the local Drift database into [state].
  Future<void> _mergeDriftRows(AppDatabase db) async {
    try {
      final dbEvents = await db.select(db.eventsTable).get();
      final dbTxs = await db.select(db.transactionsTable).get();
      final dbPeople = await db.select(db.peopleTable).get();

      final existingEventIds = state.events.map((e) => e.id).toSet();
      final mergedEvents = List<FekraEvent>.from(state.events);
      for (final row in dbEvents) {
        if (!existingEventIds.contains(row.id) &&
            !mergedEvents.any(
                (e) => e.title == row.title && e.startTime == row.startTime)) {
          mergedEvents.add(FekraEvent(
            id: row.id,
            title: row.title,
            type: eventTypeForStored(row.category, title: row.title),
            startTime: row.startTime,
            endTime: row.endTime,
            isCompleted: row.isCompleted,
          ));
        }
      }

      final existingTxIds = state.transactions.map((t) => t.id).toSet();
      final mergedTxs = List<FekraTransaction>.from(state.transactions);
      for (final row in dbTxs) {
        if (!existingTxIds.contains(row.id) &&
            !mergedTxs.any((t) =>
                t.amount == row.amount &&
                t.description == (row.note ?? '') &&
                t.date == row.transactionDate)) {
          mergedTxs.add(FekraTransaction(
            id: row.id,
            type: row.type == 'income'
                ? TransactionType.income
                : TransactionType.expense,
            amount: row.amount,
            category: row.category,
            description: row.note ?? '',
            date: row.transactionDate,
          ));
        }
      }

      final existingPeopleNames =
          state.people.map((p) => p.name.trim()).toSet();
      final mergedPeople = List<PersonAccount>.from(state.people);
      for (final row in dbPeople) {
        if (!existingPeopleNames.contains(row.fullName.trim())) {
          mergedPeople.add(PersonAccount(
            id: row.id,
            name: row.fullName,
            phone: row.phone ?? '',
            relationTag: 'معارف',
            netBalance: row.netBalance,
          ));
        }
      }

      state = state.copyWith(
        events: mergedEvents,
        transactions: mergedTxs,
        people: mergedPeople,
      );
    } catch (e) {
      debugPrint('FekraNotifier Drift hydrate warning: $e');
    }
  }

  /// Re-read Drift after a flow wrote events directly to the database, so
  /// they show in state and are included in the next cloud push.
  Future<void> refreshFromDb(AppDatabase db) async {
    final before = state;
    await _mergeDriftRows(db);
    await _loadSkillsFromDb(db);
    if (!identical(before, state)) _setStateAndPersist(state);
  }

  /// Reads the skill roadmaps and steps from the local database into the
  /// snapshot copy that goes to the account.
  Future<void> _loadSkillsFromDb(AppDatabase db) async {
    try {
      final roadmaps = await db.select(db.skillRoadmapsTable).get();
      final steps = await db.select(db.skillStepsTable).get();
      _skills = [
        for (final r in roadmaps)
          {
            'id': r.id,
            'skillTitle': r.skillTitle,
            'currentLevel': r.currentLevel,
            'dailyMinutes': r.dailyMinutes,
            'targetWeeks': r.targetWeeks,
            'preferredAnchor': r.preferredAnchor,
            'progressPercent': r.progressPercent,
            'createdAt': r.createdAt.toIso8601String(),
          }
      ];
      _skillSteps = [
        for (final s in steps)
          {
            'id': s.id,
            'roadmapId': s.roadmapId,
            'weekNumber': s.weekNumber,
            'stepOrder': s.stepOrder,
            'title': s.title,
            'description': s.description,
            'resourcePlatform': s.resourcePlatform,
            'resourceSearchQuery': s.resourceSearchQuery,
            'customUrl': s.customUrl,
            'isCompleted': s.isCompleted,
          }
      ];
    } catch (e) {
      debugPrint('FekraNotifier skill snapshot warning: $e');
    }
  }

  /// Writes the account's roadmaps and steps into the local database. Only
  /// fills in what is missing or behind; never removes a local row, and never
  /// drops the link between a step and its scheduled event.
  Future<void> _writeSkillsToDb(
    AppDatabase db,
    List<Map<String, dynamic>> skills,
    List<Map<String, dynamic>> steps,
  ) async {
    try {
      for (final m in skills) {
        final id = m['id']?.toString() ?? '';
        if (id.isEmpty) continue;
        await db.into(db.skillRoadmapsTable).insertOnConflictUpdate(
              SkillRoadmapsTableCompanion.insert(
                id: id,
                userId: Value(Supabase.instance.client.auth.currentUser?.id),
                skillTitle: m['skillTitle']?.toString() ?? 'مهارة',
                currentLevel:
                    Value(m['currentLevel']?.toString() ?? 'beginner'),
                dailyMinutes: Value((m['dailyMinutes'] as num?)?.toInt() ?? 60),
                targetWeeks: Value((m['targetWeeks'] as num?)?.toInt() ?? 4),
                preferredAnchor:
                    Value(m['preferredAnchor']?.toString() ?? 'evening'),
                progressPercent:
                    Value((m['progressPercent'] as num?)?.toDouble() ?? 0),
                createdAt: Value(
                  DateTime.tryParse(m['createdAt']?.toString() ?? '') ??
                      DateTime.now(),
                ),
              ),
            );
      }
      final existing = {
        for (final s in await db.select(db.skillStepsTable).get()) s.id: s
      };
      for (final m in steps) {
        final id = m['id']?.toString() ?? '';
        final roadmapId = m['roadmapId']?.toString() ?? '';
        if (id.isEmpty || roadmapId.isEmpty) continue;
        await db.into(db.skillStepsTable).insertOnConflictUpdate(
              SkillStepsTableCompanion.insert(
                id: id,
                roadmapId: roadmapId,
                weekNumber: (m['weekNumber'] as num?)?.toInt() ?? 1,
                stepOrder: (m['stepOrder'] as num?)?.toInt() ?? 1,
                title: m['title']?.toString() ?? '',
                description: m['description']?.toString() ?? '',
                resourcePlatform:
                    Value(m['resourcePlatform']?.toString() ?? 'YouTube'),
                resourceSearchQuery: m['resourceSearchQuery']?.toString() ?? '',
                customUrl: Value(m['customUrl']?.toString()),
                isCompleted: Value(m['isCompleted'] == true),
                scheduledEventId: Value(existing[id]?.scheduledEventId),
              ),
            );
      }
    } catch (e) {
      debugPrint('FekraNotifier skill restore warning: $e');
    }
  }

  /// Arm the work-shift and nightly alerts again, for example after the phone
  /// moved to another time zone.
  void resyncReminders() => _syncReminders(state);

  static String _mealDayKey(DateTime d) =>
      '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  /// مواعيد الأكل: بتتولد من اللي التطبيق عارفه، مش بتتحفظ كمواعيد.
  /// هنا بس بنظبط تنبيهات الأسبوع الجاي، عشان التنبيهات لازم تتحجز مقدمًا
  /// (النظام عنده جدول)، لكن ده مش مصدر الحقيقة: الشاشات بتقرأ من eventsOn.
  Future<void> syncMealPlan({bool force = false}) async {
    final s = state;
    if (!s.settings.mealsEnabled) return;
    final today = DateTime.now();
    final dayKeyToday = _mealDayKey(today);
    if (!force && s.settings.mealsMaterializedFor == dayKeyToday) return;

    final entries = mealEntriesBetween(
      profile: s.profile,
      settings: s.settings,
      transactions: s.transactions,
      from: today,
      to: today.add(const Duration(days: 7)),
      now: today,
    );

    _setStateAndPersist(state.copyWith(
      settings: s.settings.copyWith(mealsMaterializedFor: dayKeyToday),
    ));

    for (final ev in entries) {
      if (ev.startTime.isBefore(today)) continue;
      try {
        await SmartReminderService.scheduleEventNotifications(ParsedEventItem(
          id: ev.id,
          title: ev.title,
          category: 'meal',
          startTime: ev.startTime,
          durationMinutes: 30,
          reminderType: 'notification',
        ));
      } catch (e) {
        debugPrint('meal reminder schedule failed: $e');
      }
    }
  }

  /// تأجيل وجبة: بيحرّك الميعاد نفسه (مش التنبيه بس) وبيعيد ضبط تذكيره.
  void postponeMeal(String eventId, int minutes) {
    final match = state.events.where((e) => e.id == eventId);
    if (match.isEmpty) return;
    final ev = match.first;
    rescheduleEvent(eventId, ev.startTime.add(Duration(minutes: minutes)));
    final moved = state.events.where((e) => e.id == eventId);
    if (moved.isEmpty) return;
    final m = moved.first;
    SmartReminderService.scheduleEventNotifications(ParsedEventItem(
      id: m.id,
      title: m.title,
      category: 'meal',
      startTime: m.startTime,
      durationMinutes: 30,
      reminderType: 'notification',
    )).catchError(
        (Object e) => debugPrint('meal postpone reminder failed: $e'));
  }

  /// Store the muslim-mode settings in the synced state.
  void setMuslim(Map<String, dynamic> json) {
    if (jsonEncode(state.muslim) == jsonEncode(json)) return;
    _setStateAndPersist(state.copyWith(muslim: json));
    // Prayer times are part of what a free stretch may not touch, so a change
    // to them (a new city, Muslim mode on or off) re-plans the suggestion.
    _syncGapSuggestion(state);
  }

  /// بيحفظ ورد القرآن (أو ورد ابن) في الحالة المتزامنة، وبيعيد جدولة تنبيه
  /// الورد على نفس الساعة المختارة. [reminderBody] هو نص الإشعار اللي الشاشة
  /// بتحسبه من المصحف، ولو مش موجود بنستخدم نص عام.
  void setQuranWird(QuranWird wird, {String? reminderBody}) {
    _setStateAndPersist(state.copyWith(quranWird: wird));
    SmartReminderService.syncQuranWirdReminder(
      enabled: wird.enabled && wird.reminderEnabled,
      hour: wird.reminderHour,
      minute: wird.reminderMinute,
      body: reminderBody,
    ).catchError((Object e) => debugPrint('quran wird reminder failed: $e'));
  }

  /// بيحفظ دفتر الأدوية ويعيد جدولة منبهات الجرعات على نفس المواعيد.
  void setMedications(MedicationBook book) {
    _setStateAndPersist(state.copyWith(medications: book));
    final alarms = <MedAlarmSpec>[
      for (final plan in book.active)
        for (final time in plan.times)
          MedAlarmSpec(planId: plan.id, name: plan.name, amount: plan.amount, time: time),
    ];
    SmartReminderService.syncMedicationAlarms(alarms)
        .catchError((Object e) => debugPrint('medication alarms failed: $e'));
  }

  /// تأجيل جرعة: تنبيه واحد كمان بعد [minutes] دقيقة، من غير ما يتغيّر جدول اليوم.
  void snoozeMedicationDose(MedAlarmSpec alarm, {int minutes = 10}) {
    SmartReminderService.scheduleMedicationSnooze(alarm, minutes: minutes)
        .catchError((Object e) => debugPrint('medication snooze failed: $e'));
  }

  /// بيحفظ إعدادات تنبيه «فلوس النهاردة» ويعيد جدولته بالرقم الحالي.
  void setDailyMoneyAlert({required bool enabled, required int hour, required int minute}) {
    final next = Map<String, dynamic>.from(state.dailyMoney)
      ..['enabled'] = enabled
      ..['hour'] = hour
      ..['minute'] = minute;
    _setStateAndPersist(state.copyWith(dailyMoney: next));
    final plan = state.dailyMoneyPlan;
    final body =
        'تقدر تصرف النهاردة ${plan.perDay.round()} ${state.profile.currency}، باقي ${plan.daysLeft} يوم للقبض.';
    SmartReminderService.syncDailyMoneyAlert(
      enabled: enabled,
      hour: hour,
      minute: minute,
      body: body,
    ).catchError((Object e) => debugPrint('daily money alert failed: $e'));
  }

  /// بيحفظ الامتحانات المسجلة في الحالة المتزامنة.
  void setExams(List<ExamEntry> exams) {
    _setStateAndPersist(state.copyWith(exams: exams));
  }

  /// العادات بتتزامن مع الحساب زي باقي الداتا: تعريفات + أيام.
  void setHabits(List<HabitDef> habits, List<HabitDay> days) {
    _setStateAndPersist(state.copyWith(habits: habits, habitDays: days));
  }

  void addHabit(String title) {
    final t = title.trim();
    if (t.isEmpty) return;
    final id = 'hb${DateTime.now().microsecondsSinceEpoch}';
    setHabits([...state.habits, HabitDef(id: id, title: t)], state.habitDays);
  }

  /// تعلّم/تشيل اليوم. اليوم بيتحفظ كسجل بمفتاح habitId|day.
  void toggleHabitDay(String habitId, DateTime day) {
    final d = DateTime(day.year, day.month, day.day);
    final key = HabitDay.idFor(habitId, d);
    final exists = state.habitDays.any((h) => h.id == key);
    final next = exists
        ? state.habitDays.where((h) => h.id != key).toList()
        : [...state.habitDays, HabitDay(habitId: habitId, day: d)];
    _setStateAndPersist(state.copyWith(habitDays: next));
  }

  void removeHabit(String habitId) {
    setHabits(
      state.habits.where((h) => h.id != habitId).toList(),
      state.habitDays.where((h) => h.habitId != habitId).toList(),
    );
  }

  /// بيحفظ متابعة الدورة في الحالة المتزامنة.
  void setCycle(CycleLog log) {
    _setStateAndPersist(state.copyWith(cycle: log));
  }

  /// بيحفظ عدّاد الأذكار وإعدادات التذكير، ويعيد جدولة تنبيهي الصبح والمساء.
  void setAzkar(AzkarProgress next) {
    _setStateAndPersist(state.copyWith(azkar: next));
    SmartReminderService.syncAzkarReminders(
      morningEnabled: next.morningReminder,
      morningHour: next.morningHour,
      morningMinute: next.morningMinute,
      eveningEnabled: next.eveningReminder,
      eveningHour: next.eveningHour,
      eveningMinute: next.eveningMinute,
    ).catchError((Object e) => debugPrint('azkar reminders failed: $e'));
  }

  /// بيحفظ سجل المية (على الجهاز، مابيت رفعش للسحابة).
  void setWater(WaterLog next) {
    _setStateAndPersist(state.copyWith(water: next));
  }

  /// بيحفظ قراءة الوزن (على الجهاز، مابيت رفعش للسحابة).
  void setWeight(WeightLog next) {
    _setStateAndPersist(state.copyWith(weight: next));
  }

  /// بيحفظ إعداد تذكير وقت الشاشة ويعيد جدولته.
  void setScreenTimeReminder({required bool enabled, required int hour}) {
    final next = Map<String, dynamic>.from(state.screenTime)
      ..['enabled'] = enabled
      ..['hour'] = hour;
    _setStateAndPersist(state.copyWith(screenTime: next));
    SmartReminderService.syncScreenTimeReminder(enabled: enabled, hour: hour)
        .catchError((Object e) => debugPrint('screen time reminder failed: $e'));
  }

  /// بيحفظ الفواتير والأوراق والمناسبات، ويعيد جدولة تنبيهات الاستحقاق.
  void setDated(DatedBook book) {
    _setStateAndPersist(state.copyWith(dated: book));
    SmartReminderService.syncDatedReminders(book.items)
        .catchError((Object e) => debugPrint('dated reminders failed: $e'));
  }

  /// بيحفظ سجل الصيام.
  void setFasting(FastingLog next) {
    _setStateAndPersist(state.copyWith(fasting: next));
  }

  /// خطّاف للاختبارات: بيخلي إعادة ضبط التنبيهات تفشل عمدًا، عشان نتأكد إن
  /// الحفظ اللي جه معاها بيحصل برضه.
  @visibleForTesting
  static void Function()? debugReminderFailure;

  void _syncReminders(FekraState s) {
    debugReminderFailure?.call();
    SmartReminderService.setQuietHours(
      s.settings.quietHoursEnabled ? s.settings.quietStartHour : null,
      s.settings.quietEndHour,
    );
    SmartReminderService.scheduleWorkShifts(
      workDays: s.profile.workDays,
      startHour: s.profile.workStartHour,
      endHour: s.profile.workEndHour,
    );
    SmartReminderService.setEventLeadMinutes(s.settings.eventReminderMinutes);
    SmartReminderService.syncNightlyReview(
      enabled: s.settings.nightlyCheckIn,
      hour: s.settings.nightlyHour,
    );
    _syncGapSuggestion(s);
    SmartReminderService.syncKidLessons(lessons: s.kidLessons, kids: s.kids);
    SmartReminderService.setWorkFocus(
      enabled: s.settings.workFocusMode,
      workStartHour: s.profile.workStartHour,
      workEndHour: s.profile.workEndHour,
      workDays: s.profile.workDays,
    );
    CloudSync.wifiOnly = s.settings.wifiOnlySync;

    // Subscription radar: group recurring subscriptions, next renewal is one
    // month after the latest charge of each.
    final recurring = <String, FekraTransaction>{};
    for (final t in s.transactions.where((t) => t.isRecurringSub)) {
      final key = '${t.category}|${t.description}|${t.amount}';
      final prev = recurring[key];
      if (prev == null || t.date.isAfter(prev.date)) recurring[key] = t;
    }
    final subs = recurring.values
        .map((t) => (
              id: t.id,
              title: t.description.isNotEmpty ? t.description : t.category,
              amount: t.amount,
              nextRenewal: DateTime(t.date.year, t.date.month + 1, t.date.day),
            ))
        .toList();
    SmartReminderService.syncSubscriptionRadar(
      enabled: s.settings.subRadarEnabled,
      daysBefore: s.settings.subRadarDays,
      subs: subs,
    );
    SmartReminderService.syncSalaryReminder(
      enabled: s.settings.autoSalaryEnabled,
      salaryDay: s.profile.salaryDay,
      monthlySalary: s.profile.monthlySalary,
      currency: s.profile.currency,
    );
  }

  void _setStateAndPersist(FekraState nextState) {
    final before = state;
    final p = state.profile;
    final n = nextState.profile;
    final workChanged = p.workStartHour != n.workStartHour ||
        p.workEndHour != n.workEndHour ||
        p.workDays.join(',') != n.workDays.join(',');
    final agendaChanged =
        _agendaSignature(state.events) != _agendaSignature(nextState.events);
    state = nextState;
    // الحفظ الأول. تعديل ساعات العمل هو الوحيد اللي بيعدّي على _syncReminders
    // قبل الحفظ، وأي استثناء هناك كان بيخلّي التعديل في الذاكرة بس: يقفل
    // الموبايل ويفتحه يلاقي القيمة رجعت زي ما كانت.
    _persistState(nextState);
    // المزامنة الصحية بتشتغل في الخلفية بعد ما الشاشة تفتح، ومش بتوقف أي
    // حاجة. لو الحساب لسه بيحمّل، بنستنى (cloudSynced).
    if (before != nextState && healthChanged(before, nextState) && state.cloudSynced) {
      unawaited(_pushHealth(nextState));
    }
    try {
      if (workChanged) {
        _syncReminders(nextState);
      } else if (agendaChanged) {
        // The evening suggestion offers tomorrow's free stretch, so it is only
        // as good as the agenda it was computed from.
        _syncGapSuggestion(nextState);
      }
    } catch (e) {
      debugPrint('Reminder re-arm after a save failed: $e');
    }
    unawaited(HomeWidgetService.update(nextState));
  }

  /// بيبعت الجزء الصحي من الحالة للسيرفر مشفّر. لو مفيش نت أو مفيش حساب
  /// بيسكت، والجهاز بيفضل هو المصدر.
  Future<void> _pushHealth(FekraState s) async {
    // جهاز مفيهوش أي داتا صحية مابيرفعش نسخة فاضية فوق نسخة السيرفر. من غير
    // الحاجز ده، موبايل جديد فشل في تحميل الخزنة (نت مقطوع في أول ثانية) كان
    // بيمسح دوا وسجل الدورة من على الحساب.
    if (!hasLocalHealth(s)) return;
    try {
      await HealthVaultService().save(healthPayloadOf(s));
    } catch (e) {
      debugPrint('Health vault save failed: $e');
    }
  }

  /// مزامنة الخزنة الصحية في الخلفية: بتتنادى بعد ما البروفايل يبقى جاهز،
  /// وعمرها ما بتوقف الشاشة. مهلتها ٥ ثواني ولو فشلت بنكمل من غيرها.
  Future<void> syncHealthVaultInBackground() async {
    if (!state.cloudSynced) return;
    await restoreHealthFromVault();
    if (state.cloudSynced) await _pushHealth(state);
  }

  /// استرجاع على موبايل جديد: لو الجهاز مفيهوش داتا صحية، بياخد نسخة السيرفر.
  /// لو فيه داتا محلية، الجهاز بيكسب ومش بنلمس حاجة.
  Future<bool> restoreHealthFromVault() async {
    try {
      final payload = await HealthVaultService().load();
      if (payload == null) return false;
      // مفتاح مفتاح: اللي الجهاز عنده بيفضل، واللي فاضي بيتكمّل من السيرفر.
      final missing = missingHealthFrom(state, payload);
      if (missing.isEmpty) return false;
      _setStateAndPersist(applyHealthPayload(state, missing));
      return true;
    } catch (e) {
      debugPrint('Health vault load failed: $e');
      return false;
    }
  }

  SharedPreferences? _prefs;

  /// طابور كتابة للنسخة المحلية، للنداءات اللي بتحصل قبل ما الـprefs تجهز.
  ///
  /// السبب الأصلي للمشكلة: _persistState كانت async وبتتنادى من غير await،
  /// فحفظين ورا بعض (ساعات العمل، وبعدها أيام الإجازة، وبعدهم قفل التطبيق)
  /// كانوا بيكتبوا على التخزين من غير ترتيب مضمون، والنسخة الأقدم كانت ممكن
  /// توصل آخر حاجة وتكتب فوق الأحدث. المستخدم بيظبط تلات حاجات، يقفل التطبيق
  /// ويفتحه يلاقيهم رجعوا زي ما كانوا.
  ///
  /// الحل: الكاتب بيكتب على طول بنفس الترتيب اللي الكود بينده بيه، من غير أي
  /// await قبله. الـprefs بتحدّث نسختها في الذاكرة في نفس اللحظة، فآخر نداء
  /// هو دايمًا اللي بيفضل. الطابور بيمسك بس الحالة اللي لسه محصلش لها hydrate.
  Future<void> _writeQueue = Future<void>.value();

  /// بيزيد مع كل حفظ محلي. المزامنة بتقارن بيه بدل ساعة الموبايل.
  int _localSeq = 0;

  void _writeLocalState(String payload, String atIso) {
    _localSeq++;
    final seq = _localSeq;
    final prefs = _prefs;
    if (prefs == null) {
      _writeQueue = _writeQueue.then((_) async {
        try {
          final late = await SharedPreferences.getInstance();
          _prefs = late;
          await late.setString(_storageKey, payload);
          await late.setString('fekra_state_local_at', atIso);
          await late.setInt(CloudSync.localSeqKey, seq);
        } catch (e) {
          debugPrint('State persist failed: $e');
        }
      });
      return;
    }
    try {
      unawaited(prefs.setString(_storageKey, payload));
      unawaited(prefs.setString('fekra_state_local_at', atIso));
      unawaited(prefs.setInt(CloudSync.localSeqKey, seq));
    } catch (e) {
      // Safe no-op in pure unit tests without widget binding. We log it: a
      // silent failure here is a change the user made and lost.
      debugPrint('State persist failed: $e');
    }
  }

  Future<void> _persistState(FekraState snapshot) async {
    // الـpayload بيتاخد هنا على طول، فالكتابة بتاعة الحالة دي هي حالتها هي.
    _writeLocalState(
      jsonEncode(_encodeState(snapshot)),
      DateTime.now().toUtc().toIso8601String(),
    );
    if (kEnableCloudSync) {
      // Never a blind push: the cloud copy is read, merged with this device
      // and only then written back.
      CloudSync.scheduleSync(() => _encodeState(state), _applyCloudState);
    }
  }

  /// Applies a merged snapshot coming from the cloud.
  Future<void> _applyCloudState(Map<String, dynamic> merged) async {
    state = _decodeState(merged);
    if (state.people.isNotEmpty) {
      state = state
          .copyWith(people: [for (final p in state.people) _rebalanced(p)]);
    }
    final db = _db;
    if (db != null) {
      final cloudSkills = (merged['skills'] as List? ?? [])
          .whereType<Map>()
          .map((m) => Map<String, dynamic>.from(m))
          .toList();
      final cloudSteps = (merged['skillSteps'] as List? ?? [])
          .whereType<Map>()
          .map((m) => Map<String, dynamic>.from(m))
          .toList();
      if (cloudSkills.isNotEmpty || cloudSteps.isNotEmpty) {
        await _writeSkillsToDb(db, cloudSkills, cloudSteps);
      }
      await _loadSkillsFromDb(db);
    }
    _writeLocalState(
      jsonEncode(_encodeState(state)),
      DateTime.now().toUtc().toIso8601String(),
    );
  }

  /// خطّاف اختبار: بيشفّر الحالة زي ما التخزين والسحابة بيعملوا بالظبط،
  /// عشان نتأكد إن السلاسل والاستثناءات بتعدّي من غير ما تضيع.
  @visibleForTesting
  Map<String, dynamic> debugEncodeState(FekraState s) => _encodeState(s);

  @visibleForTesting
  FekraState debugDecodeState(Map<String, dynamic> map) => _decodeState(map);

  Map<String, dynamic> _encodeState(FekraState s) => {
        'hideBalances': s.hideBalances,
        'isGuest': s.isGuest,
        'authProviderName': s.authProviderName,
        'muslim': s.muslim,
        'quranWird': s.quranWird.toJson(),
        'medications': s.medications.toJson(),
        'dailyMoney': s.dailyMoney,
        'exams': s.exams.map((e) => e.toJson()).toList(),
        'habits': s.habits.map((h) => h.toJson()).toList(),
        'habitDays': s.habitDays.map((d) => d.toJson()).toList(),
        'cycle': s.cycle?.toJson(),
        'azkar': s.azkar.toJson(),
        'water': s.water.toJson(),
        'weight': s.weight.toJson(),
        'screenTime': s.screenTime,
        'dated': s.dated.toJson(),
        'fasting': s.fasting.toJson(),
        'templates': s.templates.map((t) => t.toJson()).toList(),
        'goalPlans': s.goalPlans.map((p) => p.toJson()).toList(),
        'kids': s.kids.map((k) => k.toJson()).toList(),
        'kidLessons': s.kidLessons.map((l) => l.toJson()).toList(),
        'profile': {
          'fullName': s.profile.fullName,
          'profession': s.profile.profession,
          'currency': s.profile.currency,
          'monthlySalary': s.profile.monthlySalary,
          'salaryDay': s.profile.salaryDay,
          'isFreelance': s.profile.isFreelance,
          'workDays': s.profile.workDays,
          'workStartHour': s.profile.workStartHour,
          'workEndHour': s.profile.workEndHour,
          'targetSkill': s.profile.targetSkill,
          'vacationStudyMinutes': s.profile.vacationStudyMinutes,
          'avatarUrl': s.profile.avatarUrl,
          'specialization': s.profile.specialization,
          'graduationYear': s.profile.graduationYear,
          'yearsExperience': s.profile.yearsExperience,
          'cvPath': s.profile.cvPath,
          'cvFileName': s.profile.cvFileName,
          'educationStage': s.profile.educationStage,
        },
        'settings': {
          'autoSalaryEnabled': s.settings.autoSalaryEnabled,
          'monthlyBudgetLimit': s.settings.monthlyBudgetLimit,
          'categories': s.settings.categories,
          'smsAutoSync': s.settings.smsAutoSync,
          'smsPermissionActive': s.settings.smsPermissionActive,
          'allowedBanks': s.settings.allowedBanks,
          'subRadarEnabled': s.settings.subRadarEnabled,
          'subRadarDays': s.settings.subRadarDays,
          'privacyMaskDefault': s.settings.privacyMaskDefault,
          'billSplitRounding': s.settings.billSplitRounding,
          'voiceDialect': s.settings.voiceDialect,
          'holdToSpeak': s.settings.holdToSpeak,
          'voiceHaptic': s.settings.voiceHaptic,
          'voiceReplyTtsEnabled': s.settings.voiceReplyTtsEnabled,
          'widgetShowBalance': s.settings.widgetShowBalance,
          'widgetShowNextEvent': s.settings.widgetShowNextEvent,
          'widgetShowQuickActions': s.settings.widgetShowQuickActions,
          'workFocusMode': s.settings.workFocusMode,
          'nightlyCheckIn': s.settings.nightlyCheckIn,
          'nightlyHour': s.settings.nightlyHour,
          'eventReminderMinutes': s.settings.eventReminderMinutes,
          'dueReminderDays': s.settings.dueReminderDays,
          'quietHoursEnabled': s.settings.quietHoursEnabled,
          'quietStartHour': s.settings.quietStartHour,
          'quietEndHour': s.settings.quietEndHour,
          'gapSuggestEnabled': s.settings.gapSuggestEnabled,
          'gapSuggestHour': s.settings.gapSuggestHour,
          'appLockEnabled': s.settings.appLockEnabled,
          'appLockMethod': s.settings.appLockMethod,
          'lastSyncTime': s.settings.lastSyncTime.toIso8601String(),
          'wifiOnlySync': s.settings.wifiOnlySync,
          'linkedGoogle': s.settings.linkedGoogle,
          'linkedFacebook': s.settings.linkedFacebook,
          'linkedPhone': s.settings.linkedPhone,
          'themeMode': s.settings.themeMode,
          'agendaViewMode': s.settings.agendaViewMode,
          'isPro': s.settings.isPro,
          'profileIntroSeen': s.settings.profileIntroSeen,
          'dailyBriefEnabled': s.settings.dailyBriefEnabled,
          'cycleTrackingEnabled': s.settings.cycleTrackingEnabled,
          'dailyBriefMinuteOfDay': s.settings.dailyBriefMinuteOfDay,
          'mealsEnabled': s.settings.mealsEnabled,
          'mealsMaterializedFor': s.settings.mealsMaterializedFor,
          'mealCustomMinutes': s.settings.mealCustomMinutes,
          'mealDayOverrides': s.settings.mealDayOverrides,
          'proExpiresAt': s.settings.proExpiresAt,
        },
        'vault': {
          'enabled': s.vault.enabled,
          'trustedName': s.vault.trustedName,
          'trustedPhone': s.vault.trustedPhone,
          'trustedEmail': s.vault.trustedEmail,
          'inactivityDays': s.vault.inactivityDays,
        },
        'events': s.events
            .map((e) => {
                  'id': e.id,
                  'title': e.title,
                  'type': e.type.name,
                  'startTime': e.startTime.toIso8601String(),
                  'endTime': e.endTime.toIso8601String(),
                  'linkedAmount': e.linkedAmount,
                  'linkedTxType': e.linkedTxType?.name,
                  'isCompleted': e.isCompleted,
                  if (e.recurrenceRule != null)
                    'recurrenceRule': e.recurrenceRule,
                  if (e.seriesId != null) 'seriesId': e.seriesId,
                  if (e.occurrenceDate != null)
                    'occurrenceDate': e.occurrenceDate!.toIso8601String(),
                  if (e.isSkipped) 'isSkipped': true,
                })
            .toList(),
        'transactions': s.transactions
            .map((t) => {
                  'id': t.id,
                  'type': t.type.name,
                  'amount': t.amount,
                  'category': t.category,
                  'description': t.description,
                  'date': t.date.toIso8601String(),
                  'isRecurringSub': t.isRecurringSub,
                  'personName': t.personName,
                  'personId': t.personId,
                  'debtDirection': t.debtDirection,
                  'situationMark': t.situationMark,
                  'createdAt': t.createdAt?.toIso8601String(),
                })
            .toList(),
        'people': s.people
            .map((p) => {
                  'id': p.id,
                  'name': p.name,
                  'phone': p.phone,
                  'relationTag': p.relationTag,
                  'netBalance': p.netBalance,
                  'openingBalance': p.openingBalance,
                  'dueDate': p.dueDate?.toIso8601String(),
                })
            .toList(),
        'commitments': s.commitments
            .map((c) => {
                  'id': c.id,
                  'title': c.title,
                  'type': c.type.name,
                  'monthlyAmount': c.monthlyAmount,
                  'totalMonths': c.totalMonths,
                  'remainingMonths': c.remainingMonths,
                  'dueDay': c.dueDay,
                })
            .toList(),
        'projects': s.projects
            .map((p) => {
                  'id': p.id,
                  'client': p.client,
                  'title': p.title,
                  'startDate': p.startDate.toIso8601String(),
                  'dueDate': p.dueDate.toIso8601String(),
                  'totalAmount': p.totalAmount,
                  'receivedAmount': p.receivedAmount,
                  'delivered': p.delivered,
                })
            .toList(),
        'offlineVoiceLogs': s.offlineVoiceLogs
            .map((l) => {
                  'id': l.id,
                  'rawText': l.rawText,
                  'createdAt': l.createdAt.toIso8601String(),
                })
            .toList(),
        'goals': s.goals
            .map((g) => {
                  'id': g.id,
                  'title': g.title,
                  'targetAmount': g.targetAmount,
                  'savedAmount': g.savedAmount,
                  'planType': g.planType,
                  'monthlyAllocation': g.monthlyAllocation,
                })
            .toList(),
        'skills': _skills,
        'skillSteps': _skillSteps,
      };

  FekraState _decodeState(Map<String, dynamic> map) {
    final prof = map['profile'] as Map<String, dynamic>? ?? {};
    final setMap = map['settings'] as Map<String, dynamic>? ?? {};
    final vaultMap = map['vault'] as Map<String, dynamic>? ?? {};

    final built = FekraState(
      hideBalances: map['hideBalances'] as bool? ?? false,
      isGuest: map['isGuest'] as bool? ?? false,
      authProviderName: map['authProviderName'] as String? ?? 'Google',
      muslim: map['muslim'] is Map
          ? Map<String, dynamic>.from(map['muslim'] as Map)
          : const {},
      quranWird: QuranWird.fromJson(map['quranWird']),
      medications: MedicationBook.fromJson(map['medications']),
      dailyMoney: map['dailyMoney'] is Map
          ? Map<String, dynamic>.from(map['dailyMoney'] as Map)
          : const {'enabled': true, 'hour': 8, 'minute': 0},
      exams: ExamEntry.listFromJson(map['exams']),
      habits: HabitDef.listFromJson(map['habits']),
      habitDays: HabitDay.listFromJson(map['habitDays']),
      cycle: CycleLog.fromJson(map['cycle']),
      azkar: AzkarProgress.fromJson(map['azkar']),
      water: WaterLog.fromJson(map['water']),
      weight: WeightLog.fromJson(map['weight']),
      screenTime: map['screenTime'] is Map
          ? Map<String, dynamic>.from(map['screenTime'] as Map)
          : const {'enabled': false, 'hour': 20},
      dated: DatedBook.fromJson(map['dated']),
      fasting: FastingLog.fromJson(map['fasting']),
      templates: ItemTemplate.listFromJson(map['templates']),
      kids: Kid.listFromJson(map['kids']),
      kidLessons: KidLesson.listFromJson(map['kidLessons']),
      goalPlans: GoalPlan.listFromJson(map['goalPlans']),
      profile: UserProfile(
        fullName: prof['fullName'] as String? ?? '',
        profession: prof['profession'] as String? ?? '',
        currency: prof['currency'] as String? ?? 'ج.م',
        monthlySalary: (prof['monthlySalary'] as num?)?.toDouble() ?? 0,
        salaryDay: (prof['salaryDay'] as num?)?.toInt() ?? 1,
        isFreelance: prof['isFreelance'] as bool? ?? false,
        workDays:
            (prof['workDays'] as List?)?.map((e) => e.toString()).toList() ??
                const ['الأحد', 'الإثنين', 'الثلاثاء', 'الأربعاء', 'الخميس'],
        workStartHour: (prof['workStartHour'] as num?)?.toInt() ?? 9,
        workEndHour: (prof['workEndHour'] as num?)?.toInt() ?? 17,
        targetSkill: prof['targetSkill'] as String? ?? '',
        vacationStudyMinutes:
            (prof['vacationStudyMinutes'] as num?)?.toInt() ?? 90,
        avatarUrl: prof['avatarUrl'] as String?,
        specialization: prof['specialization'] as String? ?? '',
        graduationYear: (prof['graduationYear'] as num?)?.toInt(),
        yearsExperience: (prof['yearsExperience'] as num?)?.toInt(),
        cvPath: prof['cvPath'] as String?,
        cvFileName: prof['cvFileName'] as String?,
        educationStage: prof['educationStage'] as String? ?? '',
      ),
      settings: AppSettings(
        autoSalaryEnabled: setMap['autoSalaryEnabled'] as bool? ?? true,
        monthlyBudgetLimit:
            (setMap['monthlyBudgetLimit'] as num?)?.toDouble() ?? 15000,
        categories: (setMap['categories'] as List?)
                ?.map((e) => e.toString())
                .toList() ??
            const ['طعام', 'مواصلات', 'اشتراكات', 'صحة', 'ترفيه', 'عمل حر'],
        smsAutoSync: setMap['smsAutoSync'] as bool? ?? true,
        smsPermissionActive: setMap['smsPermissionActive'] as bool? ?? true,
        allowedBanks: (setMap['allowedBanks'] as List?)
                ?.map((e) => e.toString())
                .toList() ??
            const ['إنستاباي', 'فودافون كاش', 'البنك الأهلي'],
        subRadarEnabled: setMap['subRadarEnabled'] as bool? ?? true,
        subRadarDays: (setMap['subRadarDays'] as num?)?.toInt() ?? 3,
        privacyMaskDefault: setMap['privacyMaskDefault'] as bool? ?? false,
        billSplitRounding: (setMap['billSplitRounding'] as num?)?.toInt() ?? 5,
        voiceDialect: setMap['voiceDialect'] as String? ?? 'عامية مصرية',
        holdToSpeak: setMap['holdToSpeak'] as bool? ?? true,
        voiceHaptic: setMap['voiceHaptic'] as bool? ?? true,
        voiceReplyTtsEnabled: setMap['voiceReplyTtsEnabled'] as bool? ?? false,
        widgetShowBalance: setMap['widgetShowBalance'] as bool? ?? true,
        widgetShowNextEvent: setMap['widgetShowNextEvent'] as bool? ?? true,
        widgetShowQuickActions:
            setMap['widgetShowQuickActions'] as bool? ?? true,
        workFocusMode: setMap['workFocusMode'] as bool? ?? true,
        nightlyCheckIn: setMap['nightlyCheckIn'] as bool? ?? true,
        nightlyHour: (setMap['nightlyHour'] as num?)?.toInt() ?? 21,
        eventReminderMinutes:
            (setMap['eventReminderMinutes'] as num?)?.toInt() ?? 30,
        dueReminderDays: (setMap['dueReminderDays'] as num?)?.toInt() ?? 2,
        quietHoursEnabled: setMap['quietHoursEnabled'] as bool? ?? false,
        quietStartHour: (setMap['quietStartHour'] as num?)?.toInt() ?? 23,
        quietEndHour: (setMap['quietEndHour'] as num?)?.toInt() ?? 7,
        gapSuggestEnabled: setMap['gapSuggestEnabled'] as bool? ?? true,
        gapSuggestHour: (setMap['gapSuggestHour'] as num?)?.toInt() ?? 20,
        appLockEnabled: setMap['appLockEnabled'] as bool? ?? false,
        appLockMethod: setMap['appLockMethod'] as String? ?? 'بصمة الوجه',
        lastSyncTime:
            DateTime.tryParse(setMap['lastSyncTime'] as String? ?? '') ??
                DateTime.now(),
        wifiOnlySync: setMap['wifiOnlySync'] as bool? ?? true,
        linkedGoogle: setMap['linkedGoogle'] as bool? ?? true,
        linkedFacebook: setMap['linkedFacebook'] as bool? ?? false,
        linkedPhone: setMap['linkedPhone'] as bool? ?? true,
        themeMode: setMap['themeMode'] as String? ?? 'light',
        agendaViewMode: setMap['agendaViewMode'] as String? ?? '',
        isPro: setMap['isPro'] as bool? ?? false,
        profileIntroSeen: setMap['profileIntroSeen'] as bool? ?? false,
        dailyBriefEnabled: setMap['dailyBriefEnabled'] as bool? ?? true,
        cycleTrackingEnabled: setMap['cycleTrackingEnabled'] as bool? ?? false,
        dailyBriefMinuteOfDay:
            (setMap['dailyBriefMinuteOfDay'] as num?)?.toInt() ?? 420,
        mealsEnabled: setMap['mealsEnabled'] as bool? ?? false,
        mealsMaterializedFor: setMap['mealsMaterializedFor'] as String?,
        mealDayOverrides: ((setMap['mealDayOverrides'] as Map?) ?? {})
            .map((k, v) => MapEntry(k.toString(), (v as num).toInt())),
        mealCustomMinutes: (setMap['mealCustomMinutes'] as Map?)?.map(
              (k, v) => MapEntry(k.toString(), (v as num).toInt()),
            ) ??
            const {},
        proExpiresAt: setMap['proExpiresAt'] as String?,
      ),
      vault: EmergencyVaultConfig(
        enabled: vaultMap['enabled'] as bool? ?? false,
        trustedName: vaultMap['trustedName'] as String? ?? '',
        trustedPhone: vaultMap['trustedPhone'] as String? ?? '',
        trustedEmail: vaultMap['trustedEmail'] as String? ?? '',
        inactivityDays: (vaultMap['inactivityDays'] as num?)?.toInt() ?? 60,
      ),
      events: (map['events'] as List? ?? []).map((raw) {
        final e = raw as Map<String, dynamic>;
        return FekraEvent(
          id: e['id'] as String? ?? '',
          title: e['title'] as String? ?? '',
          type: EventType.values.firstWhere((v) => v.name == e['type'],
              orElse: () => EventType.personal),
          startTime: DateTime.tryParse(e['startTime'] as String? ?? '') ??
              DateTime.now(),
          endTime: DateTime.tryParse(e['endTime'] as String? ?? '') ??
              DateTime.now().add(const Duration(hours: 1)),
          linkedAmount: (e['linkedAmount'] as num?)?.toDouble(),
          linkedTxType: e['linkedTxType'] != null
              ? TransactionType.values.firstWhere(
                  (v) => v.name == e['linkedTxType'],
                  orElse: () => TransactionType.expense)
              : null,
          isCompleted: e['isCompleted'] as bool? ?? false,
          recurrenceRule: e['recurrenceRule'] as String?,
          seriesId: e['seriesId'] as String?,
          occurrenceDate: e['occurrenceDate'] != null
              ? DateTime.tryParse(e['occurrenceDate'] as String)
              : null,
          isSkipped: e['isSkipped'] as bool? ?? false,
        );
      }).toList(),
      transactions: (map['transactions'] as List? ?? []).map((raw) {
        final t = raw as Map<String, dynamic>;
        return FekraTransaction(
          id: t['id'] as String? ?? '',
          type: TransactionType.values.firstWhere((v) => v.name == t['type'],
              orElse: () => TransactionType.expense),
          amount: (t['amount'] as num?)?.toDouble() ?? 0,
          category: t['category'] as String? ?? 'عام',
          description: t['description'] as String? ?? '',
          date: DateTime.tryParse(t['date'] as String? ?? '') ?? DateTime.now(),
          isRecurringSub: t['isRecurringSub'] as bool? ?? false,
          personName: t['personName'] as String?,
          personId: t['personId'] as String?,
          debtDirection: t['debtDirection'] as String?,
          situationMark: t['situationMark'] as String?,
          createdAt: DateTime.tryParse(t['createdAt'] as String? ?? ''),
        );
      }).toList(),
      people: (map['people'] as List? ?? []).map((raw) {
        final p = raw as Map<String, dynamic>;
        return PersonAccount(
          id: p['id'] as String? ?? '',
          name: p['name'] as String? ?? '',
          phone: p['phone'] as String? ?? '',
          relationTag: p['relationTag'] as String? ?? 'معارف',
          netBalance: (p['netBalance'] as num?)?.toDouble() ?? 0,
          openingBalance: (p['openingBalance'] as num?)?.toDouble() ?? 0,
          dueDate: p['dueDate'] != null
              ? DateTime.tryParse(p['dueDate'] as String)
              : null,
        );
      }).toList(),
      commitments: (map['commitments'] as List? ?? []).map((raw) {
        final c = raw as Map<String, dynamic>;
        return CommitmentItem(
          id: c['id'] as String? ?? '',
          title: c['title'] as String? ?? '',
          type: CommitmentType.values.firstWhere((v) => v.name == c['type'],
              orElse: () => CommitmentType.installment),
          monthlyAmount: (c['monthlyAmount'] as num?)?.toDouble() ?? 0,
          totalMonths: (c['totalMonths'] as num?)?.toInt() ?? 6,
          remainingMonths: (c['remainingMonths'] as num?)?.toInt() ?? 6,
          dueDay: (c['dueDay'] as num?)?.toInt() ?? 1,
        );
      }).toList(),
      projects: (map['projects'] as List? ?? []).map((raw) {
        final p = raw as Map<String, dynamic>;
        final now = DateTime.now();
        return FreelanceProject(
          id: p['id'] as String? ?? '',
          client: p['client'] as String? ?? '',
          title: p['title'] as String? ?? '',
          startDate: DateTime.tryParse(p['startDate'] as String? ?? '') ?? now,
          dueDate: DateTime.tryParse(p['dueDate'] as String? ?? '') ?? now,
          totalAmount: (p['totalAmount'] as num?)?.toDouble() ?? 0,
          receivedAmount: (p['receivedAmount'] as num?)?.toDouble() ?? 0,
          delivered: p['delivered'] as bool? ?? false,
        );
      }).toList(),
      goals: (map['goals'] as List? ?? []).map((raw) {
        final g = raw as Map<String, dynamic>;
        return SavingsGoal(
          id: g['id'] as String? ?? '',
          title: g['title'] as String? ?? '',
          targetAmount: (g['targetAmount'] as num?)?.toDouble() ?? 0,
          savedAmount: (g['savedAmount'] as num?)?.toDouble() ?? 0,
          planType: g['planType'] as String? ?? 'خطة مريحة',
          monthlyAllocation: (g['monthlyAllocation'] as num?)?.toDouble() ?? 0,
        );
      }).toList(),
      offlineVoiceLogs: (map['offlineVoiceLogs'] as List? ?? []).map((raw) {
        final l = raw as Map<String, dynamic>;
        return OfflineVoiceLog(
          id: l['id'] as String? ?? '',
          rawText: l['rawText'] as String? ?? '',
          createdAt: DateTime.tryParse(l['createdAt'] as String? ?? '') ??
              DateTime.now(),
        );
      }).toList(),
    );
    final mig = migrateStoredMeals(
      events: built.events,
      profile: built.profile,
      settings: built.settings,
      transactions: built.transactions,
    );
    return built.copyWith(
      events: mig.events,
      settings: built.settings.copyWith(mealDayOverrides: {
        ...built.settings.mealDayOverrides,
        ...mig.overrides,
      }),
    );
  }

  void toggleHideBalances() {
    _setStateAndPersist(state.copyWith(hideBalances: !state.hideBalances));
  }

  void updateProfile(UserProfile newProfile) {
    _setStateAndPersist(state.copyWith(profile: newProfile));
  }

  void patchProfile({
    String? fullName,
    String? profession,
    String? currency,
    double? monthlySalary,
    int? salaryDay,
    bool? isFreelance,
    List<String>? workDays,
    int? workStartHour,
    int? workEndHour,
    String? targetSkill,
    String? avatarUrl,
    int? vacationStudyMinutes,
    String? specialization,
    int? graduationYear,
    int? yearsExperience,
    String? cvPath,
    String? cvFileName,
  }) {
    final updated = state.profile.copyWith(
      fullName: fullName,
      profession: profession,
      currency: currency,
      monthlySalary: monthlySalary,
      salaryDay: salaryDay,
      isFreelance: isFreelance,
      workDays: workDays,
      workStartHour: workStartHour,
      workEndHour: workEndHour,
      targetSkill: targetSkill,
      avatarUrl: avatarUrl,
      vacationStudyMinutes: vacationStudyMinutes,
      specialization: specialization,
      graduationYear: graduationYear,
      yearsExperience: yearsExperience,
      cvPath: cvPath,
      cvFileName: cvFileName,
    );
    _setStateAndPersist(state.copyWith(profile: updated));
  }

  /// الشيت الترحيبي بيتفتح مرة واحدة بس؛ بعدها الرئيسية بتبقى من غير
  /// ما نقفله كل فتحة.
  void markProfileIntroSeen() {
    if (state.settings.profileIntroSeen) return;
    updateSettings(state.settings.copyWith(profileIntroSeen: true));
  }

  void updateSettings(AppSettings newSettings) {
    SmartReminderService.setQuietHours(
      newSettings.quietHoursEnabled ? newSettings.quietStartHour : null,
      newSettings.quietEndHour,
    );
    final old = state.settings;
    CloudSync.wifiOnly = newSettings.wifiOnlySync;
    if (old.workFocusMode != newSettings.workFocusMode) {
      SmartReminderService.setWorkFocus(
        enabled: newSettings.workFocusMode,
        workStartHour: state.profile.workStartHour,
        workEndHour: state.profile.workEndHour,
        workDays: state.profile.workDays,
      );
    }
    if (old.subRadarEnabled != newSettings.subRadarEnabled ||
        old.subRadarDays != newSettings.subRadarDays ||
        old.autoSalaryEnabled != newSettings.autoSalaryEnabled) {
      _syncReminders(state.copyWith(settings: newSettings));
    }
    if (old.gapSuggestEnabled != newSettings.gapSuggestEnabled ||
        old.gapSuggestHour != newSettings.gapSuggestHour ||
        old.quietHoursEnabled != newSettings.quietHoursEnabled ||
        old.quietStartHour != newSettings.quietStartHour ||
        old.quietEndHour != newSettings.quietEndHour) {
      _syncGapSuggestion(state.copyWith(settings: newSettings));
    }
    SmartReminderService.setEventLeadMinutes(newSettings.eventReminderMinutes);
    if (old.nightlyCheckIn != newSettings.nightlyCheckIn ||
        old.nightlyHour != newSettings.nightlyHour) {
      SmartReminderService.syncNightlyReview(
        enabled: newSettings.nightlyCheckIn,
        hour: newSettings.nightlyHour,
      );
    }
    final maskOn = newSettings.privacyMaskDefault && !old.privacyMaskDefault;
    _setStateAndPersist(
      maskOn
          ? state.copyWith(settings: newSettings, hideBalances: true)
          : state.copyWith(settings: newSettings),
    );
  }

  void updateVault(EmergencyVaultConfig newVault) {
    _setStateAndPersist(state.copyWith(vault: newVault));
    unawaited(VaultWatchService.sync(newVault));
  }

  bool isDuringWorkHours(DateTime dt) {
    final hour = dt.hour;
    final start = state.profile.workStartHour;
    final end = state.profile.workEndHour;
    if (start == end) return false;
    // وردية ليلية (النهاية قبل البداية) بتعدّي نص الليل.
    return start < end
        ? hour >= start && hour < end
        : hour >= start || hour < end;
  }

  /// The agenda's times, so a change to any appointment re-plans the evening
  /// suggestion without touching anything else.
  static String _agendaSignature(List<FekraEvent> events) {
    final b = StringBuffer();
    for (final e in events) {
      b.write(e.id);
      b.write(e.startTime.toIso8601String());
      b.write(e.endTime.toIso8601String());
    }
    return b.toString();
  }

  /// One evening alert naming tomorrow's free stretch. Recomputed from the
  /// current state on every sync, so the offered slot is never stale: work
  /// hours, appointments, quiet hours and prayer times are all read again, and
  /// a day with no room for a session gets no suggestion at all.
  void _syncGapSuggestion(FekraState s) {
    final fireAt = GapSuggestionService.nextFireAt(
        DateTime.now(), s.settings.gapSuggestHour);
    if (!s.settings.gapSuggestEnabled) {
      SmartReminderService.syncGapSuggestion(enabled: false, fireAt: fireAt);
      return;
    }
    final day = GapSuggestionService.dayFor(fireAt);
    final gap = s.bestGapFor(day);
    if (gap == null) {
      SmartReminderService.syncGapSuggestion(enabled: false, fireAt: fireAt);
      return;
    }
    final session = sessionLengthFor(gap);
    SmartReminderService.syncGapSuggestion(
      enabled: true,
      fireAt: fireAt,
      sessionStart: gap.start,
      sessionEnd: gap.start.add(session),
      body: GapSuggestionService.bodyFor(day, gap, session),
      sessionTitle: GapSuggestionService.sessionTitleFor(s.profile),
    );
  }

  /// بيحفظ قالب جديد. الاسم بييجي من المستخدم، والقيم من الفورم نفسه.
  void saveTemplate(ItemTemplate template) {
    _setStateAndPersist(
      state.copyWith(templates: [...state.templates, template]),
    );
  }

  void renameTemplate(String id, String name) {
    final trimmed = name.trim();
    if (trimmed.isEmpty) return;
    _setStateAndPersist(state.copyWith(templates: [
      for (final t in state.templates)
        t.id == id ? t.copyWith(name: trimmed) : t,
    ]));
  }

  void deleteTemplate(String id) {
    _setStateAndPersist(state.copyWith(templates: [
      for (final t in state.templates)
        if (t.id != id) t,
    ]));
  }

  void addEvent({
    String? title,
    EventType? type,
    DateTime? startTime,
    DateTime? endTime,
    double? linkedAmount,
    TransactionType? linkedTxType,
    FekraEvent? event,
    bool scheduleReminders = false,
    Recurrence? recurrence,
  }) {
    final rule = recurrence?.toRule() ?? '';
    final newEv = event ??
        FekraEvent(
          id: DateTime.now().microsecondsSinceEpoch.toString(),
          title: title ?? 'ميعاد جديد',
          type: type ?? EventType.personal,
          startTime: startTime ?? DateTime.now(),
          endTime: endTime ?? DateTime.now().add(const Duration(hours: 1)),
          linkedAmount: linkedAmount,
          linkedTxType: linkedTxType,
          recurrenceRule: rule.isEmpty ? null : rule,
        );
    _setStateAndPersist(state.copyWith(events: [...state.events, newEv]));
    if (scheduleReminders) {
      SmartReminderService.scheduleEventNotifications(ParsedEventItem(
        id: newEv.id,
        title: newEv.title,
        category: 'general',
        startTime: newEv.startTime,
        durationMinutes: newEv.endTime.difference(newEv.startTime).inMinutes,
        reminderType: 'notification',
      ));
    }
  }

  /// تخلي ميعاد موجود يتكرر، أو توقّف تكراره لو [rule] فاضي/مش متكرر.
  ///
  /// القاعدة بس اللي بتتحفظ على الميعاد نفسه؛ النسخ بتتولد وقت العرض من
  /// [expandStoredForDay]، فمفيش صفوف جديدة بتتكتب ومفيش نسخ مكررة.
  /// لو جالها رقم نسخة متولدة ([occurrenceId]) بتحوّل على السلسلة الأم،
  /// عشان التكرار يمسك السلسلة كلها مش اليوم ده.
  void setEventRecurrence(String eventId, Recurrence? rule) {
    final wanted = (rule == null || !rule.repeats) ? null : rule.toRule();
    final occ = parseOccurrenceId(eventId);
    final targetId = occ?.seriesId ?? eventId;
    final idx = state.events.indexWhere((e) => e.id == targetId);
    if (idx < 0) return;
    final ev = state.events[idx];
    // وقت الشغل والصلوات ثابتة، والاستثناء بيمسك يومه بس: مفيش سلسلة تتغير.
    if (ev.isFixed || ev.isException) return;
    if ((ev.recurrenceRule ?? '') == (wanted ?? '')) return;
    final events = [...state.events];
    events[idx] = ev.copyWith(
      recurrenceRule: wanted,
      clearRecurrence: wanted == null,
    );
    _setStateAndPersist(state.copyWith(events: events));
  }

  /// القاعدة الفعلية لميعاد زي ما هو معروض: لو هو نسخة متولدة، بنقرا قاعدة
  /// السلسلة الأم بدل ما نقول "مش متكرر" وهو أصله متكرر.
  Recurrence recurrenceFor(FekraEvent ev) {
    if (ev.isSeries) return Recurrence.parse(ev.recurrenceRule);
    final occ = parseOccurrenceId(ev.id);
    final seriesId = occ?.seriesId ?? ev.seriesId;
    if (seriesId == null) return Recurrence.none;
    for (final e in state.events) {
      if (e.id == seriesId) return Recurrence.parse(e.recurrenceRule);
    }
    return Recurrence.none;
  }

  /// اسم الوجبة (فطار، غدا، سناك، عشا) زي ما الخطة طالعاه لليوم ده، أو زي
  /// ما استثناء محفوظ كاتبه. عشان أي استثناء يمسك اسم وجبته مش اسم عام.
  String _mealTitle(String slotKey, DateTime day) {
    for (final e in state.eventsOn(day)) {
      if (e.source != EventSource.meal) continue;
      if (e.id == 'meal-$slotKey-${dayKey(day)}' ||
          (e.seriesId == mealSeriesId(slotKey) && e.title.isNotEmpty)) {
        return e.title;
      }
    }
    return 'وجبة';
  }

  /// صف الاستثناء لنسخة واحدة في يوم: بيستبدل النسخة المتولدة لليوم ده بس.
  void _writeException({
    required String seriesId,
    required DateTime day,
    String? title,
    EventType? type,
    DateTime? startTime,
    DateTime? endTime,
    bool? isCompleted,
    bool skip = false,
  }) {
    final rowId = exceptionRowId(seriesId, day);
    final dateOnly = DateTime(day.year, day.month, day.day);
    FekraEvent? existing;
    for (final e in state.events) {
      if (e.id == rowId) {
        existing = e;
        break;
      }
    }
    // أول تعديل لنسخة من سلسلة محفوظة: النسخة بتبدأ من بيانات السلسلة
    // (العنوان والنوع والمدة والمبلغ)، مش من فاضي.
    FekraEvent? parent;
    for (final e in state.events) {
      if (e.id == seriesId && e.isSeries) {
        parent = e;
        break;
      }
    }
    final seed = existing ?? parent;
    final seedStart = existing?.startTime ??
        (parent == null
            ? dateOnly
            : DateTime(dateOnly.year, dateOnly.month, dateOnly.day,
                parent.startTime.hour, parent.startTime.minute));
    final baseStart = startTime ?? seedStart;
    final seedDuration = parent == null
        ? const Duration(hours: 1)
        : parent.endTime.difference(parent.startTime);
    final baseEnd = endTime ??
        existing?.endTime ??
        baseStart.add(seedDuration.isNegative ? const Duration(hours: 1) : seedDuration);
    final row = FekraEvent(
      id: rowId,
      title: title ??
          seed?.title ??
          (seriesId.startsWith('meal-')
              ? _mealTitle(seriesId.substring(5), dateOnly)
              : ''),
      type: type ?? seed?.type ?? EventType.personal,
      source: seed?.source ??
          (seriesId.startsWith('meal-') ? EventSource.meal : EventSource.user),
      startTime: baseStart,
      endTime: baseEnd,
      linkedAmount: seed?.linkedAmount,
      linkedTxType: seed?.linkedTxType,
      isCompleted: isCompleted ?? existing?.isCompleted ?? false,
      seriesId: seriesId,
      occurrenceDate: dateOnly,
      isSkipped: skip,
    );
    _setStateAndPersist(state.copyWith(
      events: [
        for (final e in state.events)
          if (e.id != rowId) e,
        row,
      ],
    ));
  }

  /// تعديل نسخة واحدة بس (مش السلسلة كلها).
  void editOccurrence(String occurrenceId,
      {DateTime? startTime, String? title}) {
    final parsed = parseOccurrenceId(occurrenceId);
    if (parsed == null) {
      if (startTime != null) rescheduleEvent(occurrenceId, startTime);
      return;
    }
    final duration = _occurrenceDuration(parsed.seriesId, parsed.day);
    _writeException(
      seriesId: parsed.seriesId,
      day: parsed.day,
      title: title,
      startTime: startTime,
      endTime: startTime?.add(duration),
    );
  }

  /// شيل نسخة واحدة من يومها بس.
  void skipOccurrence(String occurrenceId) {
    final parsed = parseOccurrenceId(occurrenceId);
    if (parsed == null) {
      deleteEvent(occurrenceId);
      return;
    }
    _writeException(seriesId: parsed.seriesId, day: parsed.day, skip: true);
  }

  /// تعديل السلسلة نفسها: كل الأيام بتتبع التعديل.
  void updateSeries(
    String seriesId, {
    String? title,
    DateTime? startTime,
    Duration? duration,
    Recurrence? recurrence,
    bool clearRecurrence = false,
  }) {
    final updated = state.events.map((e) {
      if (e.id != seriesId) return e;
      final dur = duration ?? e.endTime.difference(e.startTime);
      final start = startTime ?? e.startTime;
      return e.copyWith(
        title: title,
        startTime: start,
        endTime: start.add(dur.isNegative ? const Duration(hours: 1) : dur),
        recurrenceRule: recurrence?.toRule(),
        clearRecurrence: clearRecurrence,
      );
    }).toList();
    _setStateAndPersist(state.copyWith(events: updated));
  }

  /// تغيير وقت ميعاد بنطاق: [wholeSeries] false = اليوم ده بس (استثناء)،
  /// true = كل الأيام (السلسلة نفسها، أو وقت الوجبة لكل الأيام).
  /// الاستثناءات اللي المستخدم عملها بإيده في أيام تانية بتفضل زي ما هي.
  void changeEventTime(FekraEvent event,
      {required int hour, required int minute, required bool wholeSeries}) {
    final day = DateTime(
        event.startTime.year, event.startTime.month, event.startTime.day);
    final newStart = DateTime(day.year, day.month, day.day, hour, minute);
    final parsed = parseOccurrenceId(event.id);
    if (parsed != null) {
      if (!wholeSeries) {
        editOccurrence(event.id, startTime: newStart);
        return;
      }
      // السلسلة تتحرك لوقت جديد في نفس يوم بدايتها، والنسخة اللي اتعدلت
      // قبل كده لنفس اليوم بتتشال عشان تتبع السلسلة.
      for (final e in state.events) {
        if (e.id == parsed.seriesId) {
          updateSeries(parsed.seriesId,
              startTime: DateTime(e.startTime.year, e.startTime.month,
                  e.startTime.day, hour, minute));
          break;
        }
      }
      _setStateAndPersist(state.copyWith(events: [
        for (final e in state.events)
          if (e.id != exceptionRowId(parsed.seriesId, parsed.day)) e,
      ]));
      return;
    }
    var meal = _parseMealEventId(event.id);
    if (meal == null &&
        event.seriesId != null &&
        event.seriesId!.startsWith('meal-') &&
        event.occurrenceDate != null) {
      meal = (slot: event.seriesId!.substring(5), day: event.occurrenceDate!);
    }
    if (meal != null) {
      if (!wholeSeries) {
        _writeException(
          seriesId: mealSeriesId(meal.slot),
          day: meal.day,
          startTime: newStart,
          endTime: newStart.add(const Duration(minutes: 30)),
        );
        _setStateAndPersist(state.copyWith(
          settings: state.settings.copyWith(mealDayOverrides: {
            ...state.settings.mealDayOverrides,
            mealOverrideKey(meal.slot, meal.day): hour * 60 + minute,
          }),
        ));
        return;
      }
      final overrides = Map<String, int>.from(state.settings.mealDayOverrides)
        ..remove(mealOverrideKey(meal.slot, meal.day));
      _setStateAndPersist(state.copyWith(
        events: [
          for (final e in state.events)
            if (e.id != exceptionRowId(mealSeriesId(meal.slot), meal.day)) e,
        ],
        settings: state.settings.copyWith(
          mealDayOverrides: overrides,
          mealCustomMinutes: {
            ...state.settings.mealCustomMinutes,
            meal.slot: hour * 60 + minute,
          },
        ),
      ));
      return;
    }
    rescheduleEvent(event.id, newStart);
  }

  /// حذف ميعاد: نسخة واحدة بتتشال من يومها، والسلسلة كلها بتتشال بكل نسخها.
  void deleteEvent(String id) {
    for (final e in state.events) {
      if (e.id == id && e.isException && e.occurrenceDate != null) {
        _writeException(
            seriesId: e.seriesId!, day: e.occurrenceDate!, skip: true);
        return;
      }
    }
    final parsed = parseOccurrenceId(id);
    if (parsed != null) {
      _writeException(seriesId: parsed.seriesId, day: parsed.day, skip: true);
      return;
    }
    final meal = _parseMealEventId(id);
    if (meal != null) {
      _writeException(
        seriesId: mealSeriesId(meal.slot),
        day: meal.day,
        skip: true,
      );
      return;
    }
    _setStateAndPersist(state.copyWith(
      events: [
        for (final e in state.events)
          if (e.id != id && e.seriesId != id) e,
      ],
    ));
  }

  ({String slot, DateTime day})? _parseMealEventId(String id) {
    if (!id.startsWith('meal-')) return null;
    final parts = id.split('-');
    if (parts.length < 5) return null;
    final day = DateTime.tryParse('${parts[2]}-${parts[3]}-${parts[4]}');
    if (day == null) return null;
    return (slot: parts[1], day: DateTime(day.year, day.month, day.day));
  }

  Duration _occurrenceDuration(String seriesId, DateTime day) {
    for (final e in expandStoredForDay(state.events, day)) {
      if (e.id == occurrenceId(seriesId, day)) {
        final d = e.endTime.difference(e.startTime);
        return d.isNegative ? const Duration(hours: 1) : d;
      }
    }
    for (final e in state.events) {
      if (e.id != seriesId) continue;
      final d = e.endTime.difference(e.startTime);
      return d.isNegative ? const Duration(hours: 1) : d;
    }
    return const Duration(hours: 1);
  }

  bool _isCompleted(String id) {
    for (final e in state.events) {
      if (e.id == id) return e.isCompleted;
    }
    final parsed = parseOccurrenceId(id);
    if (parsed != null) {
      for (final e in expandStoredForDay(state.events, parsed.day)) {
        if (e.id == id) return e.isCompleted;
      }
    }
    return false;
  }

  void toggleEventCompleted(String id) {
    setEventCompleted(id, !_isCompleted(id));
  }

  void setEventCompleted(String id, bool value) {
    final parsed = parseOccurrenceId(id);
    if (parsed != null) {
      _writeException(
        seriesId: parsed.seriesId,
        day: parsed.day,
        isCompleted: value,
      );
      return;
    }
    final meal = _parseMealEventId(id);
    if (meal != null) {
      _writeException(
        seriesId: mealSeriesId(meal.slot),
        day: meal.day,
        isCompleted: value,
      );
      return;
    }
    final updated = state.events.map((e) {
      if (e.id == id) return e.copyWith(isCompleted: value);
      return e;
    }).toList();
    _setStateAndPersist(state.copyWith(events: updated));
  }

  /// تغيير تاريخ ميعاد موجود مع الحفاظ على مدته — بيستخدمه الكانبان والتايم لاين.
  /// ميعاد متكرر بيتحرك في يومه بس (استثناء)، والسلسلة تفضل زي ما هي.
  void rescheduleEvent(String id, DateTime newStart) {
    final parsed = parseOccurrenceId(id);
    if (parsed != null) {
      final duration = _occurrenceDuration(parsed.seriesId, parsed.day);
      _writeException(
        seriesId: parsed.seriesId,
        day: parsed.day,
        startTime: newStart,
        endTime: newStart.add(duration),
      );
      return;
    }
    final meal = _parseMealEventId(id);
    if (meal != null) {
      final day = meal.day;
      _setStateAndPersist(state.copyWith(
        events: [
          for (final e in state.events)
            if (e.id != exceptionRowId(mealSeriesId(meal.slot), day)) e,
          FekraEvent(
            id: exceptionRowId(mealSeriesId(meal.slot), day),
            title: _mealTitle(meal.slot, day),
            type: EventType.personal,
            source: EventSource.meal,
            startTime: newStart,
            endTime: newStart.add(const Duration(minutes: 30)),
            seriesId: mealSeriesId(meal.slot),
            occurrenceDate: day,
          ),
        ],
        settings: state.settings.copyWith(mealDayOverrides: {
          ...state.settings.mealDayOverrides,
          mealOverrideKey(meal.slot, day):
              newStart.hour * 60 + newStart.minute,
        }),
      ));
      return;
    }
    final updated = state.events.map((e) {
      if (e.id != id) return e;
      final duration = e.endTime.difference(e.startTime);
      final safeDuration =
          duration.inMinutes <= 0 ? const Duration(hours: 1) : duration;
      return e.copyWith(
        startTime: newStart,
        endTime: newStart.add(safeDuration),
      );
    }).toList();
    _setStateAndPersist(state.copyWith(events: updated));
  }

  /// [external] للحركة اللي حصلت برّه التطبيق فعلًا (إشعار بنك، حركة مؤكدة من
  /// الحساب): دي بتتسجل مهما كان، لأن رفضها معناه إن التطبيق بيكذب على الواقع.
  /// كل اللي المستخدم أو ميرا بيبتدوه بيترفض لو أكبر من المتاح.
  String? addTransaction({
    TransactionType? type,
    double? amount,
    String? category,
    String? description,
    DateTime? date,
    bool? isRecurringSub,
    String? personName,
    String? personId,
    String? debtDirection,
    FekraTransaction? tx,
    bool external = false,
  }) {
    final newTx = tx ??
        FekraTransaction(
          id: DateTime.now().microsecondsSinceEpoch.toString(),
          type: type ?? TransactionType.expense,
          amount: amount ?? 0,
          category: category ?? 'عام',
          description: description ?? '',
          date: date ?? DateTime.now(),
          isRecurringSub: isRecurringSub ?? false,
          personName: personName,
          personId: personId,
          debtDirection: debtDirection,
        );
    // الحارس بيشتغل بس لما يبقى فيه أساس فلوس في الحساب (راتب متسجل أو دخل):
    // حساب جديد مفيهوش أي رقم مفيش فيه «متاح» يتقاس عليه، ورفض أي مصروف فيه
    // معناه إن المستخدم الجديد مايقدرش يسجل أي حاجة.
    if (!external &&
        newTx.type == TransactionType.expense &&
        state.hasMoneyBaseline) {
      final err = moneyOutError(
        amount: newTx.amount,
        available: state.availableBalance,
        currency: state.profile.currency,
        what: 'تسجل خصم',
      );
      if (err != null) return err;
    }
    final signature =
        '${newTx.type.name}|${newTx.amount.toStringAsFixed(2)}|${newTx.category}|${newTx.description.trim()}';
    final now = DateTime.now();
    // A row the caller built itself (a goal deposit, a project payment, a voice
    // save with the server id) already has its own id, so it is never a double
    // tap: two deposits of the same amount are two deposits. Everything else
    // gets double-tap protection only: the window used to be two minutes, so a
    // second coffee or a second metro ticket in the same minute was silently
    // thrown away.
    final duplicate = tx == null &&
        _lastAddSignature == signature &&
        _lastAddAt != null &&
        now.difference(_lastAddAt!) <= _duplicateWindow;
    if (duplicate) return null; // نفس العملية اتنفذت تاني في نفس اللحظة
    _lastAddSignature = signature;
    _lastAddAt = now;

    _setStateAndPersist(
        state.copyWith(transactions: [newTx, ...state.transactions]));
    if (newTx.personId != null || newTx.personName != null)
      refreshPeopleBalances();
    if (newTx.isRecurringSub) _syncReminders(state);
    return null;
  }

  /// تعديل عملية موجودة. الأرقام في الهيدر بتتحسب من الحالة، فبتتحدث فوراً.
  String? updateTransaction(
    String id, {
    TransactionType? type,
    double? amount,
    String? category,
    String? description,
    DateTime? date,
  }) {
    // تعديل بيرفع مبلغ مصروف موجود: نفس القاعدة. المتاح بيترجع للمبلغ القديم
    // قبل ما نحسب، عشان ما نحسبش الخصم مرتين.
    final before = state.transactions.where((t) => t.id == id).firstOrNull;
    if (before != null && before.type == TransactionType.expense) {
      final nextAmount = amount ?? before.amount;
      final err = moneyOutError(
        amount: nextAmount,
        available: state.availableBalance + before.amount,
        currency: state.profile.currency,
        what: 'تعدّل الخصم لـ',
      );
      if (err != null) return err;
    }
    FekraTransaction? old;
    final updated = state.transactions.map((t) {
      if (t.id != id) return t;
      old = t;
      return FekraTransaction(
        id: t.id,
        type: type ?? t.type,
        amount: amount ?? t.amount,
        category: category ?? t.category,
        description: description ?? t.description,
        date: date ?? t.date,
        isRecurringSub: t.isRecurringSub,
        personName: t.personName,
        personId: t.personId,
        debtDirection: t.debtDirection,
        situationMark: t.situationMark,
        createdAt: t.createdAt,
      );
    }).toList();
    _setStateAndPersist(state.copyWith(transactions: updated));
    if (old != null && (old!.personId != null || old!.personName != null)) {
      refreshPeopleBalances();
    }
  }

  /// حذف عملية. الرصيد الافتتاحي مش بيتمسح: بيتعدّل بدل ما يتشال، عشان
  /// المحفظة متبقاش في حالة مكسورة.
  bool deleteTransaction(String id) {
    final match = state.transactions.where((t) => t.id == id).toList();
    if (match.isEmpty) return false;
    final tx = match.first;
    if (tx.category == 'رصيد افتتاحي') return false;
    // A delete cancels the double-tap guard: re-adding the same row right after
    // deleting it is a deliberate action, not a double tap.
    _lastAddSignature = null;
    _lastAddAt = null;
    _setStateAndPersist(
      state.copyWith(
          transactions: state.transactions.where((t) => t.id != id).toList()),
    );
    if (tx.personId != null || tx.personName != null) refreshPeopleBalances();
    return true;
  }

  void addCommitment({
    String? title,
    CommitmentType? type,
    double? monthlyAmount,
    int? totalMonths,
    int? dueDay,
    CommitmentItem? commitment,
  }) {
    final newC = commitment ??
        CommitmentItem(
          id: DateTime.now().microsecondsSinceEpoch.toString(),
          title: title ?? 'التزام جديد',
          type: type ?? CommitmentType.installment,
          monthlyAmount: monthlyAmount ?? 0,
          totalMonths: totalMonths ?? 6,
          remainingMonths: totalMonths ?? 6,
          dueDay: dueDay ?? 1,
        );
    _setStateAndPersist(
        state.copyWith(commitments: [...state.commitments, newC]));
  }

  /// Marks the next month of a commitment as paid (one circle fills).
  void markCommitmentPaid(String id) {
    _setStateAndPersist(state.copyWith(
      commitments: [
        for (final c in state.commitments)
          c.id == id && c.isActive ? c.withRemaining(c.remainingMonths - 1) : c,
      ],
    ));
  }

  /// Undoes the latest paid month.
  void undoCommitmentPayment(String id) {
    _setStateAndPersist(state.copyWith(
      commitments: [
        for (final c in state.commitments)
          c.id == id && c.paidMonths > 0
              ? c.withRemaining(c.remainingMonths + 1)
              : c,
      ],
    ));
  }

  void removeCommitment(String id) {
    _setStateAndPersist(state.copyWith(
      commitments: state.commitments.where((c) => c.id != id).toList(),
    ));
  }

  void addProject(FreelanceProject project) {
    // Same client (fuzzy name match) -> new ticket under the existing client.
    var p = project;
    for (final e in state.projects) {
      if (e.client.trim().isNotEmpty && sameClientName(e.client, p.client)) {
        p = p.copyWith(client: e.client);
        break;
      }
    }
    _setStateAndPersist(state.copyWith(projects: [...state.projects, p]));
  }

  /// A new payment from the client: raises the received amount and logs income.
  void addProjectPayment(String id, double amount) {
    if (amount <= 0) return;
    FreelanceProject? target;
    for (final p in state.projects) {
      if (p.id == id) target = p;
    }
    if (target == null) return;
    _setStateAndPersist(state.copyWith(
      projects: [
        for (final p in state.projects)
          p.id == id
              ? p.copyWith(receivedAmount: p.receivedAmount + amount)
              : p,
      ],
    ));
    addTransaction(
      type: TransactionType.income,
      amount: amount,
      category: 'فريلانس',
      description:
          'دفعة مشروع ${target.title}${target.client.isNotEmpty ? ' (${target.client})' : ''}',
    );
  }

  void setProjectTotal(String id, double total) {
    _setStateAndPersist(state.copyWith(
      projects: [
        for (final p in state.projects)
          p.id == id ? p.copyWith(totalAmount: total) : p
      ],
    ));
  }

  void setProjectDelivered(String id, bool delivered) {
    _setStateAndPersist(state.copyWith(
      projects: [
        for (final p in state.projects)
          p.id == id ? p.copyWith(delivered: delivered) : p
      ],
    ));
  }

  void removeProject(String id) {
    _setStateAndPersist(state.copyWith(
      projects: state.projects.where((p) => p.id != id).toList(),
    ));
  }

  void addGoal({
    String? title,
    double? targetAmount,
    String? planType,
    double? monthlyAllocation,
    SavingsGoal? goal,
  }) {
    final newG = goal ??
        SavingsGoal(
          id: DateTime.now().microsecondsSinceEpoch.toString(),
          title: title ?? 'هدف جديد',
          targetAmount: targetAmount ?? 0,
          savedAmount: 0,
          planType: planType ?? 'خطة مريحة',
          monthlyAllocation: monthlyAllocation ?? 0,
        );
    _setStateAndPersist(state.copyWith(goals: [...state.goals, newG]));
  }

  /// إيداع في حصالة هدف. بيرجّع رسالة لو اترفض، أو null لو تم.
  ///
  /// مفيش حركة على المحفظة هنا: الإيداع بيزوّد المحصلة، والمتاح بيقل لوحده
  /// لأن availableBalance بيخصم المحجوز في الأهداف. قبل كده كان بيسجّل حركة
  /// goalDeposit مع كل إيداع، فسجل الحركات كان بيتلوّن بعمليات مالهاش لازمة.
  /// وممنوع إيداع أكبر من المتاح: الرصيد ما ينفعش يبقى بالسالب.
  String? depositToGoal(String id, double amount) {
    final err = goalDepositError(
      amount: amount,
      available: state.availableBalance,
      currency: state.profile.currency,
    );
    if (err != null) return err;
    final updated = state.goals.map((g) {
      if (g.id == id) {
        return g.copyWith(savedAmount: g.savedAmount + amount);
      }
      return g;
    }).toList();
    _setStateAndPersist(state.copyWith(goals: updated));
    return null;
  }

  void updateGoal(
    String id, {
    String? title,
    double? targetAmount,
    double? monthlyAmount,
  }) {
    final t = title?.trim();
    _setStateAndPersist(state.copyWith(goals: [
      for (final g in state.goals)
        g.id == id
            ? g.copyWith(
                title: (t == null || t.isEmpty) ? null : t,
                targetAmount: (targetAmount != null && targetAmount > 0)
                    ? targetAmount
                    : null,
                monthlyAllocation: (monthlyAmount != null && monthlyAmount > 0)
                    ? monthlyAmount
                    : null,
              )
            : g,
    ]));
  }

  /// بتحفظ خطة التكاليف على الهدف. مفيش أي حركة فلوس هنا:
  /// الخطة بتكتب إجماليها والقسط الشهري على الهدف، وخلاص.
  void saveGoalPlan(GoalPlan plan) {
    final others = [
      for (final p in state.goalPlans)
        if (p.goalId != plan.goalId) p,
    ];
    _setStateAndPersist(state.copyWith(goalPlans: [...others, plan]));
  }

  /// Cancels a goal. Its payment-log entries stay. The saved money either goes
  /// back to available-to-spend (default, nothing to do: it is no longer locked)
  /// or is moved to [moveToGoalId].
  void cancelGoal(String id, {String? moveToGoalId}) {
    final idx = state.goals.indexWhere((g) => g.id == id);
    if (idx == -1) return;
    final saved = state.goals[idx].savedAmount;
    final remaining = state.goals.where((g) => g.id != id).toList();
    final moved =
        (moveToGoalId != null && remaining.any((g) => g.id == moveToGoalId))
            ? [
                for (final g in remaining)
                  g.id == moveToGoalId
                      ? g.copyWith(savedAmount: g.savedAmount + saved)
                      : g
              ]
            : remaining;
    _setStateAndPersist(state.copyWith(goals: moved));
  }

  void addPerson({
    String? name,
    String? phone,
    String? relationTag,
    double? netBalance,
    DateTime? dueDate,
    PersonAccount? person,
  }) {
    final newP = person ??
        PersonAccount(
          id: DateTime.now().microsecondsSinceEpoch.toString(),
          name: name ?? 'شخص جديد',
          phone: phone ?? '',
          relationTag: relationTag ?? 'معارف',
          netBalance: netBalance ?? 0,
          dueDate: dueDate,
        );
    _setStateAndPersist(state.copyWith(people: [...state.people, newP]));
  }

  void updatePersonBalance(String personId, double delta, [String? note]) {
    final updated = state.people.map((p) {
      if (p.id == personId) {
        return p.copyWith(netBalance: p.netBalance + delta);
      }
      return p;
    }).toList();
    _setStateAndPersist(state.copyWith(people: updated));
  }

  void updatePersonBalanceByName(String name, double delta, [String? note]) {
    final idx = state.people.indexWhere((p) => p.name == name);
    if (idx != -1) {
      updatePersonBalance(state.people[idx].id, delta, note);
    } else {
      addPerson(
        person: PersonAccount(
          id: DateTime.now().microsecondsSinceEpoch.toString(),
          name: name,
          phone: '',
          relationTag: 'معارف',
          netBalance: delta,
        ),
      );
    }
  }

  /// Recomputes every person's balance from their ledger, so editing or
  /// deleting a transaction moves the balance with it.
  void refreshPeopleBalances() {
    if (state.people.isEmpty) return;
    final updated = [for (final p in state.people) _rebalanced(p)];
    _setStateAndPersist(state.copyWith(people: updated));
  }

  /// A person who already had a balance before the ledger existed keeps that
  /// number as their opening balance, so nobody's total drops to zero when
  /// this ships.
  PersonAccount _rebalanced(PersonAccount p) {
    final ledger =
        buildPersonLedger(person: p, transactions: state.transactions);
    if (ledger.entries.isEmpty && ledger.unclassified.isEmpty) {
      if (p.openingBalance == 0 && p.netBalance != 0) {
        return p.copyWith(openingBalance: p.netBalance);
      }
      return p;
    }
    return p.copyWith(netBalance: ledger.closingBalance);
  }

  /// Finds a person the way people actually type names.
  PersonAccount? findPersonByName(String name) {
    for (final p in state.people) {
      if (samePersonName(p.name, name)) return p;
    }
    return null;
  }

  PersonLedger? ledgerFor(String personId) {
    for (final p in state.people) {
      if (p.id == personId) {
        return buildPersonLedger(person: p, transactions: state.transactions);
      }
    }
    return null;
  }

  /// Records a debt with a person, creating the person when the name is new.
  /// A null [direction] keeps the amount but marks the row unclassified
  /// instead of guessing which way the money went.
  void recordPersonDebt({
    required String name,
    required double amount,
    required String? direction,
    DateTime? date,
    String? note,
    String? situationMark,
  }) {
    final clean = name.trim();
    if (clean.isEmpty || amount <= 0) return;
    var person = findPersonByName(clean);
    if (person == null) {
      person = PersonAccount(
        id: DateTime.now().microsecondsSinceEpoch.toString(),
        name: clean,
        phone: '',
        relationTag: 'معارف',
        netBalance: 0,
      );
      _setStateAndPersist(state.copyWith(people: [...state.people, person]));
    }
    final tx = FekraTransaction(
      id: '${DateTime.now().microsecondsSinceEpoch}-d',
      type: direction == 'lent_to_them' || direction == 'repayment_paid'
          ? TransactionType.personLent
          : TransactionType.personBorrowed,
      amount: amount,
      category: 'الناس',
      description: (note == null || note.trim().isEmpty)
          ? 'عملية مع ${person.name}'
          : note.trim(),
      date: date ?? DateTime.now(),
      personName: person.name,
      personId: person.id,
      debtDirection: direction ?? 'unknown',
      situationMark: (situationMark == null || situationMark.trim().isEmpty)
          ? null
          : situationMark.trim(),
      createdAt: DateTime.now(),
    );
    _setStateAndPersist(
        state.copyWith(transactions: [tx, ...state.transactions]));
    refreshPeopleBalances();
  }

  // ───────────────────────── الأولاد ودروسهم ─────────────────────────

  /// بيضيف ولد ويحفظ. الاسم لوحده كفاية؛ الباقي اختياري.
  Kid addKid({
    required String name,
    int? age,
    String school = '',
    double? allowanceAmount,
    String allowanceMode = Kid.allowanceExpense,
  }) {
    final kid = Kid(
      id: DateTime.now().microsecondsSinceEpoch.toString(),
      name: name.trim(),
      age: age,
      school: school.trim(),
      allowanceAmount: allowanceAmount,
      allowanceMode: allowanceMode,
    );
    _setStateAndPersist(state.copyWith(kids: [...state.kids, kid]));
    return kid;
  }

  void updateKid(Kid kid) {
    final kids = [for (final k in state.kids) k.id == kid.id ? kid : k];
    _setStateAndPersist(state.copyWith(kids: kids));
  }

  /// مسح الولد بيمسح دروسه ومواعيدها من "مواعيدي" كمان، عشان ما يفضلش
  /// ميعاد بيضرب لولد مش موجود.
  void deleteKid(String kidId) {
    final gone = state.kidLessons.where((l) => l.kidId == kidId).toList();
    final goneEventIds = <String>{for (final l in gone) ...l.eventIds};
    _setStateAndPersist(state.copyWith(
      kids: state.kids.where((k) => k.id != kidId).toList(),
      kidLessons: state.kidLessons.where((l) => l.kidId != kidId).toList(),
      events: state.events.where((e) => !goneEventIds.contains(e.id)).toList(),
    ));
    for (final id in goneEventIds) {
      SmartReminderService.cancelEventNotifications(id);
    }
  }

  /// بيحفظ الحصة وبيولّد مواعيدها الأسبوعية في "مواعيدي" (٨ أسابيع قدام)،
  /// ومعاها التذكير اللي قبلها بنص ساعة.
  void saveKidLesson(KidLesson lesson) {
    final exists = state.kidLessons.any((l) => l.id == lesson.id);
    final oldEventIds = exists
        ? (state.kidLessons.firstWhere((l) => l.id == lesson.id).eventIds)
        : const <String>[];
    final eventIds = _materializeKidLesson(lesson);
    final saved = lesson.copyWith(eventIds: eventIds);
    final lessons = exists
        ? [for (final l in state.kidLessons) l.id == saved.id ? saved : l]
        : [...state.kidLessons, saved];
    final removed = oldEventIds.toSet().difference(eventIds.toSet());
    _setStateAndPersist(state.copyWith(
      kidLessons: lessons,
      events: state.events.where((e) => !removed.contains(e.id)).toList(),
    ));
    for (final id in removed) {
      SmartReminderService.cancelEventNotifications(id);
    }
  }

  void deleteKidLesson(String lessonId) {
    final lesson = state.kidLessons.where((l) => l.id == lessonId).toList();
    if (lesson.isEmpty) return;
    final eventIds = lesson.first.eventIds.toSet();
    _setStateAndPersist(state.copyWith(
      kidLessons: state.kidLessons.where((l) => l.id != lessonId).toList(),
      events: state.events.where((e) => !eventIds.contains(e.id)).toList(),
    ));
    for (final id in eventIds) {
      SmartReminderService.cancelEventNotifications(id);
    }
  }

  /// المواعيد الأسبوعية اللي بتتنزل في "مواعيدي" من حصة واحدة.
  List<String> _materializeKidLesson(KidLesson lesson) {
    final kid = state.kids.where((k) => k.id == lesson.kidId).toList();
    final kidName = kid.isEmpty ? '' : kid.first.name;
    final weekday = weekdayFromArabic(lesson.day);
    if (weekday == null) return const [];
    final now = DateTime.now();
    var day =
        DateTime(now.year, now.month, now.day, lesson.hour, lesson.minute);
    while (day.weekday != weekday || !day.isAfter(now)) {
      day = day.add(const Duration(days: 1));
    }
    final ids = <String>[];
    for (var i = 0; i < 8; i++) {
      final start = day.add(Duration(days: 7 * i));
      final ev = FekraEvent(
        id: '${lesson.id}-e$i',
        title:
            kidName.isEmpty ? lesson.subject : '${lesson.subject} — $kidName',
        type: EventType.personal,
        startTime: start,
        endTime: start.add(const Duration(hours: 1)),
        linkedAmount: lesson.amount,
        linkedTxType: TransactionType.expense,
      );
      ids.add(ev.id);
      addEvent(event: ev, scheduleReminders: true);
    }
    return ids;
  }

  /// "دفعت دروس الشهر" لولد واحد: سطر واحد في المحفظة بمجموع حصصه الشهرية،
  /// زي ما الموك بيورّي.
  String? payKidMonthlyLessons(String kidId) {
    final kid = state.kids.where((k) => k.id == kidId).toList();
    if (kid.isEmpty) return null;
    final total = kidMonthlyLessons(state.kidLessons, kidId);
    if (total <= 0) return null;
    return addTransaction(
      type: TransactionType.expense,
      amount: total,
      category: 'دروس',
      description: 'دروس ${kid.first.name}',
      isRecurringSub: true,
    );
  }

  /// "دفعت" على حصة بتتحسب كل جلسة.
  String? payKidLesson(String lessonId) {
    final lesson = state.kidLessons.where((l) => l.id == lessonId).toList();
    if (lesson.isEmpty) return null;
    final l = lesson.first;
    final kid = state.kids.where((k) => k.id == l.kidId).toList();
    final kidName = kid.isEmpty ? '' : kid.first.name;
    return addTransaction(
      type: TransactionType.expense,
      amount: l.amount,
      category: 'دروس',
      description: kidName.isEmpty ? l.subject : '${l.subject} — $kidName',
    );
  }

  /// Gives an unclassified row its direction.
  void classifyTransaction(String transactionId, String direction) {
    final updated = [
      for (final t in state.transactions)
        t.id == transactionId ? t.copyWith(debtDirection: direction) : t,
    ];
    _setStateAndPersist(state.copyWith(transactions: updated));
    refreshPeopleBalances();
  }

  /// Two rows for the same person become one: transactions move over and the
  /// opening balances add up.
  void mergePeople(String fromId, String toId) {
    if (fromId == toId) return;
    PersonAccount? from;
    PersonAccount? to;
    for (final p in state.people) {
      if (p.id == fromId) from = p;
      if (p.id == toId) to = p;
    }
    if (from == null || to == null) return;
    final people = <PersonAccount>[];
    for (final p in state.people) {
      if (p.id == fromId) continue;
      people.add(p.id == toId
          ? p.copyWith(openingBalance: p.openingBalance + from.openingBalance)
          : p);
    }
    final moved = [
      for (final t in state.transactions)
        t.personId == fromId ? t.copyWith(personId: toId) : t,
    ];
    _setStateAndPersist(state.copyWith(people: people, transactions: moved));
    refreshPeopleBalances();
  }

  /// One-time fold of the old local people/debts into the account list, so a
  /// person created by the voice router before this change is not lost and is
  /// not created twice.
  Future<void> importLegacyPeople(AppDatabase db) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      if (prefs.getBool('fekra_people_import_v1') ?? false) return;
      final rows = await db.select(db.peopleTable).get();
      final debts = await db.select(db.debtRecordsTable).get();
      if (rows.isEmpty) {
        await prefs.setBool('fekra_people_import_v1', true);
        return;
      }
      final people = List<PersonAccount>.from(state.people);
      final txns = List<FekraTransaction>.from(state.transactions);
      final idMap = <String, String>{};

      for (final row in rows) {
        final existing =
            people.where((p) => samePersonName(p.name, row.fullName)).toList();
        if (existing.isNotEmpty) {
          idMap[row.id] = existing.first.id;
          if (row.netBalance != 0) {
            final i = people.indexWhere((p) => p.id == existing.first.id);
            people[i] = people[i].copyWith(
              openingBalance: people[i].openingBalance + row.netBalance,
            );
          }
        } else {
          final id = row.id;
          idMap[row.id] = id;
          people.add(PersonAccount(
            id: id,
            name: row.fullName,
            phone: row.phone ?? '',
            relationTag: 'معارف',
            netBalance: row.netBalance,
            openingBalance: row.netBalance,
          ));
        }
      }

      for (final d in debts) {
        final personId = idMap[d.personId];
        if (personId == null) continue;
        if (txns.any((t) => t.id == d.id)) continue;
        txns.add(FekraTransaction(
          id: d.id,
          type: d.direction == 'lent_to_them' || d.direction == 'repayment_paid'
              ? TransactionType.personLent
              : TransactionType.personBorrowed,
          amount: d.amount,
          category: 'الناس',
          description: d.note?.trim().isNotEmpty == true
              ? d.note!.trim()
              : 'عملية مرحّلة',
          date: d.createdAt,
          personId: personId,
          personName: people.firstWhere((p) => p.id == personId).name,
          debtDirection: d.direction,
        ));
      }

      _setStateAndPersist(state.copyWith(people: people, transactions: txns));
      refreshPeopleBalances();
      await prefs.setBool('fekra_people_import_v1', true);
    } catch (e) {
      debugPrint('People import skipped: $e');
    }
  }

  void splitBill({
    required double totalAmount,
    required List<String> personIds,
    String? description,
  }) {
    if (personIds.isEmpty || totalAmount <= 0) return;
    // Apply the bill-rounding setting (0 = exact amounts). When rounding,
    // friends' shares are rounded and the user's own share absorbs the
    // remainder so the total always adds up.
    final rounding = state.settings.billSplitRounding;
    var share = totalAmount / (personIds.length + 1); // User + friends
    if (rounding > 0) {
      share = (share / rounding).round() * rounding.toDouble();
    }
    final myShare = (totalAmount - share * personIds.length)
        .clamp(0, double.infinity)
        .toDouble();
    final label = (description ?? '').trim().isEmpty ? 'مشتركة' : description!.trim();
    final now = DateTime.now();
    final stamp = now.microsecondsSinceEpoch;

    // كل نصيب بيتكتب سطر حقيقي في دفتر الشخص، مش رقم على الرصيد بس. الرصيد
    // بيتحسب من الدفتر (refreshPeopleBalances)، فأي رقم مكتوب على الرصيد لوحده
    // كان بيتمسح أول ما الدفتر يتقرأ تاني.
    final rows = <FekraTransaction>[];
    for (var i = 0; i < personIds.length; i++) {
      final pid = personIds[i];
      var name = '';
      for (final p in state.people) {
        if (p.id == pid) name = p.name;
      }
      rows.add(FekraTransaction(
        id: '$stamp-s$i',
        type: TransactionType.personLent,
        amount: share,
        category: 'الناس',
        description: 'نصيبه من فاتورة: $label',
        date: now,
        personId: pid,
        personName: name.isEmpty ? null : name,
        debtDirection: 'lent_to_them',
        createdAt: now,
      ));
    }
    rows.add(FekraTransaction(
      id: '$stamp-me',
      type: TransactionType.expense,
      amount: myShare,
      category: 'طعام',
      description: 'نصيبي من فاتورة: $label',
      date: now,
    ));
    _setStateAndPersist(state.copyWith(transactions: [...rows, ...state.transactions]));
    refreshPeopleBalances();
  }

  void addCategory(String cat) {
    if (cat.trim().isEmpty) return;
    final current = state.settings.categories;
    if (!current.contains(cat.trim())) {
      _setStateAndPersist(
        state.copyWith(
          settings:
              state.settings.copyWith(categories: [...current, cat.trim()]),
        ),
      );
    }
  }

  void removeCategory(String cat) {
    _setStateAndPersist(
      state.copyWith(
        settings: state.settings.copyWith(
          categories: state.settings.categories.where((c) => c != cat).toList(),
        ),
      ),
    );
  }

  void toggleBank(String bank) {
    final current = state.settings.allowedBanks;
    final updated = current.contains(bank)
        ? current.where((b) => b != bank).toList()
        : [...current, bank];
    _setStateAndPersist(
      state.copyWith(
        settings: state.settings.copyWith(allowedBanks: updated),
      ),
    );
  }

  void completeAuth(AuthResult result) {
    // In memory only. Writing the state (or stamping it as newer) before the
    // account copy is read is what let an empty install overwrite a full
    // account; the pull below is what decides.
    // اسم جوجل مش اسمه: كتير من الحسابات اسمها "Mr Mostafa" أو اسم حساب قديم،
    // وكان بيكتب فوق الاسم الحقيقي في البروفايل مع كل دخول. بنملا الاسم بس لو
    // البروفايل مفيهوش اسم أصلاً.
    final providerName = (result.displayName ?? '').trim();
    final keepName = state.profile.fullName.trim().isNotEmpty;
    state = state.copyWith(
      isGuest: result.provider == 'guest',
      authProviderName: result.provider,
      profile: providerName.isNotEmpty && !keepName
          ? state.profile.copyWith(fullName: providerName)
          : state.profile,
    );
    _saveAuthFlag(true);
    if (kEnableCloudSync) unawaited(syncFromCloud());
  }

  void signOut() {
    _setStateAndPersist(
        state.copyWith(isGuest: false, authProviderName: 'None'));
    _saveAuthFlag(false);
    CloudSync.reset();
    // End the Supabase session too, otherwise the next visit to the sign-in
    // screen finds the old session and signs straight back in.
    try {
      unawaited(Supabase.instance.client.auth.signOut());
    } catch (_) {}
  }

  Future<void> _saveAuthFlag(bool loggedIn) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool('hasLocalAuthSession', loggedIn);
    } catch (_) {}
  }

  /// Pull the cloud copy for the signed-in user and merge it in.
  /// No-op while [kEnableCloudSync] is false.
  /// Returns false when the account copy could not be read at all (offline,
  /// server unreachable). Callers use that to avoid showing an empty app.
  bool _adminChecked = false;
  bool _isAdmin = false;

  /// هل الحساب ده أدمن؟ بتتسأل مرة واحدة في التشغيل وبتتخزن.
  Future<bool> ensureAdminChecked() async {
    if (_adminChecked) return _isAdmin;
    try {
      final r = await Supabase.instance.client.rpc('admin_is_admin');
      _isAdmin = r == true;
    } catch (_) {
      _isAdmin = false;
    }
    _adminChecked = true;
    return _isAdmin;
  }

  /// نفس حكم [FekraState.dataReady] بس من غير ما الشاشة تاخد الكنترولر.
  bool get hasLocalProfile => state.hasLocalProfile;

  final Completer<void> _firstSync = Completer<void>();

  /// بتستنى أول مزامنة تخلص (أو مهلة قصيرة) عشان الشيت ما يفتحش على بروفايل
  /// لسه ما وصلش من الحساب.
  Future<void> waitForProfileReady(
      {Duration timeout = const Duration(seconds: 8)}) async {
    if (state.cloudSynced || hasLocalProfile) return;
    if (!_firstSync.isCompleted) {
      await _firstSync.future.timeout(timeout, onTimeout: () {});
    }
  }

  /// حساب تاني على نفس الموبايل: بنفضّي بيانات الحساب القديم من على الجهاز
  /// قبل أول مزامنة، وإلا الدمج بيخلّي بروفايل الشخص القديم هو اللي يظهر
  /// للحساب الجديد (الدمج بيفضّل المحلي لو مش فاضي).
  /// مش بنمسح حاجة من السيرفر: الحساب القديم زي ما هو.
  Future<void> switchAccountIfNeeded(String uid) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final previous = prefs.getString('fekra_active_uid');
      if (previous != null && previous != uid) {
        state = FekraState(
          profile: const UserProfile(
            fullName: '',
            profession: '',
            currency: 'ج.م',
            monthlySalary: 0,
            salaryDay: 1,
            workDays: [],
            workStartHour: 9,
            workEndHour: 17,
            targetSkill: '',
            vacationStudyMinutes: 60,
          ),
          settings: AppSettings(lastSyncTime: DateTime.now()),
          vault: const EmergencyVaultConfig(),
        );
        _persistState(state);
      }
      await prefs.setString('fekra_active_uid', uid);
    } catch (e) {
      debugPrint('switchAccountIfNeeded warning: $e');
    }
  }

  Future<bool> syncFromCloud() async {
    if (!kEnableCloudSync) return true;
    unawaited(ChatSync.pull());
    unawaited(VaultWatchService.sync(state.vault));
    // Skills live in the local database; read them in so the snapshot this
    // device sends carries them, and so the pull can fill them back.
    final db = _db;
    if (db != null) await _loadSkillsFromDb(db);
    var ok = false;
    try {
      ok = await CloudSync.syncNow(
        readLocal: () => _encodeState(state),
        apply: _applyCloudState,
      );
    } catch (e) {
      debugPrint('syncFromCloud failed: $e');
      ok = false;
    }
    // الشاشة عمرها ما تقعد مستنية المزامنة: حتى لو فشلت (نت مقطوع، واي فاي
    // بس والموبايل على الداتا، VPN)، بنقفل مرحلة التحميل ونعرض اللي على
    // الجهاز. غير كده الرئيسية تفضل «بيحمل بروفايلك» للأبد.
    if (!state.cloudSynced) state = state.copyWith(cloudSynced: true);
    if (!_firstSync.isCompleted) _firstSync.complete();
    if (ok) {
      // بعد ما البروفايل بقى جاهز، وبعيد عن مسار الشاشة.
      unawaited(syncHealthVaultInBackground());
      // الكاش بقى موجود للحساب ده على الجهاز: من هنا ورايح التطبيق بيفتح من
      // الكاش فورًا والمزامنة بتشتغل ورا الشاشات.
      try {
        final uid = Supabase.instance.client.auth.currentUser?.id;
        if (uid != null) {
          final prefs = await SharedPreferences.getInstance();
          await prefs.setBool('fekra_cache_ready_$uid', true);
        }
      } catch (_) {}
    }
    return ok;
  }

  /// Real manual sync: pushes the full local snapshot to the cloud.
  /// Returns true on success.
  Future<bool> syncNow() async {
    if (!kEnableCloudSync) return false;
    final ok =
        await CloudSync.pushNow(() => _encodeState(state), _applyCloudState);
    if (ok) {
      _setStateAndPersist(
        state.copyWith(
          settings: state.settings.copyWith(lastSyncTime: DateTime.now()),
        ),
      );
    }
    return ok;
  }

  void resetAppData() {
    if (kEnableCloudSync) CloudSync.deleteRemote();
    _setStateAndPersist(
      FekraState(
        profile: const UserProfile(
          fullName: '',
          profession: '',
          currency: 'ج.م',
          monthlySalary: 0,
          salaryDay: 1,
          workDays: ['الأحد', 'الإثنين', 'الثلاثاء', 'الأربعاء', 'الخميس'],
          workStartHour: 9,
          workEndHour: 17,
          targetSkill: '',
        ),
        settings: AppSettings(lastSyncTime: DateTime.now()),
        vault: const EmergencyVaultConfig(),
      ),
    );
  }

  Set<String> get transactionIdSnapshot => state.transactions.map((t) => t.id).toSet();
  Set<String> get eventIdSnapshot => state.events.map((e) => e.id).toSet();

  /// Removes rows that a confirmed voice save added to the state. The Undo
  /// button used to delete only the database rows, so the transaction stayed in
  /// the wallet, stayed in the totals and was pushed to the cloud while the
  /// snackbar said it had been undone.
  void removeRows({
    Set<String> transactionIds = const {},
    Set<String> eventIds = const {},
  }) {
    if (transactionIds.isEmpty && eventIds.isEmpty) return;
    final keptTxs = [
      for (final t in state.transactions)
        if (!transactionIds.contains(t.id)) t,
    ];
    // A person's balance is rebuilt from their ledger without the opening
    // balance backfill: an undo must be able to take a debt back to zero.
    final people = [
      for (final p in state.people)
        p.copyWith(
          netBalance:
              buildPersonLedger(person: p, transactions: keptTxs).closingBalance,
        ),
    ];
    _setStateAndPersist(state.copyWith(
      transactions: keptTxs,
      events: [
        for (final e in state.events)
          if (!eventIds.contains(e.id)) e,
      ],
      people: people,
    ));
  }

  void queueOfflineVoice(String rawText) {
    final log = OfflineVoiceLog(
      id: DateTime.now().microsecondsSinceEpoch.toString(),
      rawText: rawText,
      createdAt: DateTime.now(),
    );
    state = state.copyWith(
      offlineVoiceLogs: [...state.offlineVoiceLogs, log],
    );
  }

  void removeOfflineLog(String id) {
    state = state.copyWith(
      offlineVoiceLogs:
          state.offlineVoiceLogs.where((l) => l.id != id).toList(),
    );
  }
}

final fekraProvider = StateNotifierProvider<FekraNotifier, FekraState>((ref) {
  return FekraNotifier();
});

/// Reading the free gaps out of the whole state: work hours and work days,
/// appointments, quiet hours and prayer times.
///
/// The evening suggestion, the two gap buttons and the tap on the notification
/// all go through here, so they can never disagree about what "free" means.
extension GapSuggestionsOnState on FekraState {
  MuslimSettings? get resolvedMuslimSettings =>
      muslim.isEmpty ? null : MuslimSettings.fromJson(muslim);

  List<DateTime> prayerTimesForDay(DateTime day) =>
      GapSuggestionService.prayerTimesFor(day, resolvedMuslimSettings);

  /// The best free stretch of [day], or null when the day has no room.
  FreeGap? bestGapFor(DateTime day) => GapSuggestionService.bestGapFor(
        day: day,
        events: events,
        profile: profile,
        settings: settings,
        prayerTimes: prayerTimesForDay(day),
      );

  /// True when [start]..[end] is still free: nothing booked, no work hours, no
  /// quiet hours and no prayer inside it.
  bool isSlotFree(DateTime start, DateTime end) =>
      GapSuggestionService.isSlotFree(
        start: start,
        end: end,
        events: events,
        profile: profile,
        settings: settings,
        prayerTimes: prayerTimesForDay(start),
      );
}
