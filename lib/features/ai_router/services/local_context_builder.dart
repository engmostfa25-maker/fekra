import 'package:drift/drift.dart';
import 'package:intl/intl.dart';
import '../../../database/app_database.dart';
import '../../../models/fekra_models.dart';
import '../../../providers/fekra_provider.dart';

class ContextEventSummary {
  final String title;
  final String category;
  final DateTime startTime;
  final bool isCompleted;

  const ContextEventSummary({
    required this.title,
    required this.category,
    required this.startTime,
    required this.isCompleted,
  });

  Map<String, dynamic> toJson() => {
        'title': title,
        'category': category,
        'time': DateFormat('HH:mm').format(startTime),
        'date': DateFormat('yyyy-MM-dd').format(startTime),
        'completed': isCompleted,
      };
}

class ContextPersonDebtSummary {
  final String name;
  final double netBalance; // > 0 owed to user, < 0 user owes them

  const ContextPersonDebtSummary({
    required this.name,
    required this.netBalance,
  });

  Map<String, dynamic> toJson() => {
        'name': name,
        'amount': netBalance.abs(),
        'direction': netBalance >= 0 ? 'lent_to_them' : 'borrowed_from_them',
      };
}

class ContextSkillSummary {
  final String skillTitle;
  final double progressPercent;
  final int dailyMinutes;
  final String? nextStepTitle;
  final int? nextStepWeek;

  const ContextSkillSummary({
    required this.skillTitle,
    required this.progressPercent,
    required this.dailyMinutes,
    this.nextStepTitle,
    this.nextStepWeek,
  });

  Map<String, dynamic> toJson() => {
        'skill_title': skillTitle,
        'progress_percent': progressPercent.round(),
        'daily_minutes': dailyMinutes,
        if (nextStepTitle != null) 'next_step': nextStepTitle,
        if (nextStepWeek != null) 'next_week': nextStepWeek,
      };
}

class LocalAssistantSnapshot {
  final String currency;
  final DateTime generatedAt;
  final List<ContextEventSummary> todayEvents;
  final List<ContextEventSummary> tomorrowEvents;
  final List<ContextEventSummary> weekEvents;
  final double todayExpenses;
  final double todayIncome;
  final double monthExpenses;
  final double monthIncome;
  final double? availableBalance;
  final double? monthlyBudgetLimit;
  final double totalOwedToYou;
  final double totalYouOwe;
  final List<ContextPersonDebtSummary> openDebts;
  final int debtRecordsCount;
  final List<ContextSkillSummary> activeSkills;
  final Map<String, String>? prayerTimes;

  const LocalAssistantSnapshot({
    this.currency = 'ج.م',
    required this.generatedAt,
    this.todayEvents = const [],
    this.tomorrowEvents = const [],
    this.weekEvents = const [],
    this.todayExpenses = 0,
    this.todayIncome = 0,
    this.monthExpenses = 0,
    this.monthIncome = 0,
    this.availableBalance,
    this.monthlyBudgetLimit,
    this.totalOwedToYou = 0,
    this.totalYouOwe = 0,
    this.openDebts = const [],
    this.debtRecordsCount = 0,
    this.activeSkills = const [],
    this.prayerTimes,
  });

