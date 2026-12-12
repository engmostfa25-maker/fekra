// سطر قياس الرد: لازم ما يظهرش على شاشة المستخدم في الريليز.
import 'dart:io';

import 'package:fekra/core/services/latency_probe.dart';
import 'package:fekra/core/theme/app_theme.dart';
import 'package:fekra/features/ai_companion/widgets/companion_composer.dart';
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

Widget _composer() => CompanionComposer(
      controller: TextEditingController(),
      busy: false,
      ready: true,
      isListening: false,
      recordStartedAt: null,
      caption: null,
      onSend: () {},
      onMicTap: () {},
      onStopAndSend: () {},
      onDiscard: () {},
    );

Future<void> _shoot(WidgetTester tester, Widget child, String name) async {
  tester.view.physicalSize = const Size(1080, 320);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(MaterialApp(
    theme: AppTheme.lightTheme,
    home: Scaffold(
      body: SizedBox(
        width: 1080,
        height: 260,
        child: RepaintBoundary(
          key: const ValueKey('shot'),
          child: Transform.scale(
            scale: 3,
            alignment: Alignment.topLeft,
            child: Align(
              alignment: Alignment.topLeft,
              child: SizedBox(width: 360, child: child),
            ),
          ),
        ),
      ),
    ),
  ));
  await tester.pump(const Duration(milliseconds: 50));
  await tester.runAsync(() async {
    final el = tester.element(find.byKey(const ValueKey('shot')));
    await precacheImage(const AssetImage('assets/brand/logo_white.png'), el);
  });
  await tester.pump(const Duration(milliseconds: 50));
  await expectLater(
      find.byKey(const ValueKey('shot')), matchesGoldenFile('/tmp/rd_$name.png'));
}

void main() {
  setUpAll(() async {
    await _loadFont(
        'Cairo', '/usr/share/fonts/truetype/noto/NotoSansArabic-Regular.ttf');
    await _loadFont(
        'Cairo', '/usr/share/fonts/truetype/noto/NotoSansArabic-Bold.ttf');
  });

  setUp(() => LatencyProbe.lastLine.value = null);
  tearDown(() => LatencyProbe.hideReadoutsForTest = false);

  testWidgets('السطر بيظهر في التطوير', (tester) async {
    LatencyProbe.hideReadoutsForTest = false;
    LatencyProbe.lastLine.value =
        'قياس الرد: stt=120ms  gemini=980ms  tts=210ms  total=1310ms';
    await _shoot(tester, _composer(), 'withline');
    expect(find.textContaining('قياس الرد'), findsOneWidget);
  });

  testWidgets('السطر مش بيظهر زي الريليز', (tester) async {
    LatencyProbe.hideReadoutsForTest = true;
    LatencyProbe.lastLine.value =
        'قياس الرد: stt=120ms  gemini=980ms  tts=210ms  total=1310ms';
    await _shoot(tester, _composer(), 'noline');
    expect(find.textContaining('قياس الرد'), findsNothing);
    expect(find.textContaining('ms'), findsNothing);
  });

  testWidgets('شريط السماع زي ما هو', (tester) async {
    LatencyProbe.hideReadoutsForTest = true;
    await _shoot(
      tester,
      VoiceRecordingBar(
        startedAt: DateTime.now(),
        onDiscard: () {},
        onSend: () {},
        onCancel: () {},
      ),
      'listen',
    );
  });
}
