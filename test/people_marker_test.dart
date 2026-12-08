import 'package:fekra/features/people/person_ledger.dart';
import 'package:fekra/models/fekra_models.dart';
import 'package:flutter_test/flutter_test.dart';

const _person = PersonAccount(
  id: 'p1',
  name: 'محمود عبد الله',
  phone: '',
  relationTag: 'أصحاب',
  netBalance: 0,
);

List<FekraTransaction> _rows() => [
      FekraTransaction(
        id: 't1',
        type: TransactionType.personLent,
        amount: 1500,
        category: 'الناس',
        description: 'سلفة',
        date: DateTime(2026, 11, 28, 21, 5),
        personId: 'p1',
        personName: 'محمود عبد الله',
        debtDirection: 'lent_to_them',
        createdAt: DateTime(2026, 11, 28, 21, 6),
      ),
      FekraTransaction(
        id: 't2',
        type: TransactionType.personBorrowed,
        amount: 250,
        category: 'الناس',
        description: 'سدد جزء',
        date: DateTime(2026, 12, 5, 14, 15),
        personId: 'p1',
        personName: 'محمود عبد الله',
        debtDirection: 'repayment_received',
        situationMark: 'قدام السوبر ماركت',
        createdAt: DateTime(2026, 12, 5, 14, 20),
      ),
      FekraTransaction(
        id: 't3',
        type: TransactionType.personLent,
        amount: 1000,
        category: 'الناس',
        description: 'سلفة',
        date: DateTime(2026, 12, 8, 19, 40),
        personId: 'p1',
        personName: 'محمود عبد الله',
        debtDirection: 'lent_to_them',
        situationMark: 'قاعدين على القهوة مع أحمد',
        createdAt: DateTime(2026, 12, 8, 19, 42),
      ),
    ];

void main() {
  test('الرصيد الحالي هو رصيد أحدث عملية، والهيدر بيساوي أول سطر', () {
    final ledger = buildPersonLedger(person: _person, transactions: _rows());

    // أحدث سطر فوق: 1,500 − 250 + 1,000
    expect(ledger.entries.first.runningBalance, 2250);
    expect(ledger.entries.last.runningBalance, 1500);
    expect(ledger.closingBalance, 2250);
    expect(ledger.owesYou, isTrue);
    expect(ledger.isSettled, isFalse);
  });

  test('علامة الموقف ووقت الكتابة بيفضلوا مع العملية بعد أي تعديل', () {
    final tx = _rows().last;

    expect(tx.situationMark, 'قاعدين على القهوة مع أحمد');
    expect(tx.createdAt, DateTime(2026, 12, 8, 19, 42));

    // المستخدم صحّح وقت العملية: الوقت بيتغير، ووقت الكتابة بيفضل زي ما هو.
    final corrected = tx.copyWith(date: DateTime(2026, 12, 7, 18, 0));
    expect(corrected.date, DateTime(2026, 12, 7, 18, 0));
    expect(corrected.createdAt, DateTime(2026, 12, 8, 19, 42));
    expect(corrected.situationMark, 'قاعدين على القهوة مع أحمد');
  });

  test('العملية من غير علامة مابتطلعش علامة فاضية', () {
    final tx = _rows().first;
    expect(tx.situationMark, isNull);
  });
}
