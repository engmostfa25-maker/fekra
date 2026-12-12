import 'package:fekra/features/ai_companion/widgets/voice_recording_bar.dart';
import 'package:flutter/cupertino.dart' show CupertinoIcons;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  Widget host(Widget child) => MaterialApp(
        home: Scaffold(
          body: Align(alignment: Alignment.bottomCenter, child: child),
        ),
      );

  testWidgets('بيبان العدّاد والإلغاء والبعت', (tester) async {
    var discarded = 0;
    var sent = 0;
    var cancelled = 0;
    await tester.pumpWidget(host(VoiceRecordingBar(
      startedAt: DateTime.now().subtract(const Duration(seconds: 65)),
      onDiscard: () => discarded++,
      onSend: () => sent++,
      onCancel: () => cancelled++,
    )));

    expect(find.text('سامعك...'), findsOneWidget);
    expect(find.textContaining('01:0'), findsOneWidget);
    expect(find.byIcon(CupertinoIcons.xmark), findsOneWidget);
    expect(find.byIcon(Icons.arrow_upward), findsOneWidget);

    await tester.tap(find.byIcon(CupertinoIcons.xmark));
    await tester.pump();
    expect(discarded, 1);
    expect(sent, 0);
    expect(cancelled, 0);

    await tester.tap(find.byIcon(Icons.arrow_upward));
    await tester.pump();
    expect(sent, 1);
  });

  testWidgets('العدّاد بيتحسب من وقت البداية', (tester) async {
    await tester.pumpWidget(host(VoiceRecordingBar(
      startedAt: DateTime.now(),
      onDiscard: () {},
      onSend: () {},
      onCancel: () {},
    )));
    expect(find.text('00:00'), findsOneWidget);

    await tester.pumpWidget(host(VoiceRecordingBar(
      startedAt: DateTime.now().subtract(const Duration(seconds: 180)),
      onDiscard: () {},
      onSend: () {},
      onCancel: () {},
    )));
    expect(find.text('03:00'), findsOneWidget);
    // نقفل المؤقت عشان التست ما يفضلش شغال
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('السحب على الجنب بيلغي', (tester) async {
    var discarded = 0;
    var sent = 0;
    var cancelled = 0;
    await tester.pumpWidget(host(VoiceRecordingBar(
      startedAt: DateTime.now(),
      onDiscard: () => discarded++,
      onSend: () => sent++,
      onCancel: () => cancelled++,
    )));

    await tester.drag(find.byType(VoiceRecordingBar), const Offset(-140, 0));
    await tester.pump();
    expect(cancelled, 1);
    expect(sent, 0);
    expect(discarded, 0);
  });

  testWidgets('سحبة صغيرة مش بتلغي', (tester) async {
    var cancelled = 0;
    await tester.pumpWidget(host(VoiceRecordingBar(
      startedAt: DateTime.now(),
      onDiscard: () {},
      onSend: () {},
      onCancel: () => cancelled++,
    )));

    await tester.drag(find.byType(VoiceRecordingBar), const Offset(-20, 0));
    await tester.pump();
    expect(cancelled, 0);
    expect(find.text('سامعك...'), findsOneWidget);
  });
}
