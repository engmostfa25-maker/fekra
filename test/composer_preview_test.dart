// صور للمعاينة فقط: شريط الكتابة في شات ميرا بحالاته (فاضي، بيكتب،
// ميرا بترد، بيسجل). بيتشغل لوحده من غير الشاشة كلها.
import 'dart:io';
import 'dart:typed_data';

import 'package:fekra/core/theme/app_theme.dart';
import 'package:fekra/features/ai_companion/widgets/companion_composer.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

Future<void> _loadFont(String family, String path) async {
  final file = File(path);
  if (!file.existsSync()) return;
  final bytes = file.readAsBytesSync();
  final loader = FontLoader(family)
    ..addFont(Future.value(ByteData.view(Uint8List.fromList(bytes).buffer)));
  await loader.load();
}

Widget _app({
  required TextEditingController controller,
  bool busy = false,
  bool ready = true,
  bool listening = false,
  String? caption,
}) {
  return MaterialApp(
    debugShowCheckedModeBanner: false,
    theme: AppTheme.lightTheme,
    locale: const Locale('ar'),
    builder: (context, child) =>
        Directionality(textDirection: TextDirection.rtl, child: child!),
    home: Scaffold(
      backgroundColor: const Color(0xFFF5F5F7),
      body: Column(
        children: [
          Expanded(
            child: Center(
              child: const Text('ده جسم الشات'),
            ),
          ),
          CompanionComposer(
            controller: controller,
            busy: busy,
            ready: ready,
            isListening: listening,
            recordStartedAt: listening ? DateTime(2026, 12, 10, 13, 1) : null,
            caption: caption,
            onSend: () {},
            onMicTap: () {},
            onStopAndSend: () {},
            onDiscard: () {},
          ),
        ],
      ),
    ),
  );
}

void main() {
  setUpAll(() async {
    await _loadFont(
        'Cairo', '/usr/share/fonts/truetype/noto/NotoSansArabic-Regular.ttf');
    await _loadFont(
        'Cairo', '/usr/share/fonts/truetype/noto/NotoSansArabic-Bold.ttf');
    await _loadFont('Cairo', '/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf');
    await _loadFont(
        'Roboto', '/usr/share/fonts/truetype/noto/NotoSansArabic-Regular.ttf');
    await _loadFont('CupertinoIcons',
        '/home/sandbox/.pub-cache/hosted/pub.dev/cupertino_icons-1.0.9/assets/CupertinoIcons.ttf');
    await _loadFont('packages/cupertino_icons/CupertinoIcons',
        '/home/sandbox/.pub-cache/hosted/pub.dev/cupertino_icons-1.0.9/assets/CupertinoIcons.ttf');
    await _loadFont('MaterialIcons',
        '/home/sandbox/sdk/flutter/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf');
  });

  Future<void> shoot(WidgetTester tester, Widget app, String name) async {
    tester.view.physicalSize = const Size(780, 900);
    tester.view.devicePixelRatio = 2.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(app);
    await tester.pump(const Duration(milliseconds: 400));
    expect(tester.takeException(), isNull);
    await expectLater(
        find.byType(CompanionComposer), matchesGoldenFile('goldens/$name.png'));
  }

  testWidgets('composer empty', (tester) async {
    await shoot(tester, _app(controller: TextEditingController()), 'composer_idle');
  });

  testWidgets('composer typing', (tester) async {
    await shoot(
        tester,
        _app(controller: TextEditingController(text: 'فاضللي كام النهارده؟')),
        'composer_typing');
  });

  testWidgets('composer while Mira answers', (tester) async {
    await shoot(
        tester,
        _app(
          controller: TextEditingController(text: 'طيب وإيهاب؟'),
          busy: true,
          caption: 'ميرا بترد عليك...',
        ),
        'composer_busy');
  });
}
