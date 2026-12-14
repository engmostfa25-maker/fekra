// معاينة رِندَر للكبسولة الثابتة أعلى الشاشة، على مقاس Infinix Note 40 Pro
// (1080×2436 بكسل، dpr 3 = 360×812 منطقي، كاميرا بنش هول في النص).
import 'dart:io';

import 'package:fekra/features/ai_companion/widgets/brand_avatar.dart';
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

const _w = 360.0;
const _h = 812.0;
const _notchTop = 11.0;
const _notchHeight = 26.0;
const _notchWidth = 110.0;

/// خلفية شبه التطبيق (غامقة) عشان الكبسولة تبان زي ما هتبان على شاشته.
Widget _screen(Widget overlay) {
  return Directionality(
    textDirection: TextDirection.rtl,
    child: Material(
      color: Colors.black,
      child: Stack(
        children: [
          // محتوى وهمي: هيدر وشوية كروت، عشان نتأكد إن الكبسولة مش بتغطي حاجة.
          Container(
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [Color(0xFF10131A), Color(0xFF05070B)],
              ),
            ),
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
          // شريط الحالة الوهمي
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
          overlay,
        ],
      ),
    ),
  );
}

/// (أ) كبسولة سودا حوالين الكاميرا نفسها، والمارك على جنبها.
Widget _capsuleAroundCamera({required bool speaking}) {
  return Positioned(
    top: _notchTop,
    left: (_w - _notchWidth) / 2,
    child: AnimatedContainer(
      duration: const Duration(milliseconds: 200),
      width: _notchWidth,
      height: _notchHeight,
      padding: const EdgeInsets.symmetric(horizontal: 6),
      decoration: BoxDecoration(
        color: Colors.black,
        borderRadius: BorderRadius.circular(_notchHeight / 2),
        border: Border.all(color: Colors.white.withValues(alpha: 0.06)),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          BrandAvatar(size: 18),
          const SizedBox(width: 6),
          Container(
            width: 10,
            height: 10,
            decoration: BoxDecoration(
              color: const Color(0xFF0B0D10),
              shape: BoxShape.circle,
              border: Border.all(color: Colors.white.withValues(alpha: 0.12)),
            ),
          ),
          if (speaking) ...[
            const SizedBox(width: 6),
            _Pulse(color: BrandAvatar.brandBlue),
          ],
        ],
      ),
    ),
  );
}

/// (ب) شريط رفيع ثابت تحت شريط الحالة، المارك على الشمال، و«ميرا» وقت الكلام.
Widget _barUnderStatus({required bool speaking}) {
  return Positioned(
    top: 44,
    left: (_w - 200) / 2,
    child: AnimatedContainer(
      duration: const Duration(milliseconds: 200),
      width: speaking ? 200 : 44,
      height: 30,
      padding: EdgeInsets.symmetric(horizontal: speaking ? 8 : 0),
      decoration: BoxDecoration(
        color: const Color(0xFF14171E),
        borderRadius: BorderRadius.circular(15),
        border: Border.all(color: Colors.white.withValues(alpha: 0.04)),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          if (speaking) ...[
            _Pulse(color: BrandAvatar.brandBlue),
            const SizedBox(width: 6),
            const Text('ميرا',
                style: TextStyle(
                    fontFamily: 'Cairo',
                    color: Colors.white,
                    fontSize: 13,
                    fontWeight: FontWeight.w700)),
            const SizedBox(width: 8),
          ],
          BrandAvatar(size: 22),
        ],
      ),
    ),
  );
}

class _Pulse extends StatelessWidget {
  const _Pulse({required this.color});
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: List.generate(3, (i) {
        const heights = [6.0, 12.0, 8.0];
        return Container(
          margin: const EdgeInsets.symmetric(horizontal: 1.5),
          width: 2.5,
          height: heights[i],
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(2),
          ),
        );
      }),
    );
  }
}

void main() {
  setUpAll(() async {
    await _loadFonts();
  });

  Future<void> render(WidgetTester tester, String name, Widget overlay) async {
    tester.view.physicalSize = const Size(1080, 2436);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(_screen(overlay));
    await tester.pump(const Duration(milliseconds: 300));
    await expectLater(
      find.byType(Material).first,
      matchesGoldenFile('goldens/$name.png'),
    );
  }

  testWidgets('A كبسولة حوالين الكاميرا', (tester) async {
    await render(tester, 'notch_capsule_a', _capsuleAroundCamera(speaking: true));
  });

  testWidgets('B شريط رفيع تحت الحالة', (tester) async {
    await render(tester, 'notch_bar_b', _barUnderStatus(speaking: true));
  });

  testWidgets('B شريط ساكت', (tester) async {
    await render(tester, 'notch_bar_b_idle', _barUnderStatus(speaking: false));
  });
}
