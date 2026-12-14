// صور شاشة الأدوات والرئيسية اللي فيها زرار الأدوات.
import 'dart:io';
import 'dart:typed_data';

import 'package:fekra/core/theme/app_theme.dart';
import 'package:fekra/models/fekra_models.dart';
import 'package:fekra/providers/fekra_provider.dart';
import 'package:fekra/render/views_preview.dart';
import 'package:fekra/features/tools/tools_screen.dart';
import 'package:fekra/screens/dashboard.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<void> _loadFont(String family, String path) async {
  final file = File(path);
  if (!file.existsSync()) return;
  final bytes = file.readAsBytesSync();
  final loader = FontLoader(family)
    ..addFont(Future.value(ByteData.view(Uint8List.fromList(bytes).buffer)));
  await loader.load();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    await initializeDateFormatting('ar', null);
    SharedPreferences.setMockInitialValues({});
    await _loadFont('Cairo', '/usr/share/fonts/truetype/noto/NotoSansArabic-Regular.ttf');
    await _loadFont('Cairo', '/usr/share/fonts/truetype/noto/NotoSansArabic-Bold.ttf');
    await _loadFont('Roboto', '/usr/share/fonts/truetype/noto/NotoSansArabic-Regular.ttf');
    await _loadFont('Roboto', '/usr/share/fonts/truetype/noto/NotoSansArabic-Bold.ttf');
    const cupertinoFont =
        '/home/sandbox/.pub-cache/hosted/pub.dev/cupertino_icons-1.0.9/assets/CupertinoIcons.ttf';
    for (final family in const [
      'CupertinoIcons',
      'packages/cupertino_icons/CupertinoIcons',
      'packages/cupertino_ui/CupertinoIcons',
    ]) {
      await _loadFont(family, cupertinoFont);
    }
    await _loadFont('MaterialIcons',
        '/home/sandbox/.pub-cache/hosted/pub.dev/cupertino_icons-1.0.9/assets/CupertinoIcons.ttf');
  });

  FekraState seeded({bool cycleTracking = false}) => FekraState(
        profile: previewProfile,
        settings: AppSettings(
          lastSyncTime: DateTime(2026, 12, 14),
          cycleTrackingEnabled: cycleTracking,
        ),
        vault: const EmergencyVaultConfig(),
        events: previewSampleEvents(DateTime(2026, 12, 14)),
      );

  Future<void> pumpApp(WidgetTester tester, Widget home,
      {Size size = const Size(780, 1688), bool cycleTracking = false}) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 2.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(ProviderScope(
      overrides: [
        fekraProvider.overrideWith((ref) => PreviewNotifier(seeded(cycleTracking: cycleTracking)))
      ],
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: AppTheme.lightTheme,
        locale: const Locale('ar'),
        builder: (context, child) =>
            Directionality(textDirection: TextDirection.rtl, child: child!),
        home: home,
      ),
    ));
    await tester.pumpAndSettle();
  }

  testWidgets('الأدوات من غير الدورة: ١٣ أداة والدورة مخفية', (tester) async {
    await pumpApp(tester, const ToolsScreen(), size: const Size(780, 2500));
    for (final title in const [
      'ورد القرآن',
      'الدوا',
      'فلوس النهاردة',
      'مذاكرة النهاردة',
      'الأذكار',
      'وقت الشاشة',
      'المية والوزن',
      'الفواتير',
      'صلاحية الأوراق',
      'المناسبات',
      'الصيام',
      'قايمة المشتريات',
      'الذهب والدولار',
    ]) {
      expect(find.text(title), findsOneWidget, reason: title);
    }
    expect(find.text('الدورة الشهرية'), findsNothing);
    await expectLater(find.byType(ToolsScreen), matchesGoldenFile('goldens/tools_hidden_cycle.png'));
  });

  testWidgets('الأدوات بعد تفعيل الدورة: الكارت ظاهر', (tester) async {
    await pumpApp(tester, const ToolsScreen(),
        size: const Size(780, 2500), cycleTracking: true);
    expect(find.text('الدورة الشهرية'), findsOneWidget);
    await expectLater(find.byType(ToolsScreen), matchesGoldenFile('goldens/tools_enabled_cycle.png'));
  });

  testWidgets('الرئيسية فيها زرار الأدوات', (tester) async {
    await pumpApp(tester, const DashboardScreen());
    expect(find.byIcon(CupertinoIcons.square_grid_2x2), findsOneWidget);
    await expectLater(
        find.byType(DashboardScreen), matchesGoldenFile('goldens/dashboard_tools.png'));
  });
}
