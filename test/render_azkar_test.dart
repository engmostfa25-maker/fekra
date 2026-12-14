// صورة شاشة الأذكار + اختبار العدّاد.
import 'dart:io';
import 'dart:typed_data';

import 'package:fekra/core/theme/app_theme.dart';
import 'package:fekra/features/azkar/azkar_models.dart';
import 'package:fekra/features/azkar/azkar_screen.dart';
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

DateTime _fixedClock() => DateTime(2026, 12, 14, 8, 0);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    await initializeDateFormatting('ar', null);
    await _loadFont('Cairo', '/usr/share/fonts/truetype/noto/NotoSansArabic-Regular.ttf');
    await _loadFont('Cairo', '/usr/share/fonts/truetype/noto/NotoSansArabic-Bold.ttf');
    // النص فيه أقواس لاتينية من المصدر، ولازم خط فيه الحروف دي عشان
    // الصورة تمثل الموبايل بدل ما تطلع مربعات.
    await _loadFont('Roboto', '/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf');
    await _loadFont('NaskhArabic', 'assets/fonts/NotoNaskhArabic-Regular.ttf');
    await _loadFont('NaskhArabic', 'assets/fonts/NotoNaskhArabic-Bold.ttf');
    await _loadFont('MaterialIcons',
        '/home/sandbox/sdk/flutter/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf');
  });

  group('عدّاد الأذكار', () {
    const item = AzkarItem(id: 76, text: 'قل هو الله أحد', repeat: 3);

    test('بيزيد لآخر العدد وبعدها بيقف', () {
      final now = _fixedClock();
      var p = const AzkarProgress();
      expect(p.countOf(now, item), 0);
      p = p.increment(now, item);
      p = p.increment(now, item);
      expect(p.countOf(now, item), 2);
      expect(p.done(now, item), isFalse);
      p = p.increment(now, item);
      p = p.increment(now, item); // زيادة كمان مش بتعدي المطلوب
      expect(p.countOf(now, item), 3);
      expect(p.done(now, item), isTrue);
    });

    test('يوم جديد بيبدأ من صفر، والتصفير بيمسح النهاردة بس', () {
      final today = _fixedClock();
      final yesterday = today.subtract(const Duration(days: 1));
      var p = const AzkarProgress();
      p = p.increment(yesterday, item);
      p = p.increment(today, item);
      expect(p.countOf(today, item), 1);
      expect(p.countOf(yesterday, item), 1);
      final reset = p.resetToday(today);
      expect(reset.countOf(today, item), 0);
      expect(reset.countOf(yesterday, item), 1);
    });

    test('حفظ وقراءة', () {
      final p = AzkarProgress.fromJson(
          const AzkarProgress(counts: {'2026-12-14|76': 2}, morningHour: 7).toJson());
      expect(p.counts['2026-12-14|76'], 2);
      expect(p.morningHour, 7);
    });

    test('الكتاب بيتحمّل من الأصل: ٢٤ ذكر وفيهم اللي بيتقال ١٠٠ مرة', () async {
      final items = await AzkarLibrary.load(rootBundle.loadString);
      expect(items.length, 24);
      expect(items.any((i) => i.repeat == 100), isTrue);
      expect(items.every((i) => i.text.trim().isNotEmpty), isTrue);
    });
  });

  testWidgets('صورة شاشة الأذكار', (tester) async {
    final now = _fixedClock();
    final seeded = FekraState(
      profile: previewProfile,
      settings: AppSettings(lastSyncTime: now),
      vault: const EmergencyVaultConfig(),
      azkar: const AzkarProgress(counts: {'2026-12-14|75': 1, '2026-12-14|76': 3}),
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
        home: AzkarScreen(clock: _fixedClock),
      ),
    ));
    for (var i = 0; i < 40; i++) {
      await tester.pump(const Duration(milliseconds: 50));
      if (find.byType(CircularProgressIndicator).evaluate().isEmpty) break;
    }
    await tester.pumpAndSettle();
    expect(find.text('أذكار النهاردة'), findsOneWidget);
    await expectLater(find.byType(AzkarScreen), matchesGoldenFile('goldens/azkar.png'));
  });
}
