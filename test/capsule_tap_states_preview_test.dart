// رِندَر لحالات تفاعل الدوسة الواحدة على الكبسولة (مقترح، لسه ما اتبناش):
// ١) بيسمع  ٢) بيفكر  ٣) ميرا بترد  ٤) سؤال تأكيد حفظ تحت الكبسولة.
// مقاس 1080×2436 ونوتش 118×34 في النص.
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:fekra/features/floating_avatar/widgets/mira_capsule.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

final String _outDir =
    Platform.environment['CAPSULE_RENDER_DIR'] ?? Directory.systemTemp.path;

const double _w = 1080;
const double _h = 2436;
const double _notchW = 118;
const double _capsuleW = _notchW + 2 * 30 * 3;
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

Widget _statusBar() => Positioned(
      top: 0,
      left: 0,
      right: 0,
      height: 80,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 18),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            const Text('9:41',
                style: TextStyle(
                    fontFamily: 'Roboto',
                    color: Colors.white,
                    fontSize: 26,
                    fontWeight: FontWeight.w700)),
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
                      color: Colors.white70),
                ),
              ),
            ]),
          ],
        ),
      ),
    );

Widget _bar(double w, double h) => Container(
      width: w,
      height: h,
      decoration: BoxDecoration(
          color: Colors.white70, borderRadius: BorderRadius.circular(3)),
    );

/// خلفية تطبيق تانية (شكل واتساب) عشان الحالات تبان فوق تطبيق مش فكرة.
Widget _otherApp() {
  return Container(
    color: const Color(0xFF0B141A),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          height: 150,
          color: const Color(0xFF1F2C34),
          padding: const EdgeInsets.fromLTRB(40, 96, 40, 0),
          child: const Text('واتساب',
              style: TextStyle(
                  fontFamily: 'Cairo', color: Colors.white, fontSize: 30)),
        ),
        const SizedBox(height: 40),
        for (final mine in [false, true, false, true, false])
          Align(
            alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
            child: Container(
              margin: const EdgeInsets.fromLTRB(30, 10, 30, 10),
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 18),
              constraints: const BoxConstraints(maxWidth: 620),
              decoration: BoxDecoration(
                color: mine ? const Color(0xFF005C4B) : const Color(0xFF202C33),
                borderRadius: BorderRadius.circular(24),
              ),
              child: Text(
                mine ? 'تمام، هبعتلك بعد شغل' : 'الاجتماع بكرة الساعة ١٠ الصبح',
                style: const TextStyle(
                    fontFamily: 'Cairo', color: Colors.white, fontSize: 26),
              ),
            ),
          ),
      ],
    ),
  );
}

Widget _screen({required Widget? capsule, Widget? below, bool otherApp = true}) {
  return Directionality(
    textDirection: TextDirection.rtl,
    child: Material(
      color: const Color(0xFF0E1118),
      child: Stack(
        children: [
          Positioned.fill(
            child: otherApp
                ? _otherApp()
                : DecoratedBox(
                    decoration: const BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [Color(0xFF141922), Color(0xFF080A0F)],
                      ),
                    ),
                  ),
          ),
          _statusBar(),
          Positioned(
            top: 0,
            left: (_w - _notchW) / 2,
            child: Container(
              width: _notchW,
              height: 34,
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
                  width: _capsuleW, height: _capsuleH, child: capsule),
            ),
          if (below != null)
            Positioned(
              top: _capsuleH + 14,
              left: (_w - 760) / 2,
              child: SizedBox(width: 760, child: below),
            ),
        ],
      ),
    ),
  );
}

/// حالة «بيفكر»: تلات نقط في جنب النشاط بدل الموجة.
Widget _thinkingCapsule() {
  return Stack(
    children: [
      MiraCapsule(active: false, cameraWidth: _notchW),
      Positioned(
        left: 22,
        top: 0,
        bottom: 0,
        child: Center(
          child: Row(
            children: [
              for (var i = 0; i < 3; i++)
                Container(
                  margin: const EdgeInsets.symmetric(horizontal: 5),
                  width: 11,
                  height: 11,
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: i == 1 ? 0.85 : 0.45),
                    shape: BoxShape.circle,
                  ),
                ),
            ],
          ),
        ),
      ),
    ],
  );
}

/// حالة «ميرا بترد»: موجات بيضا أطول في جنب النشاط.
Widget _speakingCapsule() {
  const bars = [26.0, 44.0, 34.0, 18.0];
  return Stack(
    children: [
      MiraCapsule(active: false, cameraWidth: _notchW),
      Positioned(
        left: 20,
        top: 0,
        bottom: 0,
        child: Center(
          child: Row(
            children: [
              for (final b in bars)
                Container(
                  margin: const EdgeInsets.symmetric(horizontal: 4),
                  width: 8,
                  height: b,
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.92),
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
            ],
          ),
        ),
      ),
    ],
  );
}

/// كارت التأكيد تحت الكبسولة.
Widget _confirmCard() {
  return Container(
    padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 24),
    decoration: BoxDecoration(
      color: const Color(0xFF1B1F29),
      borderRadius: BorderRadius.circular(28),
      border: Border.all(color: Colors.white.withValues(alpha: 0.10)),
      boxShadow: const [
        BoxShadow(color: Colors.black54, blurRadius: 28, offset: Offset(0, 12)),
      ],
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Text('أسجل مصروف ١٥٠ جنيه مواصلات؟',
            textAlign: TextAlign.right,
            style: TextStyle(
                fontFamily: 'Cairo',
                color: Colors.white,
                fontSize: 30,
                fontWeight: FontWeight.w700)),
        const SizedBox(height: 18),
        Row(
          children: [
            Expanded(
              child: Container(
                height: 76,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: const Color(0xFF007AFF),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: const Text('أيوه',
                    style: TextStyle(
                        fontFamily: 'Cairo',
                        color: Colors.white,
                        fontSize: 30,
                        fontWeight: FontWeight.w700)),
              ),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Container(
                height: 76,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.10),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: const Text('لأ',
                    style: TextStyle(
                        fontFamily: 'Cairo',
                        color: Colors.white,
                        fontSize: 30,
                        fontWeight: FontWeight.w700)),
              ),
            ),
          ],
        ),
      ],
    ),
  );
}

Future<void> _render(WidgetTester tester, String path, Widget screen) async {
  final key = GlobalKey();
  await tester.pumpWidget(RepaintBoundary(key: key, child: screen));
  await tester.pump(const Duration(milliseconds: 300));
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

  testWidgets('رِندَر حالات الدوسة الواحدة', (tester) async {
    final states = <String, Widget>{
      'tap_1_listening': _screen(
        otherApp: false,
        capsule: MiraCapsule(active: true, cameraWidth: _notchW),
      ),
      'tap_2_thinking': _screen(otherApp: false, capsule: _thinkingCapsule()),
      'tap_3_speaking': _screen(
        otherApp: false,
        capsule: _speakingCapsule(),
      ),
      'tap_4_confirm': _screen(
        capsule: MiraCapsule(active: false, cameraWidth: _notchW),
        below: _confirmCard(),
      ),
    };
    for (final e in states.entries) {
      await _render(tester, '$_outDir/capsule_${e.key}.png', e.value);
    }
    for (final k in states.keys) {
      expect(File('$_outDir/capsule_$k.png').existsSync(), isTrue);
    }
  });
}
