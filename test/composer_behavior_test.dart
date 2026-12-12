// شريط الكتابة: زر واحد بس على اليمين، وميرا وهي بتفكر مش بتقفل الشريط.
import 'package:fekra/core/theme/app_theme.dart';
import 'package:fekra/features/ai_companion/widgets/companion_composer.dart';
import 'package:flutter/material.dart';
import 'package:flutter/cupertino.dart' show CupertinoIcons;
import 'package:flutter_test/flutter_test.dart';

/// أسماء الأيقونات زي ما هي في الكود.
class CupertinoIconsShim {
  static const mic = CupertinoIcons.mic_fill;
  static const arrowUp = CupertinoIcons.arrow_up;
}

Widget _app({
  required TextEditingController controller,
  bool busy = false,
  required VoidCallback onSend,
  required VoidCallback onMic,
}) {
  return MaterialApp(
    theme: AppTheme.lightTheme,
    locale: const Locale('ar'),
    builder: (context, child) =>
        Directionality(textDirection: TextDirection.rtl, child: child!),
    home: Scaffold(
      body: Column(
        children: [
          const Spacer(),
          CompanionComposer(
            controller: controller,
            busy: busy,
            ready: true,
            isListening: false,
            recordStartedAt: null,
            caption: null,
            onSend: onSend,
            onMicTap: onMic,
            onStopAndSend: () {},
            onDiscard: () {},
          ),
        ],
      ),
    ),
  );
}

void main() {
  testWidgets('فاضي: مايك بس، ومفيش سهم إرسال', (tester) async {
    var sent = 0, mic = 0;
    await tester.pumpWidget(_app(
        controller: TextEditingController(),
        onSend: () => sent++,
        onMic: () => mic++));
    await tester.pump();
    expect(find.byTooltip('اتكلم مع ميرا'), findsOneWidget);
    expect(find.byIcon(CupertinoIconsShim.arrowUp), findsNothing);
    await tester.tap(find.byTooltip('اتكلم مع ميرا'));
    expect(mic, 1);
    expect(sent, 0);
  });

  testWidgets('فيه كلام: سهم إرسال واحد على اليمين', (tester) async {
    var sent = 0;
    await tester.pumpWidget(_app(
        controller: TextEditingController(text: 'فاضللي كام؟'),
        onSend: () => sent++,
        onMic: () {}));
    await tester.pump();
    expect(find.byIcon(CupertinoIconsShim.arrowUp), findsOneWidget);
    await tester.tap(find.byIcon(CupertinoIconsShim.arrowUp));
    expect(sent, 1);
  });

  testWidgets('ميرا بتفكر: الإرسال مقفول والمايك لسه شغال (كلام فوقها)',
      (tester) async {
    var sent = 0, mic = 0;
    await tester.pumpWidget(_app(
        controller: TextEditingController(text: 'طيب وإيهاب؟'),
        busy: true,
        onSend: () => sent++,
        onMic: () => mic++));
    await tester.pump();
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    expect(find.byIcon(CupertinoIconsShim.arrowUp), findsNothing);
    await tester.tap(find.byTooltip('ميرا بترد'));
    expect(sent, 0, reason: 'ضغطة زيادة وهي بترد مش بتبعت تاني');
    // المايك اللي في المربع نفسه (مش الزرار الدائري، اللي بقى عليه الشكل).
    await tester.tap(find.byIcon(CupertinoIconsShim.mic));
    expect(mic, 1, reason: 'المايك بيفضل شغال عشان تقدر تتكلم فوقها');
  });

  testWidgets('زر اللايف في أول الشريط بيفتح السماع من غير ما يخرج', (tester) async {
    var mic = 0, sent = 0;
    await tester.pumpWidget(_app(
        controller: TextEditingController(),
        onSend: () => sent++,
        onMic: () => mic++));
    await tester.pump();
    final live = find.byTooltip('اتكلم لايف');
    expect(live, findsOneWidget);
    // مراية المايك: أول الشريط، والشمال من دايرة المايك في العربي.
    final liveX = tester.getCenter(live).dx;
    final micX = tester.getCenter(find.byTooltip('اتكلم مع ميرا')).dx;
    expect(liveX, lessThan(micX));
    await tester.tap(live);
    expect(mic, 1);
    expect(sent, 0);
    // مفيش تنقّل: نفس الشريط لسه موجود.
    expect(find.byType(CompanionComposer), findsOneWidget);
  });
}
