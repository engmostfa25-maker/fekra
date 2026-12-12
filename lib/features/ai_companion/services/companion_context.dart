import '../../../core/content/stage_vocabulary.dart';
import '../../../models/fekra_models.dart';
import '../../../providers/fekra_provider.dart';
import '../../people/person_ledger.dart';
import 'money_verdict.dart';

/// Compact snapshot of the user's real state, sent with every companion turn.
/// Every number comes from [state]; the server prompt forbids inventing any
/// number that is not in this block.
Map<String, dynamic> buildCompanionContext(FekraState state, DateTime now) {
  bool sameDay(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;
  bool sameMonth(DateTime a, DateTime b) => a.year == b.year && a.month == b.month;

  final expenses = state.transactions.where((t) => t.type == TransactionType.expense);
  final incomes = state.transactions.where((t) => t.type == TransactionType.income);
  double sum(Iterable<FekraTransaction> l) => l.fold(0.0, (a, t) => a + t.amount);

  final spentToday = sum(expenses.where((t) => sameDay(t.date, now)));
  final spentMonth = sum(expenses.where((t) => sameMonth(t.date, now)));
  final incomeMonth = sum(incomes.where((t) => sameMonth(t.date, now)));
  final budget = state.settings.monthlyBudgetLimit;
  final dailyAllowance = state.safeDailySpend;
  final remainingToday = (dailyAllowance - spentToday);

  // Spending by category this month, biggest first (top 4).
  final byCat = <String, double>{};
  for (final t in expenses.where((t) => sameMonth(t.date, now))) {
    byCat[t.category] = (byCat[t.category] ?? 0) + t.amount;
  }
  final topCats = byCat.entries.toList()..sort((a, b) => b.value.compareTo(a.value));

  final recent = state.transactions.toList()..sort((a, b) => b.date.compareTo(a.date));

  final horizon = now.add(const Duration(days: 7));
  // المساعد بيشوف المواعيد اللي بتشغل وقته (ومعاها الأكل). وقت الشغل مش
  // ميعاد بيتحسب له، وبيتبعت له في مكان تاني، فمش بينزل في القايمة دي.
  final upcoming = state
      .eventsBetween(now.subtract(const Duration(hours: 1)), horizon)
      .where((e) => !e.isCompleted && e.source != EventSource.workHours)
      .toList()
    ..sort((a, b) => a.startTime.compareTo(b.startTime));

  final owedToYou = state.people.where((p) => p.netBalance > 0).toList()
    ..sort((a, b) => b.netBalance.compareTo(a.netBalance));
  final youOwe = state.people.where((p) => p.netBalance < 0).toList()
    ..sort((a, b) => a.netBalance.compareTo(b.netBalance));

  final fullName = state.profile.fullName.trim();
  final vocab = StageVocabulary.of(state.profile);
  return {
    'first_name': companionFirstName(fullName),
    'date': now.toIso8601String(),
    'profession': state.profile.profession,
    // المرحلة وكلماتها: المساعد بيستخدم نفس كلام المستخدم بدل "حصة" للكل.
    if (state.profile.educationStage.trim().isNotEmpty)
      'education_stage': state.profile.educationStage,
    'stage_terms': {
      'session': vocab.session,
      'sessions': vocab.sessions,
      'teacher': vocab.teacher,
      'exam': vocab.exam,
      'subject': vocab.subject,
      'section': vocab.section,
    },
    if (state.profile.specialization.trim().isNotEmpty)
      'specialization': state.profile.specialization.trim(),
    if (state.profile.graduationYear != null)
      'graduation_year': state.profile.graduationYear,
    if (state.profile.yearsExperience != null)
      'years_experience': state.profile.yearsExperience,
    'has_cv': (state.profile.cvPath ?? '').isNotEmpty,
    'currency': state.profile.currency,
    'available_balance': state.availableBalance.round(),
    'spent_today': spentToday.round(),
    'daily_allowance': dailyAllowance.round(),
    'remaining_today': remainingToday.round(),
    'days_until_salary': state.daysUntilNextSalary,
    'monthly_budget_limit': budget.round(),
    'spent_this_month': spentMonth.round(),
    'income_this_month': incomeMonth.round(),
    'budget_used_percent': budget > 0 ? (spentMonth / budget * 100).round() : null,
    'top_categories_this_month': [
      for (final e in topCats.take(4)) {'category': e.key, 'amount': e.value.round()}
    ],
    'recent_transactions': [
      for (final t in recent.take(6))
        {
          'type': t.type.name,
          'amount': t.amount.round(),
          'category': t.category,
          'note': t.description,
          'date': t.date.toIso8601String().substring(0, 10),
        }
    ],
    'upcoming_events_7d': [
      for (final e in upcoming.take(8))
        {
          'title': e.title,
          'start': e.startTime.toIso8601String(),
          'type': e.type.name,
          if (e.linkedAmount != null) 'amount': e.linkedAmount!.round(),
        }
    ],
    // مواعيد بعد الأسبوع ده: المساعد ما يقولش "مفيش" وهو عنده مواعيد بعيدة.
    'later_events_count': state
        .eventsBetween(horizon, horizon.add(const Duration(days: 30)))
        .where((e) => !e.isCompleted && e.source != EventSource.workHours)
        .length,
    'goals': [
      for (final g in state.goals)
        {
          'title': g.title,
          'saved': g.savedAmount.round(),
          'target': g.targetAmount.round(),
          'progress_percent': (g.progress * 100).round(),
        }
    ],
    'debts_owed_to_user': [
      for (final p in owedToYou.take(5)) {'person': p.name, 'amount': p.netBalance.round()}
    ],
    'debts_user_owes': [
      for (final p in youOwe.take(5)) {'person': p.name, 'amount': p.netBalance.abs().round()}
    ],
    // الالتزامات واحدة واحدة: الإجمالي لوحده مش بيجاوب "أقرب قسط امتى".
    'commitments_detail': [
      for (final c in state.commitments.take(10))
        {
          'title': c.title,
          'monthly_amount': c.monthlyAmount.round(),
          'months_left': c.remainingMonths,
          'due_day': c.dueDay,
        }
    ],
    // شغل الحر: العميل والفلوس المستلمة والمتبقي.
    'projects': [
      for (final p in state.projects.take(8))
        {
          'client': p.client,
          'title': p.title,
          'total': p.totalAmount.round(),
          'received': p.receivedAmount.round(),
          'remaining': p.remaining.round(),
          'due': p.dueDate.toIso8601String().substring(0, 10),
          'delivered': p.delivered,
        }
    ],
    // الأولاد ودروسهم: كل درس بمبلغه ويومه ونوع الدفع بتاعه.
    'kids': [
      for (final k in state.kids.take(8))
        {
          'name': k.name,
          if (k.age != null) 'age': k.age,
          if (k.school.trim().isNotEmpty) 'school': k.school.trim(),
          if (k.allowanceAmount != null) 'allowance': k.allowanceAmount!.round(),
          'lessons': [
            for (final l in state.kidLessons.where((l) => l.kidId == k.id).take(6))
              {
                'subject': l.subject,
                'teacher': l.teacher,
                'day': l.day,
                'time':
                    '${l.hour.toString().padLeft(2, '0')}:${l.minute.toString().padLeft(2, '0')}',
                'amount': l.amount.round(),
                'billing': l.billing,
              }
          ],
        }
    ],
    // خطط التكاليف: المراحل وتكلفتها، والمتبقي على الحصالة.
    'goal_plans': [
      for (final plan in state.goalPlans.take(6))
        {
          'title': plan.title,
          'monthly_amount': plan.monthlyAmount.round(),
          'total': plan.total.round(),
          'ready_total': plan.readyTotal.round(),
          'not_ready_total': plan.notReadyTotal.round(),
          'stages': [
            for (final st in plan.stages.take(8))
              {'title': st.title, 'total': st.total.round(), 'ready': st.ready}
          ],
        }
    ],
    // الاشتراك: الباقة وتاريخ الانتهاء، عشان "اشتراكي لحد امتى" يتجاوب.
    'subscription': {
      'is_pro': state.settings.isPro,
      if ((state.settings.proExpiresAt ?? '').isNotEmpty)
        'expires_at': state.settings.proExpiresAt,
    },
    // إعدادات بيسأل عنها بالكلام: يوم القبض، ساعات الشغل، مواعيد الأكل.
    'work': {
      'days': state.profile.workDays,
      'start_hour': state.profile.workStartHour,
      'end_hour': state.profile.workEndHour,
      'salary_day': state.profile.salaryDay,
    },
    'meals': {
      'enabled': state.settings.mealsEnabled,
      'custom_times_count': state.settings.mealCustomMinutes.length,
    },
    // الصلاة والأذان: المدينة اللي أكدها، والأذان شغال ولا لأ.
    if (state.muslim.isNotEmpty)
      'muslim': {
        if (state.muslim['cityName'] != null) 'city': state.muslim['cityName'],
        if (state.muslim['isEnabled'] != null) 'enabled': state.muslim['isEnabled'],
        if (state.muslim['enableAdhanSound'] != null)
          'adhan_sound': state.muslim['enableAdhanSound'],
        if (state.muslim['enablePrayerNotifications'] != null)
          'prayer_notifications': state.muslim['enablePrayerNotifications'],
        if (state.muslim['locationConfirmed'] != null)
          'location_confirmed': state.muslim['locationConfirmed'],
      },
    // تاريخ الشهور اللي فاتت: إجمالي كل شهر، مش الشهر ده بس.
    'monthly_history': _monthlyHistory(state.transactions, now),
    'monthly_commitments_total': state.totalCommitments.round(),
    // حكم الفلوس محسوب بأجزائه، عشان أي رد (محلي أو من الموديل) يبني عليه
    // بدل ما يهوّل أو يلطّف من غير حساب.
    'money_verdict': () {
      final v = moneyVerdict({
        'currency': state.profile.currency,
        'monthly_salary': state.profile.monthlySalary,
        'monthly_commitments_total': state.totalCommitments,
        'available_balance': state.availableBalance,
        'spent_this_month': spentMonth,
        'income_this_month': incomeMonth,
      });
      return {
        'kind': v.kind.name,
        'sentence': v.sentence,
        'parts': v.parts,
        'missing': v.missing,
      };
    }(),
    'monthly_salary': state.profile.monthlySalary.round(),
    'free_after_commitments': (state.profile.monthlySalary - state.totalCommitments).round(),
    'days_left_in_month': DateTime(now.year, now.month + 1, 0).day - now.day,
  };
}

/// الألقاب اللي بتيجي قبل الاسم من جوجل أو من كتابة المستخدم. "Mr" كان بيطلع
/// اسم أول، فالمساعد كان بينادي "Mr" بدل الاسم.
const Set<String> _nameHonorifics = {
  'mr', 'mrs', 'ms', 'miss', 'dr', 'eng', 'prof', 'professor', 'sir', 'captain',
  'sheikh', 'his', 'her',
  'أ', 'أ.د', 'د', 'دكتور', 'دكتورة', 'دكتوره', 'مهندس', 'م', 'أستاذ', 'استاذ',
  'حاج', 'الحاج', 'كابتن', 'شيخ', 'الشيخ', 'بشمهندس',
};

/// الاسم الأول اللي بيتقال للمساعد، من غير ألقاب. بيرجع فاضي لو الاسم كله
/// ألقاب أو مفيش اسم أصلاً، والمساعد ساعتها بيقول "يا صاحبي" بدل ما يخترع اسم.
String companionFirstName(String fullName) {
  final parts = fullName
      .trim()
      .split(RegExp(r'\s+'))
      .where((p) => p.isNotEmpty)
      .toList();
  while (parts.isNotEmpty) {
    final head = parts.first.replaceAll(RegExp(r'[.,:;]+$'), '').toLowerCase();
    if (_nameHonorifics.contains(head)) {
      parts.removeAt(0);
      continue;
    }
    break;
  }
  return parts.isEmpty ? '' : parts.first;
}

/// تطبيع بسيط للعربي عشان مطابقة الأسماء: بيشيل التشكيل ويوحّد الألف والياء
/// والتاء المربوطة والهمزات، وبيرجع حروف صغيرة ومفصولة بمسافة.
String _normalizeArabic(String input) {
  var s = input.trim();
  s = s.replaceAll(RegExp(r'[\u064B-\u0652\u0670\u0640]'), '');
  s = s.replaceAll(RegExp('[أإآٱ]'), 'ا');
  s = s.replaceAll('ى', 'ي');
  s = s.replaceAll('ة', 'ه');
  s = s.replaceAll('ؤ', 'و');
  s = s.replaceAll('ئ', 'ي');
  // علامات الترقيم العربي (؟ ، ؛ ٫) جوّه نطاق الحروف، فكانت بتلزق في آخر
  // الاسم وتمنع مطابقة "ايهاب؟".
  s = s.replaceAll(RegExp(r'[\u060C\u061B\u061F\u066A-\u066D\u06D4]'), ' ');
  s = s.replaceAll(RegExp(r'[^\u0600-\u06FF0-9a-zA-Z\s]'), ' ');
  s = s.replaceAll(RegExp(r'\s+'), ' ');
  return s.toLowerCase();
}

/// بيدوّر على الشخص اللي المستخدم سأل عنه بالاسم جوه كلامه.
///
/// بيرجع:
/// - `{'status': 'found', ...}` لو لقى شخص واحد بس بالاسم، ومعاه رصيده.
/// - `{'status': 'ambiguous', 'candidates': [...]}` لو الاسم بين أكتر من شخص.
/// - `null` لو مفيش اسم معروف في الكلام (يعني السؤال مش عن شخص، أو عن شخص
///   مش مسجل).
///
/// الغرض: السؤال عن شخص ياخد بياناته هو بس. دفتر الناس كله بيتشال من السياق
/// قبل ما يوصل للمساعد عشان ما تخلطش حسابات الناس في بعض.
Map<String, dynamic>? buildPersonFocus(FekraState state, String text,
    {String? previousName}) {
  final haystack = _normalizeArabic(text);
  if (haystack.isEmpty) return null;

  final matches = <PersonAccount>[];
  for (final person in state.people) {
    final tokens = _normalizeArabic(person.name)
        .split(' ')
        .where((t) => t.trim().length >= 3)
        .toList();
    // "وايهاب" و"فمحمود": حرف العطف بيلزق في أول الاسم، والاسم مش بيتعرف،
    // فالسؤال بيرجع للشخص اللي قبله ويرد برقمه — يعني نفس إجابة اللي قبلها.
    final hit = tokens.any((t) =>
        RegExp('(^| )[وف]?${RegExp.escape(t)}( |\$)').hasMatch(haystack));
    if (hit) matches.add(person);
  }

  // سؤال متابع زي "طيب الفلوس اللي ليا عنده" أو "متسجلين امتى" مفيهوش اسم،
  // وكان بيضيّع الشخص اللي اتكلمنا عنه في الدور اللي فات ويرجع للقايمة كلها.
  // بنكمّل على نفس الشخص طالما الكلام لسه عن فلوس أو حسابات.
  if (matches.isEmpty && previousName != null && previousName.trim().isNotEmpty) {
    final followUp = RegExp(
            r'(فلوس|حساب|حسابات|دين|مديون|سلف|باقي|متسجل|مسجل|اتسجل|امتي|إمتى|امتى|عليه|ليا|عند|كام)')
        .hasMatch(text);
    if (followUp) {
      for (final person in state.people) {
        if (_normalizeArabic(person.name) == _normalizeArabic(previousName)) {
          matches.add(person);
          break;
        }
      }
    }
  }

  if (matches.isEmpty) return null;
  if (matches.length > 1) {
    return {
      'status': 'ambiguous',
      'candidates': [for (final p in matches) p.name],
    };
  }

  final p = matches.single;
  final balance = p.netBalance.round();
  // الحركات نفسها، مش الرصيد بس: من غيرها سؤال "الفلوس اتسجلت امتى؟" مالوش
  // إجابة، والمساعد كان بيقول "مش مسجلة" والحقيقة إنها مسجلة في التطبيق.
  final ledger = buildPersonLedger(person: p, transactions: state.transactions);
  final movements = <Map<String, dynamic>>[];
  for (final entry in ledger.entries.take(8)) {
    final t = entry.transaction;
    movements.add({
      'date': t.date.toIso8601String().substring(0, 10),
      'amount': t.amount.round(),
      'direction': t.debtDirection,
      if (t.description.trim().isNotEmpty) 'note': t.description.trim(),
      'balance_after': entry.runningBalance.round(),
    });
  }
  // حركات مسجلة على الشخص من غير اتجاه (اتسجلت من شاشة الناس أو من حركة
  // عادية مربوطة باسمه): موجودة وبتاريخها، وكانت بتضيع فالمساعد يقول
  // "مفيش تفاصيل مسجلة" وهو عنده سطر فعلاً.
  for (final t in ledger.unclassified.take(8)) {
    movements.add({
      'date': t.date.toIso8601String().substring(0, 10),
      'amount': t.amount.round(),
      'direction': t.debtDirection ?? 'غير محدد',
      if (t.description.trim().isNotEmpty) 'note': t.description.trim(),
      'recorded_without_direction': true,
    });
  }
  movements.sort((a, b) => (b['date'] as String).compareTo(a['date'] as String));
  return {
    'status': 'found',
    'name': p.name,
    'net_balance': balance,
    'they_owe_user': balance > 0 ? balance : 0,
    'user_owes_them': balance < 0 ? balance.abs() : 0,
    if (p.relationTag.trim().isNotEmpty) 'relation': p.relationTag,
    if (p.dueDate != null) 'due_date': p.dueDate!.toIso8601String().substring(0, 10),
    // الحركات مرتبة من الأحدث للأقدم، وكل واحدة بتاريخها ومبلغها واتجاهها.
    if (movements.isNotEmpty) 'movements': movements,
    'movements_count': ledger.entries.length + ledger.unclassified.length,
    'movements_with_direction': ledger.entries.length,
    if (ledger.unclassified.isNotEmpty)
      'movements_without_direction': ledger.unclassified.length,
    // مجموع الحركات نفسها: لو اختلف عن الرصيد، الأرقام دي هي الصح.
    'records_total':
        movements.fold<num>(0, (a, m) => a + (m['amount'] as num)).round(),
    // أقدم حركة مسجلة: بيجاوب "مسجلة من امتى".
    if (ledger.entries.isNotEmpty)
      'first_recorded_date':
          ledger.entries.last.transaction.date.toIso8601String().substring(0, 10),
    if (ledger.entries.isNotEmpty)
      'last_recorded_date':
          ledger.entries.first.transaction.date.toIso8601String().substring(0, 10),
  };
}


/// آخر 3 شهور (غير الشهر الحالي) كإجمالي مصروف ودخل، عشان "الشهر اللي فات
/// صرفت فيه كام" يتجاوب من السجل مش من التخمين.
List<Map<String, dynamic>> _monthlyHistory(
    List<FekraTransaction> transactions, DateTime now) {
  final out = <Map<String, dynamic>>[];
  for (var back = 1; back <= 3; back++) {
    final month = DateTime(now.year, now.month - back);
    double spent = 0, income = 0;
    for (final t in transactions) {
      if (t.date.year != month.year || t.date.month != month.month) continue;
      if (t.type == TransactionType.expense) {
        spent += t.amount;
      } else if (t.type == TransactionType.income) {
        income += t.amount;
      }
    }
    if (spent == 0 && income == 0) continue;
    out.add({
      'month': '${month.year}-${month.month.toString().padLeft(2, '0')}',
      'spent': spent.round(),
      'income': income.round(),
    });
  }
  return out;
}
