// رِندَر للكبسولة الأعرض على مقاس Infinix Note 40 Pro: 1080×2436 بكسل،
// نوتش 118×34 في النص. بيطلع تلات صور: ساكتة، بتتكلم، ومخفية.
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:fekra/features/floating_avatar/widgets/mira_capsule.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

// مكان الصور: افتراضيًا مجلد مؤقت، وبيتغيّر بمتغير البيئة CAPSULE_RENDER_DIR.
final String _outDir =
    Platform.environment['CAPSULE_RENDER_DIR'] ?? Directory.systemTemp.path;

const double _w = 1080;
const double _h = 2436;
const double _notchW = 118;
const double _notchH = 34;
const double _capsuleW = _notchW + 2 * 30 * 3; // ٣٠dp جنب على dpr 3
const double _capsuleH = 72;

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
    'assets/fonts/NotoNaskhArabic-Regular.ttf',
    'assets/fonts/NotoNaskhArabic-Bold.ttf',
  ]);
}

Widget _statusBar() {
  return Positioned(
    top: 0,
    left: 0,
    right: 0,
    height: 80,
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 18),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          // أيقونات على الشمال: واي فاي وشبكة وبطارية
          Row(children: [
            _bar(26, 14),
            const SizedBox(width: 10),
            _bar(20, 14),
            const SizedBox(width: 10),
            Container(
              width: 34,
              height: 16,
              decoration: BoxDecoration(
                border: Border.all(color: Colors.white70, width: 2),
                borderRadius: BorderRadius.circular(4),
              ),
              child: Align(
                alignment: Alignment.centerLeft,
                child: Container(
                  margin: const EdgeInsets.all(2),
                  width: 20,
                  color: Colors.white70,
                ),
              ),
            ),
          ]),
          // الساعة على اليمين
          const Text('9:41',
              style: TextStyle(
                  fontFamily: 'Roboto',
                  color: Colors.white,
                  fontSize: 26,
                  fontWeight: FontWeight.w700)),
        ],
      ),
    ),
  );
}

Widget _bar(double w, double h) => Container(
      width: w,
      height: h,
      decoration: BoxDecoration(
        color: Colors.white70,
        borderRadius: BorderRadius.circular(3),
      ),
    );

Widget _screen({required Widget? capsule}) {
  return Directionality(
    textDirection: TextDirection.rtl,
    child: Material(
      color: const Color(0xFF0E1118),
      child: Stack(
        children: [
          // محتوى التطبيق تحت الكبسولة
          Positioned.fill(
            child: DecoratedBox(
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [Color(0xFF141922), Color(0xFF080A0F)],
                ),
              ),
            ),
          ),
          Positioned(
            top: 160,
            right: 40,
            left: 40,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text('مساء الخير، مصطفى',
                    style: const TextStyle(
                        fontFamily: 'Cairo',
                        color: Colors.white,
                        fontSize: 40,
                        fontWeight: FontWeight.w700)),
                const SizedBox(height: 14),
                const Text('فاضل معاك 3400 جنيه لحد القبض',
                    style: const TextStyle(
                        fontFamily: 'Cairo',
                        color: Color(0xFF9AA4B2),
                        fontSize: 26)),
                const SizedBox(height: 36),
                for (var i = 0; i < 4; i++)
                  Container(
                    margin: const EdgeInsets.only(bottom: 24),
                    height: 150,
                    decoration: BoxDecoration(
                      color: const Color(0xFF181D27),
                      borderRadius: BorderRadius.circular(32),
                    ),
                  ),
              ],
            ),
          ),
          _statusBar(),
          // النوتش الفيزيائي: مكان الكاميرا. بنرسمه غامق جدًا عشان يبان
          // إن ده الجزء اللي مش بيتأثر بالكبسولة.
          Positioned(
            top: 0,
            left: (_w - _notchW) / 2,
            child: Container(
              width: _notchW,
              height: _notchH,
              decoration: const BoxDecoration(
                color: Color(0xFF05070B),
                borderRadius: BorderRadius.vertical(bottom: Radius.circular(16)),
              ),
            ),
          ),
          if (capsule != null)
            Positioned(
              top: 0,
              left: (_w - _capsuleW) / 2,
              child: SizedBox(
                width: _capsuleW,
                height: _capsuleH,
                child: capsule,
              ),
            ),
        ],
      ),
    ),
  );
}

Future<void> _render(WidgetTester tester, String path, Widget screen) async {
  final key = GlobalKey();
  await tester.pumpWidget(RepaintBoundary(key: key, child: screen));
  await tester.pump(const Duration(milliseconds: 300));
  // الأفاتار صورة من الأصول، فبنستنى التحميل الحقيقي قبل الرِندَر.
  await tester.runAsync(() async {
    await Future<void>.delayed(const Duration(milliseconds: 400));
  });
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 100));
  final boundary =
      key.currentContext!.findRenderObject() as RenderRepaintBoundary;
  late Uint8List bytes;
  await tester.runAsync(() async {
    final image = await boundary.toImage(pixelRatio: 1.0);
    final data = await image.toByteData(format: ui.ImageByteFormat.png);
    bytes = data!.buffer.asUint8List();
  });
  File(path).writeAsBytesSync(bytes);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    await _loadFonts();
  });

  setUp(() {
    final view = TestWidgetsFlutterBinding.instance.platformDispatcher.views.first;
    view.physicalSize = const Size(_w, _h);
    view.devicePixelRatio = 1.0;
  });

  tearDown(() {
    final view = TestWidgetsFlutterBinding.instance.platformDispatcher.views.first;
    view.resetPhysicalSize();
    view.resetDevicePixelRatio();
  });

  testWidgets('رِندَر الكبسولة الأعرض: ساكتة / بتتكلم / مخفية', (tester) async {
    await _render(
      tester,
      '$_outDir/capsule_wider_1080_idle.png',
      _screen(capsule: MiraCapsule(active: false, cameraWidth: _notchW)),
    );
    await _render(
      tester,
      '$_outDir/capsule_wider_1080_talking.png',
      _screen(capsule: MiraCapsule(active: true, cameraWidth: _notchW)),
    );
    await _render(
      tester,
      '$_outDir/capsule_wider_1080_hidden.png',
      _screen(capsule: null),
    );
    for (final f in [
      '$_outDir/capsule_wider_1080_idle.png',
      '$_outDir/capsule_wider_1080_talking.png',
      '$_outDir/capsule_wider_1080_hidden.png',
    ]) {
      expect(File(f).existsSync(), isTrue, reason: f);
      expect(File(f).lengthSync(), greaterThan(1000), reason: f);
    }
  });
}
