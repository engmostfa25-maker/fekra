// توليد صور للمعاينة فقط (مش جزء من التطبيق).
import 'dart:io';
import 'dart:typed_data';

import 'package:fekra/core/theme/app_theme.dart';
import 'package:fekra/features/agenda/agenda_common.dart';
import 'package:fekra/models/fekra_models.dart';
import 'package:fekra/providers/fekra_provider.dart';
import 'package:fekra/render/views_preview.dart';
import 'package:fekra/screens/calendar.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';

Future<void> _loadFont(String family, String path) async {
  final file = File(path);
  if (!file.existsSync()) return;
  final bytes = file.readAsBytesSync();
  final loader = FontLoader(family)..addFont(Future.value(ByteData.view(Uint8List.fromList(bytes).buffer)));
  await loader.load();
}

/// وقت ثابت: الأجندة بترسم «النهاردة» والشهر الحالي، ولو خدت الوقت الحقيقي
/// الصورة بتفشل أول ما التاريخ يتغير.
DateTime _fixedClock() => DateTime(2026, 12, 9, 10, 0);

void main() {
  setUpAll(() async {
    await initializeDateFormatting('ar', null);
    await _loadFont('Cairo', '/usr/share/fonts/truetype/noto/NotoSansArabic-Regular.ttf');
    await _loadFont('Cairo', '/usr/share/fonts/truetype/noto/NotoSansArabic-Bold.ttf');
    await _loadFont('Cairo', '/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf');
    await _loadFont('Roboto', '/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf');
    await _loadFont('Roboto', '/usr/share/fonts/truetype/noto/NotoSansArabic-Regular.ttf');
    await _loadFont('CupertinoIcons', '/home/sandbox/.pub-cache/hosted/pub.dev/cupertino_icons-1.0.9/assets/CupertinoIcons.ttf');
    await _loadFont('packages/cupertino_icons/CupertinoIcons', '/home/sandbox/.pub-cache/hosted/pub.dev/cupertino_icons-1.0.9/assets/CupertinoIcons.ttf');
    await _loadFont('MaterialIcons', '/home/sandbox/sdk/flutter/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf');
  });

  final seeded = FekraState(
    profile: previewProfile,
    settings: AppSettings(lastSyncTime: DateTime(2026, 12, 9, 10)),
    vault: const EmergencyVaultConfig(),
    events: previewSampleEvents(_fixedClock()),
  );

  Widget app(AgendaViewMode mode) {
    return ProviderScope(
      overrides: [fekraProvider.overrideWith((ref) => PreviewNotifier(seeded))],
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: AppTheme.lightTheme,
        locale: const Locale('ar'),
        builder: (context, child) => Directionality(textDirection: TextDirection.rtl, child: child!),
        home: CalendarScreen(initialMode: mode, clock: _fixedClock),
      ),
    );
  }

  for (final mode in AgendaViewMode.values) {
    testWidgets('render ' + mode.name, (tester) async {
      tester.view.physicalSize = const Size(780, 1688);
      tester.view.devicePixelRatio = 2.0;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(app(mode));
      await tester.pump(const Duration(milliseconds: 400));
      // التايم لاين بيرسم خط «دلوقتي» وحساباته كلها من الساعة الحقيقية،
      // فصورته بتختلف كل دقيقة. مش بنقارن بيكسل هنا: بنتأكد إنه اتعرض
      // من غير أي خطأ بدل صورة مش قابلة للتكرار.
      if (mode == AgendaViewMode.timeline) {
        expect(tester.takeException(), isNull);
        expect(find.byType(CalendarScreen), findsOneWidget);
      } else {
        await expectLater(
            find.byType(CalendarScreen), matchesGoldenFile('goldens/' + mode.name + '.png'));
      }
    });
  }
}
