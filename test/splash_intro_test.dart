// شاشة الإطلاق: بتخلص لوحدها، وبتعدّي باللمس، وما بتعلّقش التطبيق لو الحبر
// ما اتحمّلش.
import 'package:fekra/widgets/splash_intro.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  setUp(() {
    SplashIntro.fullPlayed = true; // النسخة القصيرة في الاختبارات
  });

  testWidgets('النسخة القصيرة بتخلص لوحدها بعد ١.٩ ثانية', (tester) async {
    var done = false;
    await tester.pumpWidget(
        MaterialApp(home: SplashIntro(onDone: () => done = true)));
    await tester.runAsync(() async {
      await Future.delayed(const Duration(milliseconds: 300));
    });
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));
    expect(done, false);
    await tester.pump(const Duration(milliseconds: 1500));
    expect(done, true);
    expect(tester.takeException(), isNull);
  });

  testWidgets('اللمس بيعدّيها من أول فريم', (tester) async {
    var done = false;
    await tester.pumpWidget(
        MaterialApp(home: SplashIntro(onDone: () => done = true)));
    await tester.pump(const Duration(milliseconds: 100));
    await tester.tap(find.byType(SplashIntro));
    expect(done, true);
    await tester.pumpAndSettle();
  });

  test('النسخة الطويلة ١٠ ثواني والقصة ١.٩، ومن الكليب ٧.٩ لـ٩.٨', () {
    expect(SplashIntro.runMsFor(full: true), 10000);
    expect(SplashIntro.runMsFor(full: false), 1900);
    expect(SplashIntro.clipMsAt(0, full: false), 7900);
    expect(SplashIntro.clipMsAt(1, full: false), 9800);
    expect(SplashIntro.clipMsAt(0.5, full: true), 5000);
  });

  test('ضربة الكرافة: صفر قبل ٤.٤، أقصاها ٤.٦، وصفر عند ٥.٨', () {
    expect(SplashIntro.tiePull(4300), 0);
    expect(SplashIntro.tiePull(4600), 1);
    expect(SplashIntro.tiePull(5000), 1);
    expect(SplashIntro.tiePull(5800), 0);
    expect(SplashIntro.tiePull(6000), 0);
    final mid = SplashIntro.tiePull(5300);
    expect(mid, greaterThan(0));
    expect(mid, lessThan(1));
  });
}
