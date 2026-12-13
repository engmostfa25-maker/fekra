// شريط ميرا العائم: نفس أبعاد شريط التنقل، وآخر فقاعة باينة فوقه.
import 'dart:io';
import 'dart:ui' as ui;

import 'package:fekra/core/theme/app_theme.dart';
import 'package:fekra/features/ai_companion/widgets/companion_composer.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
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

Widget _bubble(String text, {bool assistant = true}) => Align(
      alignment: assistant ? Alignment.centerLeft : Alignment.centerRight,
      child: Container(
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        constraints: const BoxConstraints(maxWidth: 280),
        decoration: BoxDecoration(
          color: assistant ? const Color(0xFFF0F0F3) : const Color(0xFF007AFF),
          borderRadius: const BorderRadiusDirectional.only(
            topStart: Radius.circular(20),
            topEnd: Radius.circular(20),
            bottomStart: Radius.circular(6),
            bottomEnd: Radius.circular(20),
          ),
        ),
        child: Text(text,
            style: TextStyle(
                fontFamily: 'Cairo',
                fontSize: 14,
                color: assistant ? const Color(0xFF111114) : Colors.white)),
      ),
    );

void main() {
  setUpAll(() async {
    await _loadFont(
        'Cairo', '/usr/share/fonts/truetype/noto/NotoSansArabic-Regular.ttf');
    await _loadFont(
        'Cairo', '/usr/share/fonts/truetype/noto/NotoSansArabic-Bold.ttf');
  });

  Future<void> shoot(WidgetTester tester, String name, {double keyboard = 0}) async {
    tester.view.physicalSize = const Size(390 * 3, 844 * 3);
    tester.view.devicePixelRatio = 3.0;
    if (keyboard > 0) {
      tester.view.viewInsets = FakeViewPadding(bottom: keyboard * 3);
    }
    addTearDown(tester.view.reset);
    final scroll = ScrollController();
    final chat = Column(
      children: [
        Expanded(
          child: ListView(
            controller: scroll,
            padding: const EdgeInsets.fromLTRB(14, 14, 14, 14),
            children: [
              _bubble('أهلاً يا مصطفي، عامل إيه النهاردة؟'),
              _bubble('الحمد لله، عايز أرتب يومي', assistant: false),
              _bubble('تمام. عندك دكتور أسنان بكرة الساعة ٦، '
                  'وفاضل على المراجعة ساعة. تحب أبدأ بالمراجعة؟'),
              _bubble('ابدأ بالمراجعة', assistant: false),
              _bubble('ماشي، ساعة مراجعة من ٨ لـ٩.'),
              _bubble('وحطلي مصاريف النهاردة', assistant: false),
              _bubble('سجلت ١٤٠ جنيه مواصلات و٢٥٠ أكل.'),
              _bubble('تمام، وفاضل إيه بكرة؟', assistant: false),
              _bubble('الدكتور الساعة ٦، وقبلها فاضي من ٢ لـ٥.'),
              _bubble('خلاص كده', assistant: false),
              _bubble('تحب أفكرك قبل الدكتور بنص ساعة؟'),
              _bubble('أيوه فكرني', assistant: false),
              _bubble('تمام، هنبهك ٥:٣٠.'),
              _bubble('وكمان عايز أعرف صرفت كام الشهر ده', assistant: false),
              _bubble('صرفت ٣٢٤٠ جنيه الشهر ده، أقل من الشهر اللي فات.'),
              _bubble('ماشي شكراً', assistant: false),
              _bubble('العفو. حاجة تانية النهاردة؟'),
            ],
          ),
        ),
        CompanionComposer(
          controller: TextEditingController(),
          busy: false,
          ready: true,
          isListening: false,
          recordStartedAt: null,
          caption: null,
          onSend: () {},
          onMicTap: () {},
          onStopAndSend: () {},
          onDiscard: () {},
        ),
      ],
    );
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.lightTheme,
      home: Scaffold(
        resizeToAvoidBottomInset: true,
        body: RepaintBoundary(key: const ValueKey('shot'), child: chat),
      ),
    ));
    await tester.pump(const Duration(milliseconds: 50));
    if (scroll.hasClients) {
      scroll.jumpTo(scroll.position.maxScrollExtent);
      await tester.pump(const Duration(milliseconds: 30));
    }
    await tester.runAsync(() async {
      final el = tester.element(find.byKey(const ValueKey('shot')));
      await precacheImage(const AssetImage('assets/brand/logo_head_white.png'), el);
    });
    await tester.pump(const Duration(milliseconds: 50));
    await tester.runAsync(() async {
      final boundary = tester.renderObject<RenderRepaintBoundary>(
          find.byKey(const ValueKey('shot')));
      final image = await boundary.toImage(pixelRatio: 3);
      final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
      File('/tmp/float_$name.png').writeAsBytesSync(bytes!.buffer.asUint8List());
    });
  }

  testWidgets('idle', (tester) async => shoot(tester, 'idle'));
  testWidgets('keyboard', (tester) async => shoot(tester, 'kb', keyboard: 300));
}
