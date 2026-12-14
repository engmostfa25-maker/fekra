// صورة شاشة «الإعدادات الكاملة» وهي بتوري اختصارات الـ١٤ شاشة.
import 'dart:io';
import 'dart:typed_data';

import 'package:fekra/core/theme/app_theme.dart';
import 'package:fekra/models/fekra_models.dart';
import 'package:fekra/providers/fekra_provider.dart';
import 'package:fekra/render/views_preview.dart';
import 'package:fekra/screens/settings.dart';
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
        '/home/sandbox/sdk/flutter/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf');
  });

  testWidgets('صورة اختصارات الإعدادات', (tester) async {
    final now = DateTime(2026, 12, 14, 9, 0);
    final seeded = FekraState(
      profile: previewProfile,
      settings: AppSettings(lastSyncTime: now),
      vault: const EmergencyVaultConfig(),
    );

    // شاشة طويلة عشان القايمة كلها تبان في صورة واحدة.
    tester.view.physicalSize = const Size(780, 3400);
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
        home: const SettingsScreen(),
      ),
    ));
    await tester.pumpAndSettle();

    // الـ١٤ لازم يكونوا موجودين في الشجرة.
    for (final title in const [
      'ورد القرآن',
      'الدوا',
      'فلوس النهاردة',
      'مذاكرة النهاردة',
      'الدورة الشهرية',
      'أذكار الصباح والمساء',
      'وقت الشاشة',
      'المية والوزن',
      'الفواتير والاشتراكات',
      'صلاحية الأوراق',
      'المناسبات والواجب',
      'الصيام',
      'قايمة المشتريات',
      'الذهب والدولار',
    ]) {
      expect(find.text(title), findsWidgets, reason: title);
    }

    await expectLater(
        find.byType(SettingsScreen), matchesGoldenFile('goldens/settings_shortcuts.png'));
  });
}
