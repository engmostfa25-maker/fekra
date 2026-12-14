// توليد صورة لشاشة ورد القرآن + اختبار حساب الورد نفسه.
import 'dart:io';
import 'dart:typed_data';

import 'package:fekra/core/theme/app_theme.dart';
import 'package:fekra/features/muslim/models/quran_wird_model.dart';
import 'package:fekra/features/muslim/services/quran_index.dart';
import 'package:fekra/features/muslim/views/quran_wird_screen.dart';
import 'package:fekra/models/fekra_models.dart';
import 'package:fekra/models/kids_models.dart';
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

DateTime _fixedClock() => DateTime(2026, 12, 14, 9, 30);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    await initializeDateFormatting('ar', null);
    await _loadFont('Cairo', '/usr/share/fonts/truetype/noto/NotoSansArabic-Regular.ttf');
    await _loadFont('Cairo', '/usr/share/fonts/truetype/noto/NotoSansArabic-Bold.ttf');
    await _loadFont('Roboto', '/usr/share/fonts/truetype/noto/NotoSansArabic-Regular.ttf');
    await _loadFont('Roboto', '/usr/share/fonts/truetype/noto/NotoSansArabic-Bold.ttf');
    // النوتو العربي مفيهوش % ولا •، والموبايل بيرسمهم من خط النظام.
    await _loadFont('Roboto', '/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf');
    await _loadFont('Cairo', '/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf');
    await _loadFont('NaskhArabic', 'assets/fonts/NotoNaskhArabic-Regular.ttf');
    await _loadFont('NaskhArabic', 'assets/fonts/NotoNaskhArabic-Bold.ttf');
    await _loadFont('MaterialIcons',
        '/home/sandbox/sdk/flutter/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf');
  });

  group('حساب الورد', () {
    test('المصحف كامل: ٦٠٤ صفحة و٣٠ جزء', () async {
      final index = await QuranIndex.load();
      expect(index.ayahs.length, 6236);
      expect(index.firstPageOfJuz(1), 1);
      expect(index.lastPageOfJuz(30), 604);
      // صفحة واحدة ممكن تشيل آخر جزء وبداية اللي بعده، فالأجزاء بتتداخل على
      // مستوى الصفحة. المضمون إن كل جزء ليه مدى، والبدايات بتزيد.
      for (var juz = 1; juz <= 30; juz++) {
        expect(index.firstPageOfJuz(juz), lessThanOrEqualTo(index.lastPageOfJuz(juz)));
        if (juz > 1) {
          expect(index.firstPageOfJuz(juz),
              greaterThanOrEqualTo(index.lastPageOfJuz(juz - 1)));
          expect(index.firstPageOfJuz(juz), greaterThan(index.firstPageOfJuz(juz - 1)));
        }
      }
    });

    test('ورد الصفحات: من المؤشر للمقدار', () async {
      final index = await QuranIndex.load();
      const wird = QuranWird(enabled: true, unit: QuranWird.unitPages, dailyAmount: 5, cursorPage: 1);
      final portion = index.portionFor(wird);
      expect(portion.from, 1);
      expect(portion.to, 5);
      expect(portion.pageCount, 5);
      expect(portion.ayahs, isNotEmpty);
      expect(portion.surahLabel, isNotEmpty);
    });

    test('ورد الأجزاء: الجزء كامل من أوله لآخره', () async {
      final index = await QuranIndex.load();
      const wird = QuranWird(enabled: true, unit: QuranWird.unitJuz, dailyAmount: 1, cursorPage: 1);
      final portion = index.portionFor(wird);
      expect(portion.from, index.firstPageOfJuz(1));
      expect(portion.to, index.lastPageOfJuz(1));
    });

    test('التقدّم والحساب اليومي', () async {
      const wird = QuranWird(enabled: true, dailyAmount: 10, khatmaDays: 60, cursorPage: 101);
      expect(wird.pagesRead, 100);
      expect(wird.pagesLeft, 504);
      final index = await QuranIndex.load();
      expect(index.neededPagesPerDay(wird), 9); // 504 / 60
      expect(index.daysToFinish(wird), 51); // 504 / 10
    });

    test('حفظ وقراءة الحالة', () {
      const wird = QuranWird(
        enabled: true,
        dailyAmount: 15,
        khatmaDays: 30,
        cursorPage: 46,
        doneDays: ['2026-12-13'],
        kids: [KidWird(kidId: 'k1', name: 'يوسف', pagesPerDay: 2, cursorPage: 12)],
      );
      final back = QuranWird.fromJson(wird.toJson());
      expect(back.dailyAmount, 15);
      expect(back.cursorPage, 46);
      expect(back.doneDays, ['2026-12-13']);
      expect(back.kids.single.name, 'يوسف');
      expect(back.kids.single.cursorPage, 12);
    });
  });

  testWidgets('صورة شاشة ورد القرآن', (tester) async {
    final seeded = FekraState(
      profile: previewProfile,
      settings: AppSettings(lastSyncTime: _fixedClock()),
      vault: const EmergencyVaultConfig(),
      quranWird: const QuranWird(
        enabled: true,
        unit: QuranWird.unitPages,
        dailyAmount: 5,
        khatmaDays: 60,
        cursorPage: 41,
        doneDays: ['2026-12-13', '2026-12-12', '2026-12-11'],
        kids: [
          KidWird(kidId: 'k1', name: 'يوسف', pagesPerDay: 2, cursorPage: 13),
          KidWird(kidId: 'k2', name: 'مريم', pagesPerDay: 1, cursorPage: 5),
        ],
      ),
      kids: const [
        Kid(id: 'k1', name: 'يوسف', age: 9),
        Kid(id: 'k2', name: 'مريم', age: 7),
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
        home: QuranWirdScreen(clock: _fixedClock),
      ),
    ));
    // المصحف بيتحمّل من الأصل، فمحتاج وقت
    for (var i = 0; i < 40; i++) {
      await tester.pump(const Duration(milliseconds: 50));
      if (find.byType(CircularProgressIndicator).evaluate().isEmpty) break;
    }
    await tester.pumpAndSettle();

    expect(find.text('ورد النهاردة'), findsOneWidget);
    await expectLater(
        find.byType(QuranWirdScreen), matchesGoldenFile('goldens/quran_wird.png'));

    // نص الورد نفسه: أهم جزء في الشاشة، ولازم يتشاف قبل أي تسليم.
    await tester.tap(find.text('اقرا ورد النهاردة من هنا'));
    await tester.pumpAndSettle();
    await expectLater(
        find.byType(QuranWirdScreen), matchesGoldenFile('goldens/quran_wird_reading.png'));
  });
}
