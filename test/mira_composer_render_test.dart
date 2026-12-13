// شريط كتابة ميرا: زر المايك الدائري بعد ما بقى عليه الشكل، وشريط التسجيل.
import 'package:fekra/core/theme/app_theme.dart';
import 'package:fekra/features/ai_companion/widgets/companion_composer.dart';
import 'package:fekra/features/ai_companion/widgets/voice_recording_bar.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  Future<void> shoot(WidgetTester tester, Widget child, String name) async {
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
              child: SizedBox(width: 360, child: child),
            ),
          ),
        ),
      ),
    ));
    await tester.pump(const Duration(milliseconds: 50));
    await expectLater(find.byKey(const ValueKey('shot')),
        matchesGoldenFile('/tmp/mira_$name.png'));
  }

  testWidgets('idle', (tester) async {
    await shoot(
      tester,
      CompanionComposer(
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
      ),
      'idle',
    );
  });

  testWidgets('listening', (tester) async {
    await shoot(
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
