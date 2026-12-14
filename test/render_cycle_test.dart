// صورة شاشة الدورة الشهرية + اختبار الحساب.
import 'dart:io';
import 'dart:typed_data';

import 'package:fekra/core/theme/app_theme.dart';
import 'package:fekra/features/cycle/cycle_models.dart';
import 'package:fekra/features/cycle/cycle_screen.dart';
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

  group('حساب الدورة', () {
    test('اليوم الحالي والمتبقي', () {
      final log = CycleLog(lastStart: DateTime(2026, 12, 3), cycleLength: 28);
      final now = _fixedClock();
      expect(log.dayOfCycle(now), 12);
      expect(log.daysToNext(now), 17); // ٣١ ديسمبر − ١٤ ديسمبر
      expect(log.nextStart(), DateTime(2026, 12, 31));
      expect(log.onPeriod(now), isFalse);
      expect(log.onPeriod(DateTime(2026, 12, 5)), isTrue);
    });

    test('بداية جديدة بتحدّث المتوسط من آخر دورات', () {
      final log = CycleLog(
        lastStart: DateTime(2026, 11, 5),
        cycleLength: 28,
        history: [DateTime(2026, 11, 5), DateTime(2026, 10, 8)],
      );
      final updated = log.startNew(DateTime(2026, 12, 3));
      expect(updated.lastStart, DateTime(2026, 12, 3));
      expect(updated.history.length, 3);
      // الفرق بين ٣ ديسمبر و٥ نوفمبر = ٢٨ يوم
      expect(updated.cycleLength, 28);
    });

    test('حفظ وقراءة', () {
      final log = CycleLog(
        lastStart: DateTime(2026, 12, 3),
        cycleLength: 26,
        periodLength: 6,
        history: [DateTime(2026, 12, 3), DateTime(2026, 11, 7)],
      );
      final back = CycleLog.fromJson(log.toJson())!;
      expect(back.cycleLength, 26);
      expect(back.periodLength, 6);
      expect(back.history.length, 2);
    });
  });

  testWidgets('صورة شاشة الدورة الشهرية', (tester) async {
    final now = _fixedClock();
    final seeded = FekraState(
      profile: previewProfile,
      settings: AppSettings(lastSyncTime: now),
      vault: const EmergencyVaultConfig(),
      cycle: CycleLog(
        lastStart: DateTime(2026, 12, 3),
        cycleLength: 28,
        periodLength: 5,
        history: [DateTime(2026, 12, 3), DateTime(2026, 11, 5), DateTime(2026, 10, 8)],
      ),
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
        home: CycleScreen(clock: _fixedClock),
      ),
    ));
    await tester.pumpAndSettle();
    expect(find.text('الدورة الجاية'), findsOneWidget);
    await expectLater(find.byType(CycleScreen), matchesGoldenFile('goldens/cycle.png'));
  });
}
