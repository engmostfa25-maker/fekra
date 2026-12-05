import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fekra/widgets/splash_intro.dart';

void main() {
  testWidgets('splash plays and calls onDone', (tester) async {
    var done = false;
    await tester.pumpWidget(MaterialApp(home: SplashIntro(onDone: () => done = true)));
    await tester.pump(const Duration(milliseconds: 700));
    expect(done, false);
    await tester.pump(const Duration(milliseconds: 1500));
    expect(done, true);
    expect(tester.takeException(), isNull);
  });

  testWidgets('tap skips splash', (tester) async {
    var done = false;
    await tester.pumpWidget(MaterialApp(home: SplashIntro(onDone: () => done = true)));
    await tester.pump(const Duration(milliseconds: 100));
    await tester.tap(find.byType(SplashIntro));
    expect(done, true);
    await tester.pumpAndSettle();
  });
}
