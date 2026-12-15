// رِندَر اختيارين لمدخل «أفكار» من الرئيسية: كارت صغير، وزرار في الشريط.
// على 390 و430. مش جزء من التطبيق، صور للاختيار بس.
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:fekra/core/theme/app_theme.dart';
import 'package:fekra/features/ideas/ideas_entry.dart';
import 'package:fekra/models/fekra_models.dart';
import 'package:fekra/providers/fekra_provider.dart';
import 'package:fekra/render/views_preview.dart';
import 'package:fekra/screens/dashboard.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';

final String _outDir =
    Platform.environment['ENTRY_RENDER_DIR'] ?? Directory.systemTemp.path;

Future<void> _loadFont(String family, String path) async {
  final f = File(path);
  if (!f.existsSync()) return;
  final loader = FontLoader(family)
    ..addFont(Future.value(f.readAsBytesSync().buffer.asByteData()));
  await loader.load();
}

Future<void> _loadFonts() async {
  const noto = '/usr/share/fonts/truetype/noto';
  await _loadFont('Cairo', '$noto/NotoSansArabic-Regular.ttf');
  await _loadFont('Cairo', '$noto/NotoSansArabic-Bold.ttf');
  await _loadFont('Roboto', '/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf');
  await _loadFont('Roboto', '$noto/NotoSansArabic-Regular.ttf');
  await _loadFont('MaterialIcons',
      '${Platform.environment['HOME']}/sdk/flutter/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf');
  const cui =
      '/home/sandbox/.pub-cache/hosted/pub.dev/cupertino_icons-1.0.9/assets/CupertinoIcons.ttf';
  for (final fam in const [
    'CupertinoIcons',
    'packages/cupertino_icons/CupertinoIcons',
    'packages/cupertino_ui/CupertinoIcons',
  ]) {
    await _loadFont(fam, cui);
  }
}

FekraState _state() => FekraState(
      clock: () => DateTime(2026, 12, 15, 19),
      profile: previewProfile,
      settings: AppSettings(
          lastSyncTime: DateTime(2026, 12, 15, 19), nightlyCheckIn: false),
      vault: const EmergencyVaultConfig(),
      events: previewSampleEvents(DateTime(2026, 12, 15)),
    );

Widget _app(IdeasEntry? entry) => ProviderScope(
      overrides: [fekraProvider.overrideWith((ref) => PreviewNotifier(_state()))],
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: AppTheme.lightTheme,
        locale: const Locale('ar'),
        builder: (context, child) =>
            Directionality(textDirection: TextDirection.rtl, child: child!),
        home: entry == null
            ? const DashboardScreen()
            : DashboardScreen(ideasEntry: entry),
      ),
    );

Future<void> _render(WidgetTester tester, String path, IdeasEntry? entry) async {
  final key = GlobalKey();
  await tester.pumpWidget(RepaintBoundary(key: key, child: _app(entry)));
  await tester.pump(const Duration(milliseconds: 500));
  final boundary =
      key.currentContext!.findRenderObject() as RenderRepaintBoundary;
  late Uint8List bytes;
  await tester.runAsync(() async {
    final image = await boundary.toImage(pixelRatio: 1.0);
    final data = await image.toByteData(format: ui.ImageByteFormat.png);
    bytes = data!.buffer.asUint8List();
  });
  File(path).writeAsBytesSync(bytes);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    await initializeDateFormatting('ar', null);
    await _loadFonts();
  });

  tearDown(() {
    final view = TestWidgetsFlutterBinding.instance.platformDispatcher.views.first;
    view.resetPhysicalSize();
    view.resetDevicePixelRatio();
  });

  testWidgets('رِندَر مدخل أفكار: كارت وزرار على 390 و430', (tester) async {
    for (final size in const [390.0, 430.0]) {
      tester.view.physicalSize = Size(size * 2, (size == 390 ? 844 : 932) * 2);
      tester.view.devicePixelRatio = 2.0;
      await _render(tester, '$_outDir/entry_card_${size.toInt()}.png',
          IdeasEntry.card);

    }
    // الافتراضي بعد ما معاذ اختار: كارت من غير أي بارامتر.
    tester.view.physicalSize = const Size(780, 1688);
    tester.view.devicePixelRatio = 2.0;
    await _render(tester, '$_outDir/entry_default_390.png', null);
    for (final n in ['entry_card_390', 'entry_card_430', 'entry_default_390']) {
      expect(File('$_outDir/$n.png').existsSync(), isTrue, reason: n);
    }
  });
}
