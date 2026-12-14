// صورة شاشة المية والوزن + اختبار الحساب، والتأكد إنهم على الجهاز بس.
import 'dart:io';
import 'dart:typed_data';

import 'package:fekra/core/theme/app_theme.dart';
import 'package:fekra/features/health/health_models.dart';
import 'package:fekra/features/health/water_weight_screen.dart';
import 'package:fekra/features/sync/state_merge.dart';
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

DateTime _fixedClock() => DateTime(2026, 12, 14, 15, 0);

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

  group('المية والوزن', () {
    test('هدف المية من الوزن، وحد أدنى وأقصى', () {
      expect(WaterLog.goalFor(80), 2800);
      expect(WaterLog.goalFor(null), WaterLog.defaultMl);
      expect(WaterLog.goalFor(10), 1000);
      expect(WaterLog.goalFor(300), 5000);
    });

    test('زيادة الكوب والرجوع', () {
      final now = _fixedClock();
      var log = const WaterLog();
      log = log.add(now, 250);
      log = log.add(now, 500);
      expect(log.today(now), 750);
      log = log.undo(now);
      expect(log.today(now), 500);
    });

    test('الوزن: الأحدث والفرق، وقراءة واحدة في اليوم', () {
      final now = _fixedClock();
      var log = const WeightLog();
      log = log.add(now.subtract(const Duration(days: 7)), 82);
      log = log.add(now, 80.5);
      expect(log.latest, 80.5);
      expect(log.change!.toStringAsFixed(1), '-1.5');
      // نفس اليوم تاني: بتستبدل مش بتضيف
      log = log.add(now.add(const Duration(hours: 2)), 80.0);
      expect(log.entries.length, 2);
      expect(log.latest, 80.0);
    });

    test('المية والوزن مابيت رفعوش للسحابة', () {
      final snapshot = {
        'profile': {'fullName': 'مصطفى'},
        'water': {'byDay': {'2026-12-14': 750}},
        'weight': {
          'entries': [
            {'date': '2026-12-14T00:00:00.000', 'kg': 80.5}
          ]
        },
      };
      final stripped = stripForUpload(snapshot);
      expect(stripped.containsKey('water'), isFalse);
      expect(stripped.containsKey('weight'), isFalse);
      expect(stripped.containsKey('profile'), isTrue);
    });
  });

  testWidgets('صورة شاشة المية والوزن', (tester) async {
    final now = _fixedClock();
    final seeded = FekraState(
      profile: previewProfile,
      settings: AppSettings(lastSyncTime: now),
      vault: const EmergencyVaultConfig(),
      water: WaterLog(byDay: {WaterLog.dayKey(now): 1250}),
      weight: WeightLog(entries: [
        WeightEntry(date: DateTime(2026, 12, 14), kg: 80.5),
        WeightEntry(date: DateTime(2026, 12, 7), kg: 82),
        WeightEntry(date: DateTime(2026, 11, 30), kg: 82.4),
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
        home: WaterWeightScreen(clock: _fixedClock),
      ),
    ));
    await tester.pumpAndSettle();
    expect(find.text('مية النهاردة'), findsOneWidget);
    await expectLater(
        find.byType(WaterWeightScreen), matchesGoldenFile('goldens/water_weight.png'));
  });
}
