// صورة شاشة وقت الشاشة.
import 'dart:io';
import 'dart:typed_data';

import 'package:fekra/core/theme/app_theme.dart';
import 'package:fekra/features/ai_companion/services/usage_service.dart';
import 'package:fekra/features/screen_time/screen_time_screen.dart';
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

DateTime _fixedClock() => DateTime(2026, 12, 14, 19, 30);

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

  test('صياغة المدة', () {
    expect(ScreenTimeScreen.duration(45), '45 دقيقة');
    expect(ScreenTimeScreen.duration(60), '1 ساعة');
    expect(ScreenTimeScreen.duration(185), '3 ساعة و5 دقيقة');
  });

  testWidgets('صورة شاشة وقت الشاشة', (tester) async {
    final now = _fixedClock();
    final seeded = FekraState(
      profile: previewProfile,
      settings: AppSettings(lastSyncTime: now),
      vault: const EmergencyVaultConfig(),
      events: [
        FekraEvent(
          id: 'e1',
          title: 'مذاكرة أحياء',
          type: EventType.skill,
          startTime: DateTime(2026, 12, 14, 16, 0),
          endTime: DateTime(2026, 12, 14, 17, 0),
          isCompleted: true,
        ),
        FekraEvent(
          id: 'e2',
          title: 'جيم',
          type: EventType.leisure,
          startTime: DateTime(2026, 12, 14, 20, 0),
          endTime: DateTime(2026, 12, 14, 21, 0),
        ),
        FekraEvent(
          id: 'e3',
          title: 'مكالمة مع العميل',
          type: EventType.work,
          startTime: DateTime(2026, 12, 14, 21, 30),
          endTime: DateTime(2026, 12, 14, 22, 0),
        ),
      ],
      screenTime: const {'enabled': true, 'hour': 20},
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
        home: ScreenTimeScreen(
          clock: _fixedClock,
          debugUsage: const UsageSnapshot(totalMinutes: 194, topApps: [
            (name: 'يوتيوب', minutes: 96),
            (name: 'إنستجرام', minutes: 47),
            (name: 'واتساب', minutes: 22),
          ]),
        ),
      ),
    ));
    await tester.pumpAndSettle();
    expect(find.text('على الموبايل النهاردة'), findsOneWidget);
    await expectLater(
        find.byType(ScreenTimeScreen), matchesGoldenFile('goldens/screen_time.png'));
  });
}