  /// Privacy-safe compact JSON payload suitable for Edge Function context injection.
  Map<String, dynamic> toCompactPayload(String scope) {
    final map = <String, dynamic>{
      'scope': scope,
      'currency': currency,
      'date': DateFormat('yyyy-MM-dd').format(generatedAt),
    };

    if (scope == 'today' || scope == 'this_week' || scope == 'general') {
      map['today_events'] = todayEvents.take(8).map((e) => e.toJson()).toList();
      map['tomorrow_events'] = tomorrowEvents.take(5).map((e) => e.toJson()).toList();
      if (scope == 'this_week' || scope == 'general') {
        map['week_events_count'] = weekEvents.length;
        map['week_events'] = weekEvents.take(10).map((e) => e.toJson()).toList();
      }
      if (prayerTimes != null && prayerTimes!.isNotEmpty) {
        map['prayer_times'] = prayerTimes;
      }
    }

    if (scope == 'budget' || scope == 'today' || scope == 'general') {
      map['budget'] = {
        'today_expenses': todayExpenses,
        'today_income': todayIncome,
        'month_expenses': monthExpenses,
        'month_income': monthIncome,
        if (availableBalance != null) 'available_balance': availableBalance,
        if (monthlyBudgetLimit != null) 'monthly_budget_limit': monthlyBudgetLimit,
      };
    }

    if (scope == 'debts' || scope == 'general') {
      map['debts'] = {
        'total_owed_to_you': totalOwedToYou,
        'total_you_owe': totalYouOwe,
        'open_people': openDebts.take(8).map((d) => d.toJson()).toList(),
        'records_count': debtRecordsCount,
      };
    }

    if (scope == 'skills' || scope == 'general') {
      map['skills'] = activeSkills.take(5).map((s) => s.toJson()).toList();
    }

    return map;
  }
}

class LocalContextBuilder {
  /// Infers requested scope ('today', 'this_week', 'debts', 'budget', 'skills', 'general') from Arabic/Franco text.
  static String detectScope(String text) {
    final lower = text.toLowerCase();
    if (lower.contains('دين') ||
        lower.contains('ديون') ||
        lower.contains('فلوس عند') ||
        lower.contains('فلوس عندي') ||
        lower.contains('عليا لمين') ||
        lower.contains('عليا فلوس') ||
        lower.contains('ليا عند مين') ||
        lower.contains('مين ليه') ||
        lower.contains('مين عليه') ||
        lower.contains('استلف') ||
        lower.contains('سلف')) {
      return 'debts';
    }
    if (lower.contains('صرف') ||
        lower.contains('مصروف') ||
        lower.contains('مصاريف') ||
        lower.contains('ميزاني') ||
        lower.contains('رصيد') ||
        lower.contains('قبض') ||
        lower.contains('إيراد') ||
        lower.contains('ايراد') ||
        lower.contains('فلوس') ||
        lower.contains('جنيه')) {
      return 'budget';
    }
    if (lower.contains('مهار') ||
        lower.contains('خطة') ||
        lower.contains('خطه') ||
        lower.contains('كورس') ||
        lower.contains('تعلم') ||
        lower.contains('رودماب')) {
      return 'skills';
    }
    if (lower.contains('الأسبوع') || lower.contains('الاسبوع') || lower.contains('اسبوع')) {
      return 'this_week';
    }
    if (lower.contains('النهاردة') ||
        lower.contains('النهارده') ||
        lower.contains('بكرة') ||
        lower.contains('بكره') ||
        lower.contains('جدول') ||
        lower.contains('ميعاد') ||
        lower.contains('مواعيد') ||
        lower.contains('حصة') ||
        lower.contains('حصه') ||
        lower.contains('دروس') ||
        lower.contains('محاضر') ||
        lower.contains('صلاة') ||
        lower.contains('صلاه') ||
        lower.contains('عندي إيه') ||
        lower.contains('عندي ايه')) {
      return 'today';
    }
    return 'general';
  }

