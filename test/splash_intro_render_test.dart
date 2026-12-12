// شاشة الإطلاق: الشكل الجديد بالحبر الأبيض على الكحلي، مش المربع القديم.
// الحركة ستة فريمات بتتشغل مرة واحدة وبتقف على الوقفة.
import 'package:fekra/widgets/splash_intro.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

const _frames = <String>[
  'assets/brand/wave_1.png',
  'assets/brand/wave_2.png',
  'assets/brand/wave_3.png',
  'assets/brand/wave_4.png',
  'assets/brand/wave_5.png',
  'assets/brand/wave_6.png',
];

void main() {
  test('ترتيب الفريمات والمدد', () {
    // الفريم الأول ١٤٠، التاني ٢٠٠، والباقي ١٤٠ — المجموع ٩٠٠.
    expect(SplashIntro.frameAtForTest(0), 0);
    expect(SplashIntro.frameAtForTest(139), 0);
    expect(SplashIntro.frameAtForTest(140), 1);
    expect(SplashIntro.frameAtForTest(339), 1);
    expect(SplashIntro.frameAtForTest(340), 2);
    expect(SplashIntro.frameAtForTest(480), 3);
    expect(SplashIntro.frameAtForTest(620), 4);
    expect(SplashIntro.frameAtForTest(760), 5);
    expect(SplashIntro.frameAtForTest(900), 5);
    expect(SplashIntro.frameAtForTest(1999), 5);
    expect(SplashIntro.totalRunMsForTest, 900);
    expect(SplashIntro.frameCountForTest, 6);
  });

  Future<void> shoot(WidgetTester tester, int ms, String file) async {
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(body: SplashIntro(onDone: () {})),
    ));
    // خطوة للوقت المطلوب ثم نستنى الفريمات تتحمّل.
    await tester.pump(Duration(milliseconds: ms));
    await tester.runAsync(() async {
      final element = tester.element(find.byType(SplashIntro));
      for (final f in _frames) {
        await precacheImage(AssetImage(f), element);
      }
    });
    await tester.pump(const Duration(milliseconds: 16));
    await expectLater(find.byType(SplashIntro), matchesGoldenFile(file));
  }

  testWidgets('شاشة الإطلاق — الوقفة', (tester) async {
    await shoot(tester, 60, 'goldens/splash_intro_mid.png');
  });

  testWidgets('شاشة الإطلاق — الإيد مرفوعة', (tester) async {
    await shoot(tester, 300, 'goldens/splash_intro_wave.png');
  });

  testWidgets('شاشة الإطلاق قبل ما تخفى', (tester) async {
    await shoot(tester, 1600, 'goldens/splash_intro_end.png');
  });
}
