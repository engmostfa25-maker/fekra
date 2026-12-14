// صورة شاشة «فلوس النهاردة» + اختبار الحساب.
import 'dart:io';
import 'dart:typed_data';

import 'package:fekra/core/theme/app_theme.dart';
import 'package:fekra/features/daily_money/screens/daily_money_screen.dart';
import 'package:fekra/features/daily_money/services/daily_money_service.dart';
import 'package:fekra/models/fekra_models.dart';
import 'package:fekra/providers/fekra_provider.dart';
import 'package:fekra/render/views_preview.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';

Future<void> _loadFont(String family, String path) async {
  final file = File(path);
  if (!file.existsSync()) return;
  final bytes = file.readAsBytesSync();
  final loader = FontLoader(family)
    ..addFont(Future.value(ByteData.view(Uint8List.fromList(bytes).buffer)));
  await loader.load();
}

DateTime _fixedClock() => DateTime(2026, 12, 14, 11, 0);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    await initializeDateFormatting('ar', null);
    await _loadFont('Cairo', '/usr/share/fonts/truetype/noto/NotoSansArabic-Regular.ttf');
    await _loadFont('Cairo', '/usr/share/fonts/truetype/noto/NotoSansArabic-Bold.ttf');
    await _loadFont('Roboto', '/usr/share/fonts/truetype/noto/NotoSansArabic-Regular.ttf');
    await _loadFont('Roboto', '/usr/share/fonts/truetype/noto/NotoSansArabic-Bold.ttf');
    await _loadFont('MaterialIcons',
        '/home/sandbox/sdk/flutter/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf');
  });

  group('حساب فلوس النهاردة', () {
    test('الرقم = المتاح بعد الالتزامات مقسوم على الأيام', () {
      final plan = DailyMoneyService.planFor(
        available: 3600,
        commitments: const [
          CommitmentItem(
              id: 'c1', title: 'قسط التلاجة', type: CommitmentType.installment,
              monthlyAmount: 600, totalMonths: 12, remainingMonths: 5, dueDay: 20),
          CommitmentItem(
              id: 'c2', title: 'جمعية', type: CommitmentType.gameya,
              monthlyAmount: 500, totalMonths: 10, remainingMonths: 4, dueDay: 10),
        ],
        transactions: const [],
        salaryDay: 1,
        now: _fixedClock(), // ١٤ ديسمبر، القبض ١ يناير = ١٨ يوم
      );
      expect(plan.daysLeft, 18);
      // اللي فات يومه (١٠) مش محسوب تاني، واللي جاي (٢٠) محسوب
      expect(plan.obligationsLeft, 600);
      expect(plan.free, 3000);
      expect(plan.perDay.round(), 167);
    });

    test('اللي اتصرف النهاردة بيتخصم من رقم النهاردة', () {
      final plan = DailyMoneyService.planFor(
        available: 1000,
        commitments: const [],
        transactions: [
          FekraTransaction(
            id: 't1',
            type: TransactionType.expense,
            amount: 250,
            category: 'أكل',
            description: 'غدا',
            date: DateTime(2026, 12, 14, 13, 0),
          ),
          FekraTransaction(
            id: 't2',
            type: TransactionType.expense,
            amount: 900,
            category: 'أكل',
            description: 'امبارح',
            date: DateTime(2026, 12, 13, 20, 0),
          ),
        ],
        salaryDay: 20, // ٦ أيام
        now: _fixedClock(),
      );
      expect(plan.daysLeft, 6);
      expect(plan.spentToday, 250); // بتاع امبارح مش داخل
      expect(plan.perDay.round(), 167);
      expect(plan.remainingToday.round(), -83);
      expect(plan.overToday, isTrue);
    });

    test('رصيد سالب أو التزامات أكبر من المتاح = صفر مش رقم سالب', () {
      final plan = DailyMoneyService.planFor(
        available: 500,
        commitments: const [
          CommitmentItem(
              id: 'c1', title: 'قسط', type: CommitmentType.installment,
              monthlyAmount: 900, totalMonths: 6, remainingMonths: 3, dueDay: 25),
        ],
        transactions: const [],
        salaryDay: 1,
        now: _fixedClock(),
      );
      expect(plan.perDay, 0);
    });
  });

  testWidgets('صورة شاشة فلوس النهاردة', (tester) async {
    final now = _fixedClock();
    final seeded = FekraState(
      profile: previewProfile,
      settings: AppSettings(lastSyncTime: now),
      vault: const EmergencyVaultConfig(),
      commitments: const [
        CommitmentItem(
            id: 'c1', title: 'قسط التلاجة', type: CommitmentType.installment,
            monthlyAmount: 600, totalMonths: 12, remainingMonths: 5, dueDay: 20),
        CommitmentItem(
            id: 'c2', title: 'جمعية الشغل', type: CommitmentType.gameya,
            monthlyAmount: 500, totalMonths: 10, remainingMonths: 4, dueDay: 28),
      ],
      transactions: [
        FekraTransaction(
          id: 't1',
          type: TransactionType.income,
          amount: 1500,
          category: 'عمل حر',
          description: 'مشروع',
          date: DateTime(2026, 12, 2),
        ),
        FekraTransaction(
          id: 't2',
          type: TransactionType.expense,
          amount: 800,
          category: 'أكل',
          description: 'شهر ديسمبر',
          date: DateTime(2026, 12, 5),
        ),
        FekraTransaction(
          id: 't3',
          type: TransactionType.expense,
          amount: 180,
          category: 'مواصلات',
          description: 'النهاردة',
          date: DateTime(2026, 12, 14, 9, 30),
        ),
      ],
    );

    tester.view.physicalSize = const Size(780, 1688);
    tester.view.devicePixelRatio = 2.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(ProviderScope(
      overrides: [fekraProvider.overrideWith((ref) => PreviewNotifier(seeded))],
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: AppTheme.lightTheme,
        locale: const Locale('ar'),
        builder: (context, child) =>
            Directionality(textDirection: TextDirection.rtl, child: child!),
        home: DailyMoneyScreen(clock: _fixedClock),
      ),
    ));
    await tester.pumpAndSettle();
    expect(find.text('تقدر تصرف النهاردة'), findsOneWidget);
    await expectLater(
        find.byType(DailyMoneyScreen), matchesGoldenFile('goldens/daily_money.png'));
  });
}