  /// Queries Drift tables and merges in-memory state (deduplicated) to build a privacy-safe snapshot.
  static Future<LocalAssistantSnapshot> buildSnapshot({
    required AppDatabase db,
    FekraState? appState,
    Map<String, String>? prayerTimes,
    DateTime? nowOverride,
  }) async {
    final now = nowOverride ?? DateTime.now();
    final todayStart = DateTime(now.year, now.month, now.day);
    final tomorrowStart = todayStart.add(const Duration(days: 1));
    final dayAfterTomorrowStart = todayStart.add(const Duration(days: 2));
    final weekEnd = todayStart.add(const Duration(days: 7));
    final monthStart = DateTime(now.year, now.month, 1);

    // 1. Events (Drift EventsTable + unsynced FekraState.events)
    final dbEvents = await (db.select(db.eventsTable)
          ..orderBy([(t) => OrderingTerm.asc(t.startTime)]))
        .get();

    final combinedEvents = <ContextEventSummary>[
      for (final row in dbEvents)
        ContextEventSummary(
          title: row.title,
          category: row.category,
          startTime: row.startTime,
          isCompleted: row.isCompleted,
        ),
    ];
    if (appState != null) {
      for (final ev in appState.events) {
        final alreadyPresent = combinedEvents.any(
          (e) => e.title == ev.title && e.startTime == ev.startTime,
        );
        if (!alreadyPresent) {
          combinedEvents.add(ContextEventSummary(
            title: ev.title,
            category: ev.type == EventType.skill
                ? 'career_skill'
                : (ev.type == EventType.work ? 'appointment' : 'general'),
            startTime: ev.startTime,
            isCompleted: ev.isCompleted,
          ));
        }
      }
      combinedEvents.sort((a, b) => a.startTime.compareTo(b.startTime));
    }

    final todayEvents = combinedEvents
        .where((e) => !e.startTime.isBefore(todayStart) && e.startTime.isBefore(tomorrowStart))
        .toList();
    final tomorrowEvents = combinedEvents
        .where((e) => !e.startTime.isBefore(tomorrowStart) && e.startTime.isBefore(dayAfterTomorrowStart))
        .toList();
    final weekEvents = combinedEvents
        .where((e) => !e.startTime.isBefore(todayStart) && e.startTime.isBefore(weekEnd))
        .toList();

    // 2. Transactions (Drift TransactionsTable + unsynced FekraState.transactions)
    final dbTxs = await db.select(db.transactionsTable).get();
    final seenTxKeys = <String>{};
    double todayExp = 0;
    double todayInc = 0;
    double monthExp = 0;
    double monthInc = 0;

    void accumulateTx(String type, double amount, DateTime date, String desc) {
      final key = '${type}_${amount.toStringAsFixed(2)}_${date.year}-${date.month}-${date.day}_$desc';
      if (!seenTxKeys.add(key)) return;
      final isToday = !date.isBefore(todayStart) && date.isBefore(tomorrowStart);
      final isThisMonth = !date.isBefore(monthStart);
      if (type == 'expense') {
        if (isToday) todayExp += amount;
        if (isThisMonth) monthExp += amount;
      } else if (type == 'income') {
        if (isToday) todayInc += amount;
        if (isThisMonth) monthInc += amount;
      }
    }

    for (final tx in dbTxs) {
      accumulateTx(tx.type, tx.amount, tx.transactionDate, tx.note ?? '');
    }
    if (appState != null) {
      for (final tx in appState.transactions) {
        if (tx.type == TransactionType.expense) {
          accumulateTx('expense', tx.amount, tx.date, tx.description);
        } else if (tx.type == TransactionType.income) {
          accumulateTx('income', tx.amount, tx.date, tx.description);
        }
      }
    }

    // 3. People & DebtRecordsTable
    final dbPeople = await db.select(db.peopleTable).get();
    final dbDebtRecords = await db.select(db.debtRecordsTable).get();
    final peopleByName = <String, ContextPersonDebtSummary>{};

    for (final p in dbPeople) {
      peopleByName[p.fullName.trim()] = ContextPersonDebtSummary(
        name: p.fullName.trim(),
        netBalance: p.netBalance,
      );
    }
    if (appState != null) {
      for (final p in appState.people) {
        final name = p.name.trim();
        if (!peopleByName.containsKey(name)) {
          peopleByName[name] = ContextPersonDebtSummary(
            name: name,
            netBalance: p.netBalance,
          );
        }
      }
    }

    final openDebts = peopleByName.values
        .where((p) => p.netBalance.abs() > 0.01)
        .toList()
      ..sort((a, b) => b.netBalance.abs().compareTo(a.netBalance.abs()));

    final totalOwedToYou = openDebts
        .where((p) => p.netBalance > 0)
        .fold(0.0, (s, p) => s + p.netBalance);
    final totalYouOwe = openDebts
        .where((p) => p.netBalance < 0)
        .fold(0.0, (s, p) => s + p.netBalance.abs());

    // 4. Skill Roadmaps & Next Scheduled Step
    final roadmaps = await (db.select(db.skillRoadmapsTable)
          ..orderBy([(t) => OrderingTerm.desc(t.createdAt)]))
        .get();
    final activeSkills = <ContextSkillSummary>[];
    for (final rm in roadmaps) {
      final steps = await db.getStepsForRoadmap(rm.id);
      SkillStepData? nextStep;
      for (final step in steps) {
        if (!step.isCompleted) {
          nextStep = step;
          break;
        }
      }
      activeSkills.add(ContextSkillSummary(
        skillTitle: rm.skillTitle,
        progressPercent: rm.progressPercent,
        dailyMinutes: rm.dailyMinutes,
        nextStepTitle: nextStep?.title,
        nextStepWeek: nextStep?.weekNumber,
      ));
    }

    return LocalAssistantSnapshot(
      currency: appState?.profile.currency ?? 'ج.م',
      generatedAt: now,
      todayEvents: todayEvents,
      tomorrowEvents: tomorrowEvents,
      weekEvents: weekEvents,
      todayExpenses: todayExp,
      todayIncome: todayInc,
      monthExpenses: monthExp,
      monthIncome: monthInc,
      availableBalance: appState?.availableBalance,
      monthlyBudgetLimit: appState?.settings.monthlyBudgetLimit,
      totalOwedToYou: totalOwedToYou,
      totalYouOwe: totalYouOwe,
      openDebts: openDebts,
      debtRecordsCount: dbDebtRecords.length,
      activeSkills: activeSkills,
      prayerTimes: prayerTimes,
    );
  }

