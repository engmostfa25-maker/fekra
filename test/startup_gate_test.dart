import 'package:fekra/features/auth/presentation/startup_gate_view.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

Widget _app(Widget child) => MaterialApp(
      home: Directionality(textDirection: TextDirection.rtl, child: child),
    );

void main() {
  testWidgets('شاشة التحميل: بتقول إننا بنجهز الحساب، ومفيش زرار جرب تاني', (t) async {
    await t.pumpWidget(_app(const StartupGateView(phase: StartupPhase.loading)));
    await t.pump();

    expect(find.text('بنجهز حسابك…'), findsOneWidget);
    expect(find.text('جرب تاني'), findsNothing);
    // مفيش أي رقم أو شاشة تطبيق ورا البوابة.
    final texts = t.widgetList<Text>(find.byType(Text)).map((w) => w.data ?? '').join(' ');
    expect(RegExp(r'\d').hasMatch(texts), isFalse);
  });

  testWidgets('شاشة الفشل: شرح واضح وزرار جرب تاني بينادي على إعادة المحاولة', (t) async {
    var taps = 0;
    await t.pumpWidget(_app(StartupGateView(
      phase: StartupPhase.failed,
      onRetry: () => taps++,
    )));
    await t.pump();

    expect(find.text('مش قادرين نفتح حسابك دلوقتي'), findsOneWidget);
    expect(find.textContaining('بياناتك على حسابك زي ما هي'), findsOneWidget);
    await t.tap(find.text('جرب تاني'));
    await t.pump();
    expect(taps, 1);
  });

  testWidgets('وأثناء إعادة المحاولة الزرار بيتقفل ومش بينادي تاني', (t) async {
    var taps = 0;
    await t.pumpWidget(_app(StartupGateView(
      phase: StartupPhase.failed,
      retrying: true,
      onRetry: () => taps++,
    )));
    await t.pump();

    expect(find.text('جرب تاني'), findsNothing);
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    expect(taps, 0);
  });
}
