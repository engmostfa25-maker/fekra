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
      people: const [
        PersonAccount(id: 'p1', name: 'محمود', phone: '', relationTag: 'أصحاب', netBalance: 0, openingBalance: 0),
      ],
    ),
  );

  test('undo removes what the voice save added', () {
    n.addTransaction(type: TransactionType.expense, amount: 350, category: 'طعام', description: 'سوبر ماركت');
    n.addEvent(title: 'اجتماع', startTime: DateTime.now(), endTime: DateTime.now().add(const Duration(hours: 1)));
    n.recordPersonDebt(name: 'محمود', amount: 500, direction: 'lent_to_them');

    final txIds = n.state.transactions.map((t) => t.id).toSet();
    final eventIds = n.state.events.map((e) => e.id).toSet();
    expect(txIds.length, 2);
    expect(n.state.people.first.netBalance, 500);

    n.removeRows(transactionIds: txIds, eventIds: eventIds);

    expect(n.state.transactions, isEmpty);
    expect(n.state.events, isEmpty);
    expect(n.state.totalExpenses, 0);
    expect(n.state.people.first.netBalance, 0);
  });

  test('undo leaves everything else alone', () {
    n.addTransaction(type: TransactionType.expense, amount: 20, category: 'طعام', description: 'قهوة');
    final keep = n.state.transactions.first.id;
    n.addTransaction(type: TransactionType.expense, amount: 350, category: 'طعام', description: 'سوبر ماركت');
    final drop = n.state.transactions.first.id;
    n.removeRows(transactionIds: {drop});
    expect(n.state.transactions.map((t) => t.id).toList(), [keep]);
  });
}
