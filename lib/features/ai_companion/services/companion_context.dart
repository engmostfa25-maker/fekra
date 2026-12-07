import '../../../core/content/stage_vocabulary.dart';
import '../../../models/fekra_models.dart';
import '../../../providers/fekra_provider.dart';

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
  final upcoming = state.events
      .where((e) => !e.isCompleted && e.startTime.isAfter(now.subtract(const Duration(hours: 1))) && e.startTime.isBefore(horizon))
      .toList()
    ..sort((a, b) => a.startTime.compareTo(b.startTime));

  final owedToYou = state.people.where((p) => p.netBalance > 0).toList()
    ..sort((a, b) => b.netBalance.compareTo(a.netBalance));
  final youOwe = state.people.where((p) => p.netBalance < 0).toList()
    ..sort((a, b) => a.netBalance.compareTo(b.netBalance));

  final fullName = state.profile.fullName.trim();
  final vocab = StageVocabulary.of(state.profile);
  return {
    'first_name': fullName.isEmpty ? '' : fullName.split(RegExp(r'\s+')).first,
    'date': now.toIso8601String(),
    'profession': state.profile.profession,
    // المرحلة وكلماتها: المساعد بيستخدم نفس كلام المستخدم بدل «حصة» للكل.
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
        {'title': e.title, 'start': e.startTime.toIso8601String()}
    ],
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
    'monthly_commitments_total': state.totalCommitments.round(),
    'monthly_salary': state.profile.monthlySalary.round(),
    'free_after_commitments': (state.profile.monthlySalary - state.totalCommitments).round(),
    'days_left_in_month': DateTime(now.year, now.month + 1, 0).day - now.day,
  };
}
