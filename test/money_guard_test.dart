// قاعدة الرصيد: اللي المستخدم بيبتديه بيترفض لو أكبر من المتاح، واللي حصل
// برّه التطبيق بيتسجل مهما كان.
import 'package:fekra/features/wallet/widgets/negative_balance_notice.dart';
import 'package:fekra/models/fekra_models.dart';
import 'package:fekra/providers/fekra_provider.dart';
import 'package:fekra/render/views_preview.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

FekraState _state({required double salary, required double locked}) => FekraState(
      profile: UserProfile(
        fullName: 'مصطفى',
        profession: 'مبرمج',
        currency: 'ج.م',
        monthlySalary: salary,
        salaryDay: 28,
        workDays: const ['الأحد'],
        workStartHour: 9,
        workEndHour: 17,
        targetSkill: '',
      ),
      settings: AppSettings(lastSyncTime: DateTime(2026, 12, 15)),
      vault: const EmergencyVaultConfig(),
      goals: [
        SavingsGoal(
          id: 'g1',
          title: 'موبايل',
          targetAmount: 50000,
          savedAmount: locked,
          planType: 'خطة مريحة',
          monthlyAllocation: 0,
        ),
      ],
    );

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  SharedPreferences.setMockInitialValues({});

  test('خصم من المستخدم أكبر من المتاح بيترفض ومابيتسجلش', () {
    final n = PreviewNotifier(_state(salary: 1000, locked: 0));
    final err = n.addTransaction(
        type: TransactionType.expense, amount: 10000, category: 'أكل');
    expect(err, isNotNull);
    expect(err, contains('1000'));
    expect(err, contains('10000'));
    expect(n.state.transactions, isEmpty);
  });

  test('خصم في حدود المتاح بيعدي', () {
    final n = PreviewNotifier(_state(salary: 3400, locked: 0));
    expect(
        n.addTransaction(
            type: TransactionType.expense, amount: 200, category: 'أكل'),
        isNull);
    expect(n.state.transactions.length, 1);
  });

  test('حركة حصلت برّه التطبيق بتتسجل مهما كان', () {
    final n = PreviewNotifier(_state(salary: 1000, locked: 0));
    final err = n.addTransaction(
      type: TransactionType.expense,
      amount: 5000,
      category: 'بنك',
      external: true,
    );
    expect(err, isNull);
    expect(n.state.transactions.length, 1);
    expect(n.state.availableBalance, -4000);
  });

  test('تعديل مصروف لرقم أكبر من المتاح بيترفض', () {
    final n = PreviewNotifier(_state(salary: 1000, locked: 0));
    n.addTransaction(type: TransactionType.expense, amount: 300, category: 'أكل');
    final id = n.state.transactions.first.id;
    final err = n.updateTransaction(id, amount: 9000);
    expect(err, isNotNull);
    expect(n.state.transactions.first.amount, 300);
  });

  testWidgets('المحفظة بتقول رصيدك بالسالب مع السبب والخطوة', (tester) async {
    await tester.pumpWidget(const MaterialApp(
      home: Scaffold(
        body: NegativeBalanceNotice(
          over: 4000,
          lockedText: '32,643',
          moneyText: '12,000',
          overText: '20,643',
        ),
      ),
    ));
    expect(find.text('حجز أكبر من فلوسك'), findsOneWidget);
    expect(find.textContaining('محجوز في الحصالة'), findsOneWidget);
    expect(find.textContaining('20,643'), findsOneWidget);
    expect(find.textContaining('قلّل حجز الهدف'), findsOneWidget);
    // ممنوع رقم سالب في التنبيه
    expect(find.textContaining('-'), findsNothing);
  });

  testWidgets('مفيش حالة سالب لما الرصيد موجب', (tester) async {
    await tester.pumpWidget(const MaterialApp(
      home: Scaffold(
        body: NegativeBalanceNotice(
          over: 0,
          lockedText: '0',
          moneyText: '500',
          overText: '0',
        ),
      ),
    ));
    expect(find.text('حجز أكبر من فلوسك'), findsNothing);
  });

  // الحالتين اللي طلبهم: مستخدم جديد من غير دخل، ومستخدم عنده دخل.
  test('مستخدم جديد من غير راتب ولا دخل: يقدر يسجل مصروف ومفيش تنبيه', () {
    final n = PreviewNotifier(_state(salary: 0, locked: 0));
    expect(n.state.hasMoneyBaseline, isFalse);
    final err = n.addTransaction(
        type: TransactionType.expense, amount: 40, category: 'مواصلات');
    expect(err, isNull, reason: 'حساب مفيهوش دخل مايتقفلش');
    expect(n.state.transactions.length, 1);
    // الرصيد بقى سالب في الحساب، بس مفيش تنبيه لأن مفيش أساس فلوس.
    expect(n.state.availableBalance, lessThan(0));
    expect(n.state.overReserveForDisplay, 0);
  });

  test('مستخدم عنده دخل: الزيادة بتترفض وبتظهر في التنبيه', () {
    final n = PreviewNotifier(_state(salary: 1000, locked: 0));
    expect(n.state.hasMoneyBaseline, isTrue);
    final err = n.addTransaction(
        type: TransactionType.expense, amount: 2000, category: 'أكل');
    expect(err, isNotNull);
    expect(err, contains('1000'));
    expect(err, contains('2000'));
    expect(n.state.transactions, isEmpty);
  });

  test('حركة بنك أكبر من المتاح: تتسجل والتنبيه بيقول صرف زيادة', () {
    final n = PreviewNotifier(_state(salary: 1000, locked: 0));
    final err = n.addTransaction(
        type: TransactionType.expense,
        amount: 5000,
        category: 'بنك',
        external: true);
    expect(err, isNull);
    expect(n.state.transactions.length, 1);
    expect(n.state.overReserveForDisplay, 4000);
    // مفيش حجز في الحصالة، فالمشكلة صرف زيادة مش حجز زيادة.
    expect(n.state.totalLockedInGoals, 0);
  });
}
