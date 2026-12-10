// صورة معاينة: كارت الفلوس بيورّي التاريخ، واللي مش واضح بيقول «مش محدد».
import 'dart:io';

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fekra/features/ai_router/models/parsed_command_models.dart';
import 'package:fekra/features/ai_router/widgets/confirmation_bottom_sheet.dart';

Future<void> _loadFont(String family, String path) async {
  final file = File(path);
  if (!file.existsSync()) return;
  final bytes = file.readAsBytesSync();
  final loader = FontLoader(family)
    ..addFont(Future.value(ByteData.view(Uint8List.fromList(bytes).buffer)));
  await loader.load();
}

void main() {
  setUpAll(() async {
    await _loadFont('Cairo', '/usr/share/fonts/truetype/noto/NotoSansArabic-Regular.ttf');
    await _loadFont('Cairo', '/usr/share/fonts/truetype/noto/NotoSansArabic-Bold.ttf');
    await _loadFont('Roboto', '/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf');
  });

  testWidgets('money card shows the day, and asks when it is unknown', (tester) async {
    tester.view.physicalSize = const Size(1080, 2000);
    tester.view.devicePixelRatio = 2.0;
    addTearDown(tester.view.reset);

    // وقت ثابت: الكارت بيعرض يوم العملية، ولو الوقت حقيقي الصورة بتفشل كل يوم.
    final now = DateTime(2026, 12, 9, 10, 0);
    final response = ParsedCommandResponse(
      transcribedText: 'صرفت 200 قهوة امبارح ودفعت 350 كهربا الشهر اللي فات',
      events: const [],
      debts: const [],
      commitments: const [],
      projects: const [],
      transactions: [
        ParsedTransactionItem(
          type: 'expense',
          amount: 200,
          category: 'طعام',
          note: 'قهوة',
          transactionDate: now.subtract(const Duration(days: 1)),
        ),
        ParsedTransactionItem(
          type: 'expense',
          amount: 350,
          category: 'فواتير',
          note: 'كهربا',
          transactionDate: now,
          dateNeedsConfirm: true,
        ),
        ParsedTransactionItem(
          type: 'expense',
          amount: 0,
          category: 'مواصلات',
          note: 'تاكسي',
          transactionDate: now,
          amountNeedsConfirm: true,
        ),
      ],
    );

    await tester.pumpWidget(MaterialApp(
      theme: ThemeData(useMaterial3: true, fontFamily: 'Cairo'),
      home: Directionality(
        textDirection: TextDirection.rtl,
        child: Scaffold(
          backgroundColor: const Color(0xFFF5F5F7),
          body: CategorizedConfirmationSheet(
            initialResponse: response,
            onConfirm: (_) {},
            onCancel: () {},
          ),
        ),
      ),
    ));
    await tester.pumpAndSettle();
    await expectLater(find.byType(CategorizedConfirmationSheet),
        matchesGoldenFile('goldens/money_date_sheet.png'));
  });

  testWidgets('مفيش حفظ وتاريخ المعاملة مش محدد', (tester) async {
    tester.view.physicalSize = const Size(1080, 2000);
    tester.view.devicePixelRatio = 2.0;
    addTearDown(tester.view.reset);

    final response = ParsedCommandResponse(
      transcribedText: 'دفعت 350 كهربا الشهر اللي فات',
      events: const [],
      debts: const [],
      commitments: const [],
      projects: const [],
      transactions: [
        ParsedTransactionItem(
          type: 'expense',
          amount: 350,
          category: 'فواتير',
          note: 'كهربا',
          dateNeedsConfirm: true,
        ),
      ],
    );

    await tester.pumpWidget(MaterialApp(
      theme: ThemeData(useMaterial3: true, fontFamily: 'Cairo'),
      home: Directionality(
        textDirection: TextDirection.rtl,
        child: Scaffold(
          body: CategorizedConfirmationSheet(
            initialResponse: response,
            onConfirm: (_) {},
            onCancel: () {},
          ),
        ),
      ),
    ));
    await tester.pumpAndSettle();

    await tester.tap(find.textContaining('تأكيد وحفظ الكل'));
    await tester.pumpAndSettle();

    expect(find.text('ناقص تاريخ'), findsOneWidget);
  });

  testWidgets('معاملة من غير مبلغ: مش محدد بالأحمر ومفيش حفظ غير لما يتكتب', (tester) async {
    tester.view.physicalSize = const Size(1080, 2000);
    tester.view.devicePixelRatio = 2.0;
    addTearDown(tester.view.reset);

    final response = ParsedCommandResponse(
      transcribedText: 'صرفت تاكسي امبارح',
      events: const [],
      debts: const [],
      commitments: const [],
      projects: const [],
      transactions: [
        ParsedTransactionItem(
          type: 'expense',
          amount: 0,
          category: 'مواصلات',
          note: 'تاكسي',
          transactionDate: DateTime(2026, 12, 9, 10, 0).subtract(const Duration(days: 1)),
          amountNeedsConfirm: true,
        ),
      ],
    );

    await tester.pumpWidget(MaterialApp(
      theme: ThemeData(useMaterial3: true, fontFamily: 'Cairo'),
      home: Directionality(
        textDirection: TextDirection.rtl,
        child: Scaffold(
          body: CategorizedConfirmationSheet(
            initialResponse: response,
            onConfirm: (_) {},
            onCancel: () {},
          ),
        ),
      ),
    ));
    await tester.pumpAndSettle();

    expect(find.textContaining('المبلغ: مش محدد'), findsOneWidget);

    await tester.tap(find.textContaining('تأكيد وحفظ الكل'));
    await tester.pumpAndSettle();
    expect(find.text('ناقص مبلغ'), findsOneWidget);
    await tester.tap(find.text('تمام'));
    await tester.pumpAndSettle();

    // بيكتب المبلغ بنفسه، والرقم اللي كتبه هو اللي بيتسجل.
    await tester.tap(find.textContaining('المبلغ: مش محدد'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(CupertinoTextField), '٢٥٠');
    await tester.tap(find.text('تمام'));
    await tester.pumpAndSettle();

    expect(find.textContaining('المبلغ: مش محدد'), findsNothing);
    expect(find.textContaining('250'), findsOneWidget);
  });
}
