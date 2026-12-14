// صورة شاشة الصيام + اختبار الحساب.
import 'dart:io';
import 'dart:typed_data';

import 'package:fekra/core/theme/app_theme.dart';
import 'package:fekra/features/fasting/fasting_models.dart';
import 'package:fekra/features/fasting/fasting_screen.dart';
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

// ١٤ ديسمبر ٢٠٢٦ = الاثنين
DateTime _fixedClock() => DateTime(2026, 12, 14, 9, 0);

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

  group('الصيام', () {
    test('الاثنين والخميس بس', () {
      expect(FastingLog.sunnaDay(DateTime(2026, 12, 14)), isTrue); // الاثنين
      expect(FastingLog.sunnaDay(DateTime(2026, 12, 17)), isTrue); // الخميس
      expect(FastingLog.sunnaDay(DateTime(2026, 12, 16)), isFalse); // الأربعاء
      expect(FastingLog.sunnaDay(DateTime(2026, 12, 18)), isFalse); // الجمعة
    });

    test('تسجيل اليوم ورجوعه والقضاء', () {
      final now = _fixedClock();
      var log = const FastingLog();
      expect(log.fastedOn(now), isFalse);
      log = log.toggleToday(now);
      expect(log.fastedOn(now), isTrue);
      expect(log.streak(now), 1);
      log = log.toggleToday(now);
      expect(log.fastedOn(now), isFalse);
    });

    test('القضاء بينقص يوم عند القضاء', () {
      final now = _fixedClock();
      var log = const FastingLog(qadaLeft: 3);
      log = log.fastQada(now);
      expect(log.qadaLeft, 2);
      expect(log.fastedOn(now), isTrue);
      // لو مفيش قضاء مابينقصش تحت الصفر
      var zero = const FastingLog();
      zero = zero.fastQada(now);
      expect(zero.qadaLeft, 0);
    });

    test('حفظ وقراءة', () {
      final log = FastingLog(fastedDays: ['2026-12-14'], qadaLeft: 2);
      final back = FastingLog.fromJson(log.toJson());
      expect(back.fastedDays, ['2026-12-14']);
      expect(back.qadaLeft, 2);
    });
  });

  testWidgets('صورة شاشة الصيام', (tester) async {
    final now = _fixedClock();
    final seeded = FekraState(
      profile: previewProfile,
      settings: AppSettings(lastSyncTime: now),
      vault: const EmergencyVaultConfig(),
      fasting: FastingLog(fastedDays: ['2026-12-10', '2026-12-14'], qadaLeft: 3),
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
        home: FastingScreen(clock: _fixedClock),
      ),
    ));
    await tester.pumpAndSettle();
    expect(find.text('القضاء'), findsOneWidget);
    expect(find.text('التاريخ الهجري'), findsOneWidget);
    expect(find.text('4 رجب 1448'), findsOneWidget);
    expect(find.text('الأيام البيض'), findsOneWidget);
    expect(find.text('رمضان'), findsOneWidget);
    await expectLater(find.byType(FastingScreen), matchesGoldenFile('goldens/fasting.png'));
  });
}
