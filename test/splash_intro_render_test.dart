// شاشة الإطلاق الجديدة: حبره هو، مضلّعات مسدودة، أبيض على كحلي.
// اللقطات دي هي المرجع البصري — لو الشكل اتغيّر لازم تتحدّث عن قصد.
import 'package:fekra/widgets/splash_intro.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  setUp(() {
    SplashIntro.fullPlayed = false; // النسخة الطويلة
  });

  Future<void> shoot(WidgetTester tester, int ms, String file) async {
    await tester.pumpWidget(MaterialApp(home: SplashIntro(onDone: () {})));
    // الحبر بيتحمّل لا متزامن من الأصول.
    await tester.runAsync(() async {
      await Future.delayed(const Duration(milliseconds: 300));
    });
    await tester.pump();
    await tester.pump(Duration(milliseconds: ms));
    await expectLater(find.byType(SplashIntro), matchesGoldenFile(file));
  }

  testWidgets('البداية: الشكل صغير', (tester) async {
    await shoot(tester, 200, 'goldens/intro_start.png');
  });

  testWidgets('اللوب واسع والإيد على الكرافة', (tester) async {
    await shoot(tester, 5000, 'goldens/intro_scribble.png');
  });

  testWidgets('الاستقرار: حلقتين والكرافة مفرودة', (tester) async {
    await shoot(tester, 9000, 'goldens/intro_settle.png');
  });
}
