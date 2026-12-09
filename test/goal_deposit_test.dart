import 'package:fekra/models/fekra_models.dart';
import 'package:fekra/providers/fekra_provider.dart';
import 'package:fekra/render/views_preview.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  SharedPreferences.setMockInitialValues({});
  final n = PreviewNotifier(
    FekraState(
      profile: const UserProfile(
        fullName: 'كريم',
        profession: 'مبرمج',
        currency: 'ج.م',
        monthlySalary: 18000,
        salaryDay: 28,
        workDays: ['الأحد'],
        workStartHour: 9,
        workEndHour: 17,
        targetSkill: '',
      ),
      settings: AppSettings(lastSyncTime: DateTime.now()),
      vault: const EmergencyVaultConfig(),
      goals: const [
        SavingsGoal(
          id: 'g1',
          title: 'لابتوب',
          targetAmount: 45000,
          savedAmount: 22000,
          planType: 'خطة مريحة',
          monthlyAllocation: 2500,
        ),
      ],
    ),
  );

  test('two deposits into the same goal are two deposits', () {
    n.depositToGoal('g1', 1000);
    n.depositToGoal('g1', 1000);
    expect(n.state.goals.first.savedAmount, 24000);
    expect(n.state.transactions.where((t) => t.type == TransactionType.goalDeposit).length, 2);
  });

  test('the ledger total matches what left the wallet', () {
    final deposits = n.state.transactions
        .where((t) => t.type == TransactionType.goalDeposit)
        .fold<double>(0, (a, t) => a + t.amount);
    expect(deposits, n.state.goals.first.savedAmount - 22000);
  });
}
