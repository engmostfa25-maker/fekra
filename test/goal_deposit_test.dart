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

  // الحالة دي محجوز فيها 22000 من 18000، يعني المتاح بالسالب. القاعدة الجديدة:
  // مفيش إيداع يخلّي المتاح بالسالب، فالإيداع بيترفض وبيترجّع سبب واضح.
  test('إيداع فوق المتاح بيترفض ومابيتحفظش', () {
    final msg = n.depositToGoal('g1', 1000);
    expect(msg, isNotNull);
    expect(msg, contains('المتاح معاك 0'));
    expect(n.state.goals.first.savedAmount, 22000);
    expect(n.state.transactions.where((t) => t.type == TransactionType.goalDeposit), isEmpty);
  });

  test('إيداع في حدود المتاح بيعدي من غير حركة على المحفظة', () {
    final healthy = PreviewNotifier(
      FekraState(
        profile: const UserProfile(
          fullName: 'كريم',
          profession: 'مبرمج',
          currency: 'ج.م',
          monthlySalary: 60000,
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
    expect(healthy.depositToGoal('g1', 1000), isNull);
    expect(healthy.state.goals.first.savedAmount, 23000);
    // مفيش حركة جديدة على المحفظة: الإيداع بيكبّر المحصلة بس.
    expect(healthy.state.transactions.where((t) => t.type == TransactionType.goalDeposit), isEmpty);
  });
}
