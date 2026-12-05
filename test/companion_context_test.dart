import 'package:flutter_test/flutter_test.dart';
import 'package:fekra/features/ai_companion/services/companion_context.dart';
import 'package:fekra/models/fekra_models.dart';
import 'package:fekra/providers/fekra_provider.dart';

FekraState _state({
  String name = 'مصطفى أبو الدهب',
  List<FekraTransaction> tx = const [],
  List<FekraEvent> events = const [],
  List<PersonAccount> people = const [],
  List<SavingsGoal> goals = const [],
}) {
  return FekraState(
    profile: UserProfile(
      fullName: name,
      profession: 'مهندس',
      monthlySalary: 20000,
      salaryDay: 28,
      workDays: const ['الأحد'],
      workStartHour: 9,
      workEndHour: 17,
      targetSkill: 'فلاتر',
    ),
    settings: AppSettings(lastSyncTime: DateTime(2026, 11, 30), monthlyBudgetLimit: 10000),
    vault: const EmergencyVaultConfig(),
    transactions: tx,
    events: events,
    people: people,
    goals: goals,
  );
}

FekraTransaction _t(String id, TransactionType type, double amt, String cat, DateTime d) =>
    FekraTransaction(id: id, type: type, amount: amt, category: cat, description: 'x', date: d);

void main() {
  final now = DateTime(2026, 12, 3, 16, 0);

  test('empty state gives first name and zeros, no invented data', () {
    final c = buildCompanionContext(_state(), now);
    expect(c['first_name'], 'مصطفى');
    expect(c['spent_today'], 0);
    expect(c['spent_this_month'], 0);
    expect(c['recent_transactions'], isEmpty);
    expect(c['goals'], isEmpty);
    expect(c['debts_owed_to_user'], isEmpty);
    expect(c['upcoming_events_7d'], isEmpty);
  });

  test('spending today and this month are separated, old months ignored', () {
    final c = buildCompanionContext(
      _state(tx: [
        _t('1', TransactionType.expense, 120, 'أكل', now),
        _t('2', TransactionType.expense, 300, 'مواصلات', DateTime(2026, 12, 1)),
        _t('3', TransactionType.expense, 999, 'أكل', DateTime(2026, 11, 20)),
        _t('4', TransactionType.income, 500, 'دخل', DateTime(2026, 12, 2)),
      ]),
      now,
    );
    expect(c['spent_today'], 120);
    expect(c['spent_this_month'], 420);
    expect(c['income_this_month'], 500);
    expect(c['budget_used_percent'], 4);
    expect((c['top_categories_this_month'] as List).first['category'], 'مواصلات');
    expect((c['recent_transactions'] as List).first['amount'], 120);
  });

  test('debts split by direction', () {
    final c = buildCompanionContext(
      _state(people: const [
        PersonAccount(id: 'a', name: 'أحمد', phone: '', relationTag: '', netBalance: 200),
        PersonAccount(id: 'b', name: 'سارة', phone: '', relationTag: '', netBalance: -350),
      ]),
      now,
    );
    expect((c['debts_owed_to_user'] as List).single, {'person': 'أحمد', 'amount': 200});
    expect((c['debts_user_owes'] as List).single, {'person': 'سارة', 'amount': 350});
  });

  test('goals carry saved, target and progress', () {
    final c = buildCompanionContext(
      _state(goals: const [
        SavingsGoal(id: 'g', title: 'لابتوب', targetAmount: 40000, savedAmount: 10000, planType: 'x', monthlyAllocation: 2000),
      ]),
      now,
    );
    expect((c['goals'] as List).single['progress_percent'], 25);
  });

  test('only events in the next 7 days appear', () {
    FekraEvent e(String id, DateTime s) =>
        FekraEvent(id: id, title: id, type: EventType.personal, startTime: s, endTime: s.add(const Duration(hours: 1)));
    final c = buildCompanionContext(
      _state(events: [
        e('soon', now.add(const Duration(days: 2))),
        e('far', now.add(const Duration(days: 20))),
        e('past', now.subtract(const Duration(days: 2))),
      ]),
      now,
    );
    expect((c['upcoming_events_7d'] as List).map((x) => x['title']), ['soon']);
  });

  test('salary, commitments and days left are present for advice', () {
    final c = buildCompanionContext(_state(), now);
    expect(c['monthly_salary'], 20000);
    expect(c['free_after_commitments'], 20000);
    expect(c['days_left_in_month'], 28);
  });
}
