// قسم «المسلم» في الإعدادات: مطوي افتراضيًا، وبيتفتح بالدوسة.
import 'dart:io';
import 'dart:typed_data';

import 'package:fekra/core/theme/app_theme.dart';
import 'package:fekra/features/muslim/models/muslim_settings_model.dart';
import 'package:fekra/features/muslim/providers/muslim_provider.dart';
import 'package:fekra/models/fekra_models.dart';
import 'package:fekra/providers/fekra_provider.dart';
import 'package:fekra/render/views_preview.dart';
import 'package:fekra/screens/settings.dart';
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
    await _loadFont('Roboto', '/usr/share/fonts/truetype/noto/NotoSans-Regular.ttf');
    await _loadFont('Roboto', '/usr/share/fonts/truetype/noto/NotoSans-Bold.ttf');
    const cupertinoFont =
        '/home/sandbox/.pub-cache/hosted/pub.dev/cupertino_icons-1.0.9/assets/CupertinoIcons.ttf';
    for (final family in const [
      'CupertinoIcons',
      'packages/cupertino_icons/CupertinoIcons',
      'packages/cupertino_ui/CupertinoIcons',
    ]) {
      await _loadFont(family, cupertinoFont);
    }
  });

  Future<void> pump(WidgetTester tester) async {
    final muslim = const MuslimSettings(
      isEnabled: true,
      cityName: 'المنصورة (الدقهلية)، مصر',
      locationConfirmed: true,
      locationSource: 'manual',
    ).toJson();
    final seeded = FekraState(
      profile: previewProfile,
      settings: AppSettings(lastSyncTime: DateTime(2026, 12, 14)),
      vault: const EmergencyVaultConfig(),
      muslim: muslim,
    );
    tester.view.physicalSize = const Size(780, 2200);
    tester.view.devicePixelRatio = 2.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(ProviderScope(
      // «القادمة» بتتحسب من ساعة الجهاز، فالصورة الذهبية كانت بتفشل بعد ما
      // يعدي وقت الظهر والكارت يحوّل التركيز للعصر. بنثبّت الصلاة القادمة هنا
      // عشان الاختبار مايعتمدش على وقت تشغيله.
      overrides: [
        fekraProvider.overrideWith((ref) => PreviewNotifier(seeded)),
        nextPrayerProvider.overrideWithValue(PrayerItem(
          key: 'dhuhr',
          arabicName: 'صلاة الظهر',
          time: DateTime(2026, 12, 14, 11, 51),
        )),
      ],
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
  }

  testWidgets('مطوي افتراضيًا وبيتفتح بالدوسة', (tester) async {
    await pump(tester);
    // مطوي: تفاصيل القسم مش موجودة
    expect(find.text('المدينة والموقع المعتمد:'), findsNothing);
    expect(find.text('المسلم'), findsOneWidget);
    await expectLater(
        find.byType(SettingsScreen), matchesGoldenFile('goldens/muslim_collapsed.png'));

    // الدوسة على الهيدر بتفتح
    await tester.tap(find.text('المسلم'));
    await tester.pumpAndSettle();
    expect(find.text('المدينة والموقع المعتمد:'), findsOneWidget);
    await expectLater(
        find.byType(SettingsScreen), matchesGoldenFile('goldens/muslim_expanded.png'));

    // ودوسة تانية بتقفل
    await tester.tap(find.text('المسلم'));
    await tester.pumpAndSettle();
    expect(find.text('المدينة والموقع المعتمد:'), findsNothing);
  });
}
