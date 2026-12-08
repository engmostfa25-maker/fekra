import 'package:fekra/models/fekra_models.dart';
import 'package:fekra/providers/fekra_provider.dart';
import 'package:flutter_test/flutter_test.dart';

FekraState _state({required double salary, required double saved, double expenses = 0}) =>
    FekraState(
      profile: UserProfile(
        fullName: 'كريم',
        profession: 'مبرمج',
        currency: 'ج.م',
        monthlySalary: salary,
        salaryDay: 28,
        workDays: const ['الأحد'],
        workStartHour: 9,
        workEndHour: 17,
        targetSkill: '',
      ),
      settings: AppSettings(lastSyncTime: DateTime.now()),
      vault: const EmergencyVaultConfig(),
      transactions: [
        if (expenses > 0)
          FekraTransaction(
            id: 'x',
            type: TransactionType.expense,
            amount: expenses,
            category: 'طعام',
            description: 'مصروف',
            date: DateTime.now(),
          ),
      ],
      goals: [
        SavingsGoal(
          id: 'g',
          title: 'لابتوب',
          targetAmount: 45000,
          savedAmount: saved,
          planType: 'خطة مريحة',
          monthlyAllocation: 2500,
        ),
      ],
    );

void main() {
  test('the shortfall is visible, not hidden behind a zero', () {
    final s = _state(salary: 36357, saved: 57000);
    expect(s.totalMoney, 36357);
    expect(s.availableBalance, -20643);
  });

  test('a positive balance is unchanged', () {
    final s = _state(salary: 20000, saved: 5000);
    expect(s.availableBalance, 15000);
  });

  test('what you can spend today stays zero when there is nothing free', () {
    final s = _state(salary: 1000, saved: 5000);
    expect(s.availableBalance, lessThan(0));
    expect(s.safeDailySpend, 0);
  });
}