  /// Generates a concise, natural Egyptian Arabic reply strictly grounded in [snapshot].
  static String buildGroundedReply({
    required String scope,
    required LocalAssistantSnapshot snapshot,
    String rawQuery = '',
  }) {
    final cur = snapshot.currency;
    final lower = rawQuery.toLowerCase();

    if (scope == 'debts') {
      if (snapshot.openDebts.isEmpty) {
        return 'مفيش أي ديون أو حسابات مفتوحة مسجلة عندك حالياً في دفتر الأشخاص.';
      }
      final owedToYouList = snapshot.openDebts.where((d) => d.netBalance > 0).toList();
      final youOweList = snapshot.openDebts.where((d) => d.netBalance < 0).toList();
      final buf = StringBuffer();

      final askingWhoOweYou = lower.contains('ليا عند') || lower.contains('مين عليه');
      final askingWhoYouOwe = lower.contains('عليا') || lower.contains('مين ليه');

      if (!askingWhoYouOwe && owedToYouList.isNotEmpty) {
        final top = owedToYouList.take(3).map((d) => '${d.name} (${_fmtNum(d.netBalance)} $cur)').join('، ');
        buf.write('ليك بره ${_fmtNum(snapshot.totalOwedToYou)} $cur عند: $top.');
      }
      if (!askingWhoOweYou && youOweList.isNotEmpty) {
        if (buf.isNotEmpty) buf.write('\n');
        final top = youOweList.take(3).map((d) => '${d.name} (${_fmtNum(d.netBalance.abs())} $cur)').join('، ');
        buf.write('وعليك ${_fmtNum(snapshot.totalYouOwe)} $cur لـ: $top.');
      }
      if (buf.isEmpty) {
        return askingWhoYouOwe
            ? 'مفيش عليك أي فلوس لحد حالياً، وليك بره ${_fmtNum(snapshot.totalOwedToYou)} $cur.'
            : 'مفيش ليك فلوس عند حد حالياً، وعليك ${_fmtNum(snapshot.totalYouOwe)} $cur.';
      }
      return buf.toString();
    }

    if (scope == 'budget') {
      final parts = <String>[
        'صرفت النهاردة ${_fmtNum(snapshot.todayExpenses)} $cur',
        'وإجمالي مصاريف الشهر ${_fmtNum(snapshot.monthExpenses)} $cur',
      ];
      if (snapshot.monthIncome > 0) {
        parts.add('وإيرادات الشهر ${_fmtNum(snapshot.monthIncome)} $cur');
      }
      if (snapshot.availableBalance != null && snapshot.availableBalance! > 0) {
        parts.add('(المتاح حالياً ${_fmtNum(snapshot.availableBalance!)} $cur)');
      }
      return '${parts.join('، ')}.';
    }

    if (scope == 'skills') {
      if (snapshot.activeSkills.isEmpty) {
        return 'معندكش خطط مهارات نشطة حالياً. قولي "عايز أتعلم [اسم المهارة]" وهجهزلك خطة فوراً!';
      }
      final top = snapshot.activeSkills.first;
      final pct = top.progressPercent.round();
      final nextPart = top.nextStepTitle != null
          ? ' والخطوة الجاية: "${top.nextStepTitle}" (الأسبوع ${top.nextStepWeek ?? 1}).'
          : '';
      return 'خطة "${top.skillTitle}" وصلت فيها لـ $pct% (${top.dailyMinutes} د/يوم).$nextPart';
    }

    if (scope == 'this_week') {
      if (snapshot.weekEvents.isEmpty) {
        return 'جدولك الأسبوع ده فاضي حالياً مفيش مواعيد مسجلة.';
      }
      final preview = snapshot.weekEvents
          .take(3)
          .map((e) => '${e.title} (${DateFormat('E h:mm a', 'ar').format(e.startTime)})')
          .join('، ');
      return 'عندك ${snapshot.weekEvents.length} مواعيد الأسبوع ده، أقربها: $preview.';
    }

    if (scope == 'today') {
      final askingTomorrow = lower.contains('بكرة') || lower.contains('بكره');
      final targetList = askingTomorrow ? snapshot.tomorrowEvents : snapshot.todayEvents;
      final dayLabel = askingTomorrow ? 'بكرة' : 'النهاردة';

      if (targetList.isEmpty) {
        final prayerHint = (!askingTomorrow && snapshot.prayerTimes != null && snapshot.prayerTimes!.isNotEmpty)
            ? ' أقرب فواصل الصلاة: العصر ${snapshot.prayerTimes!['asr'] ?? ''} والمغرب ${snapshot.prayerTimes!['maghrib'] ?? ''}.'
            : '';
        return 'معندكش مواعيد مسجلة $dayLabel، يومك فاضي تماماً!$prayerHint';
      }

      final pending = targetList.where((e) => !e.isCompleted).toList();
      final listToShow = pending.isNotEmpty ? pending : targetList;
      final itemsText = listToShow
          .take(4)
          .map((e) => '• ${e.title} (${DateFormat('h:mm a', 'ar').format(e.startTime)})')
          .join('\n');
      return 'عندك $dayLabel ${targetList.length} ${targetList.length == 1 ? 'ميعاد' : 'مواعيد'}:\n$itemsText';
    }

    // General brief summary combining today's events, today's expenses & open debts
    final summaryParts = <String>[
      snapshot.todayEvents.isEmpty
          ? 'النهاردة معندكش مواعيد مسجلة'
          : 'عندك النهاردة ${snapshot.todayEvents.length} ${snapshot.todayEvents.length == 1 ? 'ميعاد' : 'مواعيد'} (${snapshot.todayEvents.first.title} الساعة ${DateFormat('h:mm a', 'ar').format(snapshot.todayEvents.first.startTime)})',
      'وصارف النهاردة ${_fmtNum(snapshot.todayExpenses)} $cur',
    ];
    if (snapshot.totalOwedToYou > 0 || snapshot.totalYouOwe > 0) {
      summaryParts.add(
        'وليك ${_fmtNum(snapshot.totalOwedToYou)} $cur / عليك ${_fmtNum(snapshot.totalYouOwe)} $cur',
      );
    }
    return '${summaryParts.join('، ')}.';
  }

  static String _fmtNum(double v) {
    if (v == v.roundToDouble()) return v.toStringAsFixed(0);
    return v.toStringAsFixed(1);
  }
}
