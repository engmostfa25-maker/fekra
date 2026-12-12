// شاشة الإطلاق: الشكل الجديد بالحبر الأبيض على الكحلي، مش المربع القديم.
import 'package:fekra/widgets/splash_intro.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  Future<void> shoot(WidgetTester tester, double at, String file) async {
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(body: SplashIntro(onDone: () {})),
    ));
    // خطوة للوقت المطلوب ثم نستنى صورة الأصل تتحمّل.
    final step = Duration(milliseconds: (2000 * at).round());
    await tester.pump(step);
    await tester.runAsync(() async {
      final element = tester.element(find.byType(SplashIntro));
      await precacheImage(
          const AssetImage('assets/brand/logo_white.png'), element);
    });
    await tester.pump(const Duration(milliseconds: 16));
    await expectLater(find.byType(SplashIntro), matchesGoldenFile(file));
  }

  testWidgets('شاشة الإطلاق في النص', (tester) async {
    await shoot(tester, 0.45, 'goldens/splash_intro_mid.png');
  });

  testWidgets('شاشة الإطلاق قبل ما تخفى', (tester) async {
    await shoot(tester, 0.80, 'goldens/splash_intro_end.png');
  });
}
