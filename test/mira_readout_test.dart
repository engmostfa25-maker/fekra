// سطر قياس الرد: بتاع التطوير بس، ولازم ما يوصلش لشاشة المستخدم.
import 'package:fekra/core/services/latency_probe.dart';
import 'package:fekra/core/theme/app_theme.dart';
import 'package:fekra/features/ai_companion/widgets/companion_composer.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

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

Future<void> _pump(WidgetTester tester) async {
  tester.view.physicalSize = const Size(1080, 720);
  tester.view.devicePixelRatio = 3.0;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(MaterialApp(
    theme: AppTheme.lightTheme,
    home: Scaffold(body: _composer()),
  ));
  await tester.pump(const Duration(milliseconds: 50));
}

void main() {
  setUp(() => LatencyProbe.lastLine.value = null);
  tearDown(() => LatencyProbe.hideReadoutsForTest = false);

  testWidgets('السطر بيظهر في التطوير', (tester) async {
    LatencyProbe.hideReadoutsForTest = false;
    LatencyProbe.lastLine.value =
        'قياس الرد: stt=120ms  gemini=980ms  tts=210ms  total=1310ms';
    await _pump(tester);
    expect(find.textContaining('قياس الرد'), findsOneWidget);
  });

  testWidgets('السطر مش بيظهر زي الريليز', (tester) async {
    LatencyProbe.hideReadoutsForTest = true;
    LatencyProbe.lastLine.value =
        'قياس الرد: stt=120ms  gemini=980ms  tts=210ms  total=1310ms';
    await _pump(tester);
    expect(find.textContaining('قياس الرد'), findsNothing);
    expect(find.textContaining('ms'), findsNothing);
  });

  testWidgets('البروب نفسه مش بيكتب السطر في وضع الريليز', (tester) async {
    LatencyProbe.hideReadoutsForTest = true;
    LatencyProbe.reset();
    LatencyProbe.mark('request_sent');
    LatencyProbe.mark('reply_received');
    final line = LatencyProbe.finish();
    expect(line, isNotNull);
    expect(LatencyProbe.lastLine.value, isNull);
  });
}
