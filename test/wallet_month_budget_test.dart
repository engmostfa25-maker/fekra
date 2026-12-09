import 'package:fekra/models/fekra_models.dart';
import 'package:fekra/providers/fekra_provider.dart';
import 'package:fekra/render/views_preview.dart';
import 'package:fekra/screens/wallet.dart';
import 'package:fekra/core/theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final now = DateTime.now();
  final lastMonth = DateTime(now.year, now.month - 1, 15, 12);

  final state = FekraState(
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
    settings: AppSettings(lastSyncTime: now, monthlyBudgetLimit: 15000),
    vault: const EmergencyVaultConfig(),
    cloudSynced: true,
    transactions: [
      FekraTransaction(
        id: 'old',
        type: TransactionType.expense,
        amount: 20000,
        category: 'طعام',
        description: 'الشهر اللي فات',
        date: lastMonth,
      ),
      FekraTransaction(
        id: 'new',
        type: TransactionType.expense,
        amount: 3328,
        category: 'طعام',
        description: 'الشهر ده',
        date: DateTime(now.year, now.month, 2, 12),
      ),
    ],
  );

  test('expensesThisMonth counts only this month', () {
    expect(state.expensesThisMonth, 3328);
    expect(state.totalExpenses, 23328);
  });

  testWidgets('the wallet budget line shows this month, not all time', (tester) async {
    await initializeDateFormatting('ar', null);
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(ProviderScope(
      overrides: [fekraProvider.overrideWith((ref) => PreviewNotifier(state))],
      child: MaterialApp(
        theme: AppTheme.lightTheme,
        locale: const Locale('ar'),
        builder: (c, child) => Directionality(textDirection: TextDirection.rtl, child: child!),
        home: const WalletScreen(),
      ),
    ));
    await tester.pump(const Duration(milliseconds: 300));
    final texts = [
      for (final e in find.byType(Text).evaluate())
        (e.widget as Text).data ?? (e.widget as Text).textSpan?.toPlainText() ?? ''
    ];
    expect(texts.any((s) => s.contains('3328') && s.contains('15000')), isTrue,
        reason: 'the monthly budget line should read 3328 / 15000, got: $texts');
    expect(texts.any((s) => s.contains('23328')), isFalse);
  });
}
