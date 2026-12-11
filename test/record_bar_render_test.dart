// شكل شريط التسجيل زي ما بيظهر في الشات، مقاس موبايل 390×844.
import 'dart:io';
import 'dart:typed_data';

import 'package:fekra/core/theme/app_theme.dart';
import 'package:fekra/features/ai_companion/widgets/voice_recording_bar.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

Future<void> _loadFont(String family, String path) async {
  final file = File(path);
  if (!file.existsSync()) return;
  final bytes = file.readAsBytesSync();
  final loader = FontLoader(family)
    ..addFont(Future.value(ByteData.view(Uint8List.fromList(bytes).buffer)));
  await loader.load();
}

Widget _app(Widget child) => MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: AppTheme.lightTheme,
      locale: const Locale('ar'),
      home: Directionality(
        textDirection: TextDirection.rtl,
        child: Scaffold(
          body: SafeArea(
            child: Column(
              children: [const Spacer(), child],
            ),
          ),
        ),
      ),
    );

Widget _bar(int secondsAgo) => VoiceRecordingBar(
      startedAt: DateTime.now().subtract(Duration(seconds: secondsAgo)),
      onDiscard: () {},
      onSend: () {},
      onCancel: () {},
    );

void main() {
  setUpAll(() async {
    await _loadFont('Cairo', '/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf');
    await _loadFont('Cairo', '/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf');
    await _loadFont('Cairo', '/usr/share/fonts/truetype/noto/NotoSansArabic-Regular.ttf');
    await _loadFont('Cairo', '/usr/share/fonts/truetype/noto/NotoSansArabic-Bold.ttf');
    await _loadFont('Roboto', '/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf');
    await _loadFont('Roboto', '/usr/share/fonts/truetype/noto/NotoSansArabic-Regular.ttf');
    await _loadFont('MaterialIcons',
        '/home/sandbox/sdk/flutter/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf');
  });

  testWidgets('bar', (t) async {
    t.view.physicalSize = const Size(1170, 2532);
    t.view.devicePixelRatio = 3.0;
    addTearDown(t.view.reset);
    await t.pumpWidget(_app(_bar(7)));
    await t.pump(const Duration(milliseconds: 300));
    await expectLater(
        find.byType(MaterialApp), matchesGoldenFile('goldens/record_real_1_bar.png'));
    await t.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('cancel drag', (t) async {
    t.view.physicalSize = const Size(1170, 2532);
    t.view.devicePixelRatio = 3.0;
    addTearDown(t.view.reset);
    await t.pumpWidget(_app(_bar(23)));
    await t.pump(const Duration(milliseconds: 300));
    final gesture = await t.startGesture(t.getCenter(find.byType(VoiceRecordingBar)));
    await gesture.moveBy(const Offset(-140, 0));
    await t.pump(const Duration(milliseconds: 100));
    await expectLater(
        find.byType(MaterialApp), matchesGoldenFile('goldens/record_real_2_cancel.png'));
    await gesture.up();
    await t.pumpWidget(const SizedBox.shrink());
  });
}
