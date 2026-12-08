import 'package:fekra/models/fekra_models.dart';
import 'package:fekra/providers/fekra_provider.dart';
import 'package:fekra/render/views_preview.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

FekraNotifier _fresh() {
  SharedPreferences.setMockInitialValues({});
  return PreviewNotifier(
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
    ),
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('a double tap still records one row', () {
    final n = _fresh();
    n.addTransaction(type: TransactionType.expense, amount: 25, category: 'طعام', description: 'قهوة');
    n.addTransaction(type: TransactionType.expense, amount: 25, category: 'طعام', description: 'قهوة');
    expect(n.state.transactions.length, 1);
  });

  test('two identical expenses a moment apart both survive', () async {
    final n = _fresh();
    n.addTransaction(type: TransactionType.expense, amount: 25, category: 'طعام', description: 'قهوة');
    await Future<void>.delayed(const Duration(milliseconds: 900));
    n.addTransaction(type: TransactionType.expense, amount: 25, category: 'طعام', description: 'قهوة');
    expect(n.state.transactions.length, 2);
  });

  test('deleting a row then adding it back keeps it', () {
    final n = _fresh();
    n.addTransaction(type: TransactionType.expense, amount: 70, category: 'مواصلات', description: 'تاكسي');
    final id = n.state.transactions.first.id;
    expect(n.deleteTransaction(id), isTrue);
    n.addTransaction(type: TransactionType.expense, amount: 70, category: 'مواصلات', description: 'تاكسي');
    expect(n.state.transactions.length, 1);
  });

  test('two identical debts to the same person both land', () async {
    final n = _fresh();
    n.recordPersonDebt(name: 'محمود منصور', amount: 500, direction: 'lent_to_them');
    await Future<void>.delayed(const Duration(milliseconds: 900));
    n.recordPersonDebt(name: 'محمود منصور', amount: 500, direction: 'lent_to_them');
    expect(n.state.transactions.where((t) => t.amount == 500).length, 2);
    expect(n.state.people.first.netBalance, 1000);
  });
}
