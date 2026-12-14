// صور التلات شاشات (فواتير/أوراق/مناسبات) + اختبار الحساب.
import 'dart:io';
import 'dart:typed_data';

import 'package:fekra/core/theme/app_theme.dart';
import 'package:fekra/features/dated/dated_models.dart';
import 'package:fekra/features/dated/dated_screen.dart';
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

DateTime _fixedClock() => DateTime(2026, 12, 14, 10, 0);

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

  group('العناصر بالتواريخ', () {
    test('الباقي بالأيام والفايت', () {
      final now = _fixedClock();
      expect(
          DatedItem(id: 'a', title: 'نت', kind: DatedKind.bill, date: DateTime(2026, 12, 14))
              .daysLeft(now),
          0);
      expect(
          DatedItem(id: 'b', title: 'كهربا', kind: DatedKind.bill, date: DateTime(2026, 12, 16))
              .daysLeft(now),
          2);
      final late =
          DatedItem(id: 'c', title: 'غاز', kind: DatedKind.bill, date: DateTime(2026, 12, 10));
      expect(late.daysLeft(now), -4);
      expect(late.overdue(now), isTrue);
      expect(late.copyWith(done: true).overdue(now), isFalse);
    });

    test('المستحق قريب والفصل بين الأنواع', () {
      final now = _fixedClock();
      final book = DatedBook(items: [
        DatedItem(id: '1', title: 'نت', kind: DatedKind.bill, date: DateTime(2026, 12, 16)),
        DatedItem(id: '2', title: 'رخصة', kind: DatedKind.document, date: DateTime(2027, 3, 1)),
        DatedItem(id: '3', title: 'فاتورة قديمة', kind: DatedKind.bill, date: DateTime(2026, 12, 1), done: true),
      ]);
      expect(book.of(DatedKind.bill, now).length, 2);
      expect(book.dueSoon(DatedKind.bill, now).length, 1);
      expect(book.dueSoon(DatedKind.document, now, days: 7).isEmpty, isTrue);
    });

    test('حفظ وقراءة', () {
      final book = DatedBook(items: [
        DatedItem(
            id: '1',
            title: 'نت',
            kind: DatedKind.bill,
            date: DateTime(2026, 12, 14),
            amount: 320,
            monthly: true),
      ]);
      final back = DatedBook.fromJson(book.toJson());
      expect(back.items.single.amount, 320);
      expect(back.items.single.monthly, isTrue);
      expect(back.items.single.kind, DatedKind.bill);
    });
  });

  for (final kind in DatedKind.values) {
    testWidgets('صورة ${DatedScreen.titleOf(kind)}', (tester) async {
      final now = _fixedClock();
      final seeded = FekraState(
        profile: previewProfile,
        settings: AppSettings(lastSyncTime: now),
        vault: const EmergencyVaultConfig(),
        dated: DatedBook(items: [
          DatedItem(id: 'b1', title: 'نت البيت', kind: DatedKind.bill, date: DateTime(2026, 12, 16), amount: 320, monthly: true),
          DatedItem(id: 'b2', title: 'كهربا', kind: DatedKind.bill, date: DateTime(2026, 12, 10), amount: 410),
          DatedItem(id: 'd1', title: 'رخصة القيادة', kind: DatedKind.document, date: DateTime(2027, 2, 1)),
          DatedItem(id: 'd2', title: 'بطاقة الرقم القومي', kind: DatedKind.document, date: DateTime(2027, 6, 20)),
          DatedItem(id: 'o1', title: 'فرح أحمد', kind: DatedKind.occasion, date: DateTime(2026, 12, 19), amount: 500),
          DatedItem(id: 'o2', title: 'عزاء عمي', kind: DatedKind.occasion, date: DateTime(2026, 12, 15)),
        ]),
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
          home: DatedScreen(kind: kind, clock: _fixedClock),
        ),
      ));
      await tester.pumpAndSettle();
      expect(find.text(DatedScreen.titleOf(kind)), findsOneWidget);
      await expectLater(find.byType(DatedScreen),
          matchesGoldenFile('goldens/dated_${kind.name}.png'));
    });
  }
}

