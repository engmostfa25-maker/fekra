import 'package:fekra/features/ai_companion/services/companion_context.dart';
import 'package:fekra/models/fekra_models.dart';
import 'package:fekra/providers/fekra_provider.dart';
import 'package:flutter_test/flutter_test.dart';

FekraState _state({required List<FekraTransaction> tx, required List<PersonAccount> people}) {
  return FekraState(
    profile: const UserProfile(
      fullName: 'مصطفى',
      profession: 'مهندس',
      monthlySalary: 20000,
      salaryDay: 28,
      workDays: ['الأحد'],
      workStartHour: 9,
      workEndHour: 17,
      targetSkill: 'فلاتر',
    ),
    settings: AppSettings(lastSyncTime: DateTime(2026, 12, 1)),
    vault: const EmergencyVaultConfig(),
    transactions: tx,
    people: people,
  );
}

FekraTransaction _debt(String id, double amount, String direction, DateTime date, String note) =>
    FekraTransaction(
      id: id,
      type: TransactionType.expense,
      amount: amount,
      category: 'التزامات وجمعية',
      description: note,
      date: date,
      personName: 'كريم',
      debtDirection: direction,
    );

void main() {
  final kareem = PersonAccount(
    id: 'p1',
    name: 'كريم',
    phone: '01000000000',
    relationTag: 'صاحبي',
    netBalance: 10000,
  );

  test('سؤال عن شخص بياخد حركاته بتواريخها، مش الرصيد بس', () {
    final state = _state(
      people: [kareem],
      tx: [
        _debt('t1', 6000, 'lent_to_them', DateTime(2026, 11, 2), 'سلفته'),
        _debt('t2', 4000, 'lent_to_them', DateTime(2026, 11, 20), 'سلفة تانية'),
      ],
    );
    final focus = buildPersonFocus(state, 'الفلوس اللي مع كريم متسجلة امتى؟');
    expect(focus, isNotNull);
    expect(focus!['status'], 'found');
    expect(focus['net_balance'], 10000);
    final movements = (focus['movements'] as List).cast<Map>();
    expect(movements.length, 2);
    // الأحدث الأول، وكل حركة بتاريخها ومبلغها واتجاهها.
    expect(movements.first['date'], '2026-11-20');
    expect(movements.first['amount'], 4000);
    expect(movements.first['direction'], 'lent_to_them');
    expect(focus['first_recorded_date'], '2026-11-02');
    expect(focus['last_recorded_date'], '2026-11-20');
    expect(focus['movements_count'], 2);
  });

  test('رصيد من غير حركات: مفيش movements ومفيش تواريخ مخترعة', () {
    final state = _state(people: [kareem], tx: const []);
    final focus = buildPersonFocus(state, 'كريم عليه كام؟');
    expect(focus!['status'], 'found');
    expect(focus['movements'], isNull);
    expect(focus['first_recorded_date'], isNull);
    expect(focus['movements_count'], 0);
  });

  test('السياق العام فيه تواريخ الحركات عشان سؤال «امتى» يتجاوب', () {
    final state = _state(
      people: [kareem],
      tx: [
        _debt('t1', 6000, 'lent_to_them', DateTime(2026, 11, 2), 'سلفته'),
      ],
    );
    final ctx = buildCompanionContext(state, DateTime(2026, 12, 3, 16, 0));
    final recent = (ctx['recent_transactions'] as List).cast<Map>();
    expect(recent, isNotEmpty);
    expect(recent.first['date'], '2026-11-02');
    expect(recent.first['amount'], 6000);
  });
}
