// صور شاشة الدوا + اختبار حساب الجرعات.
import 'dart:io';
import 'dart:typed_data';

import 'package:fekra/core/theme/app_theme.dart';
import 'package:fekra/features/medications/models/medication_models.dart';
import 'package:fekra/features/medications/screens/dose_alarm_screen.dart';
import 'package:fekra/features/medications/screens/medications_screen.dart';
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

DateTime _fixedClock() => DateTime(2026, 12, 14, 14, 20);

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

  group('حساب الجرعات', () {
    test('حالة كل جرعة على مدار اليوم', () {
      final now = _fixedClock(); // ٢:٢٠ م
      final plan = MedicationPlan(
        id: 'p1',
        name: 'ميتفورمين',
        amount: 'قرص',
        times: const ['08:00', '14:00', '20:00'],
        taken: {MedicationPlan.doseKey(now, '08:00'): DateTime(2026, 12, 14, 8, 5).toIso8601String()},
      );
      final doses = plan.dosesOn(now);
      expect(doses.length, 3);
      expect(doses[0].status, DoseStatus.taken);
      expect(doses[0].takenAt!.hour, 8);
      expect(doses[1].status, DoseStatus.due); // ٢:٠٠ ولسه في المهلة
      expect(doses[2].status, DoseStatus.upcoming);
    });

    test('المتأخرة بعد المهلة والبره', () {
      final now = DateTime(2026, 12, 14, 16, 0);
      final plan = MedicationPlan(
        id: 'p2',
        name: 'كونكور',
        times: const ['09:00', '13:00'],
        away: {MedicationPlan.doseKey(now, '13:00'): now.toIso8601String()},
      );
      final doses = plan.dosesOn(now);
      expect(doses[0].status, DoseStatus.late);
      expect(doses[1].status, DoseStatus.away);
    });

    test('عدّ النهاردة والجرعة الجاية', () {
      final now = _fixedClock();
      final book = MedicationBook(plans: [
        MedicationPlan(
          id: 'a',
          name: 'ميتفورمين',
          times: const ['08:00', '20:00'],
          taken: {MedicationPlan.doseKey(now, '08:00'): now.toIso8601String()},
        ),
        const MedicationPlan(id: 'b', name: 'كونكور', times: ['09:00']),
      ]);
      expect(book.dosesOn(now).length, 3);
      expect(book.takenCount(now), 1);
      expect(book.nextDose(now)!.time, '20:00');
    });

    test('حفظ وقراءة دفتر الأدوية', () {
      final book = MedicationBook(plans: [
        MedicationPlan(
          id: 'a',
          name: 'ميتفورمين',
          amount: 'نص قرص',
          times: const ['08:00', '20:00'],
          taken: {'2026-12-14|08:00': '2026-12-14T08:05:00.000'},
        ),
      ]);
      final back = MedicationBook.fromJson(book.toJson());
      expect(back.plans.single.name, 'ميتفورمين');
      expect(back.plans.single.amount, 'نص قرص');
      expect(back.plans.single.times, ['08:00', '20:00']);
      expect(back.plans.single.taken['2026-12-14|08:00'], isNotNull);
    });
  });

  Widget app(FekraState seeded, Widget home) => ProviderScope(
        overrides: [fekraProvider.overrideWith((ref) => PreviewNotifier(seeded))],
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: AppTheme.lightTheme,
          locale: const Locale('ar'),
          builder: (context, child) =>
              Directionality(textDirection: TextDirection.rtl, child: child!),
          home: home,
        ),
      );

  FekraState seededState() {
    final now = _fixedClock();
    return FekraState(
      profile: previewProfile,
      settings: AppSettings(lastSyncTime: now),
      vault: const EmergencyVaultConfig(),
      medications: MedicationBook(plans: [
        MedicationPlan(
          id: 'med1',
          name: 'ميتفورمين',
          amount: 'قرص',
          times: const ['08:00', '14:00', '20:00'],
          note: 'بعد الأكل',
          taken: {
            MedicationPlan.doseKey(now, '08:00'): DateTime(2026, 12, 14, 8, 5).toIso8601String(),
          },
        ),
        const MedicationPlan(
          id: 'med2',
          name: 'كونكور',
          amount: 'نصف قرص',
          times: ['09:00'],
        ),
      ]),
    );
  }

  testWidgets('صورة شاشة الدوا', (tester) async {
    tester.view.physicalSize = const Size(780, 1688);
    tester.view.devicePixelRatio = 2.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(app(seededState(), MedicationsScreen(clock: _fixedClock)));
    await tester.pumpAndSettle();
    expect(find.text('جرعات النهاردة'), findsOneWidget);
    await expectLater(
        find.byType(MedicationsScreen), matchesGoldenFile('goldens/medications.png'));
  });

  testWidgets('صورة شاشة تنبيه الجرعة', (tester) async {
    tester.view.physicalSize = const Size(780, 1688);
    tester.view.devicePixelRatio = 2.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(app(
      seededState(),
      DoseAlarmScreen(planId: 'med1', time: '14:00', clock: _fixedClock),
    ));
    await tester.pumpAndSettle();
    expect(find.text('وقت الدوا'), findsOneWidget);
    await expectLater(
        find.byType(DoseAlarmScreen), matchesGoldenFile('goldens/dose_alarm.png'));
  });
}
