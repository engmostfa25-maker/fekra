// رِندَر الكبسولة بمقاس الجهاز الحقيقي: 1080×2436، dpr 3، نوتش 142×34 بكسل
// (= 47.3×11.3 dp)، والكبسولة 44dp ارتفاع.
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

const double _dpr = 3;
const double _logicalW = 360;
const double _logicalH = 812;
const double _capsuleW = 47.33 + 64; // نوتش + ٦٤dp
const double _capsuleH = 44;
const double _cameraW = 47.33;

Future<void> _loadFonts() async {
  Future<void> load(String family, String path) async {
    final f = File(path);
    if (!f.existsSync()) return;
    final l = FontLoader(family)
      ..addFont(Future.value(f.readAsBytesSync().buffer.asByteData()));
    await l.load();
  }

  await load('MaterialIcons',
      '${Platform.environment['HOME']}/sdk/flutter/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf');
  await load('Roboto', '/usr/share/fonts/truetype/noto/NotoSans-Regular.ttf');
  await load('Cairo', 'assets/fonts/NotoNaskhArabic-Regular.ttf');
}

Widget _screen({required Widget? capsule}) {
  return Directionality(
    textDirection: TextDirection.rtl,
    child: Material(
      color: const Color(0xFF0E1118),
      child: Stack(
        children: [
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
          // شريط حالة وهمي: ساعة يمين وأيقونات شمال
          const Positioned(
            top: 6,
            right: 20,
            child: Text('9:41',
                style: TextStyle(
                    fontFamily: 'Roboto',
                    color: Colors.white,
                    fontSize: 13,
                    fontWeight: FontWeight.w700)),
          ),
          Positioned(
            top: 8,
            left: 20,
            child: Row(children: [
              for (var i = 0; i < 3; i++)
                Container(
                  width: 12,
                  height: 8,
                  margin: const EdgeInsets.only(right: 5),
                  decoration: BoxDecoration(
                      color: Colors.white70,
                      borderRadius: BorderRadius.circular(2)),
                ),
            ]),
          ),
          if (capsule != null)
            Positioned(
              top: 0,
              left: (_logicalW - _capsuleW) / 2,
              child: SizedBox(
                  width: _capsuleW, height: _capsuleH, child: capsule),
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
  await tester.runAsync(() async {
    await Future<void>.delayed(const Duration(milliseconds: 400));
  });
  await tester.pump();
  final boundary =
      key.currentContext!.findRenderObject() as RenderRepaintBoundary;
  late Uint8List bytes;
  await tester.runAsync(() async {
    final image = await boundary.toImage(pixelRatio: _dpr);
    final data = await image.toByteData(format: ui.ImageByteFormat.png);
    bytes = data!.buffer.asUint8List();
  });
  File(path).writeAsBytesSync(bytes);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(_loadFonts);

  setUp(() {
    final view = TestWidgetsFlutterBinding.instance.platformDispatcher.views.first;
    view.physicalSize = const Size(_logicalW, _logicalH);
    view.devicePixelRatio = 1.0;
  });

  tearDown(() {
    final view = TestWidgetsFlutterBinding.instance.platformDispatcher.views.first;
    view.resetPhysicalSize();
    view.resetDevicePixelRatio();
  });

  testWidgets('كبسولة 44dp على مقاس الجهاز', (tester) async {
    await _render(tester, '$_outDir/capsule_v2_idle.png',
        _screen(capsule: MiraCapsule(active: false, cameraWidth: _cameraW)));
    await _render(tester, '$_outDir/capsule_v2_talking.png',
        _screen(capsule: MiraCapsule(active: true, cameraWidth: _cameraW)));
    for (final n in ['capsule_v2_idle', 'capsule_v2_talking']) {
      expect(File('$_outDir/$n.png').existsSync(), isTrue, reason: n);
    }
  });
}
