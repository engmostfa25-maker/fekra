import 'package:fekra/models/fekra_models.dart';
import 'package:fekra/providers/fekra_provider.dart';
import 'package:fekra/render/views_preview.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  FekraNotifier fresh() {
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
        settings: AppSettings(lastSyncTime: DateTime.now(), billSplitRounding: 0),
        vault: const EmergencyVaultConfig(),
        people: const [
          PersonAccount(id: 'p1', name: 'محمود منصور', phone: '', relationTag: 'أصحاب', netBalance: 1200, openingBalance: 1200),
          PersonAccount(id: 'p2', name: 'أحمد سيد', phone: '', relationTag: 'أصحاب', netBalance: 0, openingBalance: 0),
        ],
      ),
    );
  }

  test('a split share survives the next balance refresh', () {
    final n = fresh();
    n.splitBill(totalAmount: 300, personIds: ['p1', 'p2'], description: 'عشاء');
    expect(n.state.people[0].netBalance, 1300); // 1200 + 100
    expect(n.state.people[1].netBalance, 100);
    n.refreshPeopleBalances();
    expect(n.state.people[0].netBalance, 1300);
    expect(n.state.people[1].netBalance, 100);
  });

  test('only my own share is an expense', () {
    final n = fresh();
    n.splitBill(totalAmount: 300, personIds: ['p1', 'p2'], description: 'عشاء');
    expect(n.state.totalExpenses, 100);
    expect(n.state.transactions.where((t) => t.type == TransactionType.personLent).length, 2);
  });

  test('a later debt on the same person does not wipe the share', () {
    final n = fresh();
    n.splitBill(totalAmount: 300, personIds: ['p2'], description: 'عشاء');
    n.recordPersonDebt(name: 'أحمد سيد', amount: 500, direction: 'lent_to_them');
    expect(n.state.people[1].netBalance, 650); // 150 + 500
  });
}
