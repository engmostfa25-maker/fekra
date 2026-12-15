// رِندَر حقيقي للكبسولة اللي هتتبني (نفس الويدجت MiraCapsule) على مقاس
// Infinix Note 40 Pro: 1080×2436 بكسل، dpr 3 = 360×812 منطقي.
import 'dart:io';

import 'package:fekra/features/floating_avatar/widgets/mira_capsule.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

Future<void> _loadFonts() async {
  Future<void> load(String family, List<String> paths) async {
    final loader = FontLoader(family);
    for (final p in paths) {
      final f = File(p);
      if (f.existsSync()) {
        loader.addFont(Future.value(f.readAsBytesSync().buffer.asByteData()));
      }
    }
    await loader.load();
  }

  await load('Roboto', [
    '/usr/share/fonts/truetype/noto/NotoSans-Regular.ttf',
    '/usr/share/fonts/truetype/noto/NotoSans-Bold.ttf',
  ]);
  await load('Cairo', [
    '/usr/share/fonts/truetype/noto/NotoKufiArabic-Regular.ttf',
    '/usr/share/fonts/truetype/noto/NotoKufiArabic-Bold.ttf',
  ]);
}

Widget _screen({required bool active, required double top}) {
  return Directionality(
    textDirection: TextDirection.rtl,
    child: Material(
      color: Colors.black,
      child: Stack(
        children: [
          Container(
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [Color(0xFF10131A), Color(0xFF05070B)],
              ),
            ),
          ),
          const Positioned(
            top: 4,
            right: 18,
            child: Text('9:41',
                style: TextStyle(
                    fontFamily: 'Roboto',
                    color: Colors.white,
                    fontSize: 13,
                    fontWeight: FontWeight.w700)),
          ),
          Positioned(
            top: 96,
            right: 16,
            left: 16,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text('مساء الخير، مصطفى',
                    style: TextStyle(
                        fontFamily: 'Cairo',
                        color: Colors.white,
                        fontSize: 20,
                        fontWeight: FontWeight.w700)),
                const SizedBox(height: 6),
                const Text('فاضل معاك 3400 جنيه لحد القبض',
                    style: TextStyle(
                        fontFamily: 'Cairo',
                        color: Color(0xFF9AA4B2),
                        fontSize: 13)),
                const SizedBox(height: 18),
                for (var i = 0; i < 3; i++)
                  Container(
                    margin: const EdgeInsets.only(bottom: 12),
                    height: 74,
                    decoration: BoxDecoration(
                      color: const Color(0xFF161A22),
                      borderRadius: BorderRadius.circular(18),
                    ),
                  ),
              ],
            ),
          ),
          // الكبسولة في نفس مكانها الحقيقي: فوق الشاشة في النص.
          // مقاس النوتش الحقيقي على شاشته: النافذة بتتعمل بعرض النوتش +
          // جناب، وارتفاع النوتش. هنا 66×26 منطقي (198×78 بكسل على dpr 3).
          Positioned(
            top: top,
            left: 0,
            right: 0,
            child: Center(
              child: SizedBox(
                width: 66,
                height: 26,
                child: MiraCapsule(active: active),
              ),
            ),
          ),
        ],
      ),
    ),
  );
}

void main() {
  setUpAll(_loadFonts);

  Future<void> render(WidgetTester tester, String name,
      {required bool active, required double top}) async {
    tester.view.physicalSize = const Size(1080, 2436);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(_screen(active: active, top: top));
    // المارك صورة، فلازم تتحمّل قبل التصوير وإلا أول رِندَر بيطلع من غيره.
    await tester.runAsync(() async {
      await precacheImage(
        const AssetImage('assets/brand/logo_head_white.png'),
        tester.element(find.byType(Material).first),
      );
    });
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pump(const Duration(milliseconds: 300));
    await expectLater(
      find.byType(Material).first,
      matchesGoldenFile('goldens/$name.png'),
    );
  }

  testWidgets('كبسولة (أ) من أول الشاشة وقت الكلام', (tester) async {
    await render(tester, 'mira_capsule_talking', active: true, top: 0);
  });

  testWidgets('كبسولة (أ) ساكتة', (tester) async {
    await render(tester, 'mira_capsule_idle', active: false, top: 0);
  });

  testWidgets('النسخة الملزوقة تحت شريط الحالة', (tester) async {
    await render(tester, 'mira_capsule_below_bar', active: true, top: 24);
  });
}
