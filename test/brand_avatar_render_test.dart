// صورة الشات بالشعار الجديد: نفس فقاعة المساعد ونفس الصورة الرمزية.
import 'dart:io';

import 'package:fekra/core/theme/app_theme.dart';
import 'package:fekra/features/ai_companion/widgets/brand_avatar.dart';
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

Widget _row({required String text, required bool assistant}) {
  final bubble = Container(
    constraints: const BoxConstraints(maxWidth: 280),
    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
    decoration: BoxDecoration(
      color: assistant ? AppTheme.lightSurfaceContainerHighest : null,
      gradient: assistant
          ? null
          : const LinearGradient(colors: [
              BrandAvatar.brandBlue,
              BrandAvatar.brandIndigo,
            ]),
      borderRadius: const BorderRadiusDirectional.only(
        topStart: Radius.circular(20),
        topEnd: Radius.circular(20),
        bottomStart: Radius.circular(6),
        bottomEnd: Radius.circular(20),
      ),
    ),
    child: Text(
      text,
      style: TextStyle(
          fontFamily: 'Cairo',
          fontSize: 15,
          height: 1.5,
          color: assistant ? AppTheme.lightOnSurface : Colors.white),
    ),
  );
  return Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: Row(
      mainAxisAlignment:
          assistant ? MainAxisAlignment.start : MainAxisAlignment.end,
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        if (assistant) ...[const BrandAvatar(size: 28), const SizedBox(width: 8)],
        bubble,
      ],
    ),
  );
}

void main() {
  setUpAll(() async {
    await _loadFont(
        'Cairo', '/usr/share/fonts/truetype/noto/NotoSansArabic-Regular.ttf');
    await _loadFont(
        'Cairo', '/usr/share/fonts/truetype/noto/NotoSansArabic-Bold.ttf');
  });

  testWidgets('avatar variants at 28dp', (tester) async {
    tester.view.physicalSize = const Size(1080, 700);
    tester.view.devicePixelRatio = 2.0;
    addTearDown(tester.view.reset);
    Widget tile(String asset) => Container(
          width: 28,
          height: 28,
          decoration: BoxDecoration(
            gradient: const LinearGradient(colors: [
              BrandAvatar.brandBlue,
              BrandAvatar.brandIndigo,
            ]),
            borderRadius: BorderRadius.circular(9),
          ),
          child: Padding(
            padding: const EdgeInsets.all(4),
            child: Image.asset(asset, fit: BoxFit.contain),
          ),
        );
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.lightTheme,
      home: Scaffold(
        backgroundColor: Colors.white,
        body: Center(
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            tile('assets/brand/logo_white.png'),
            const SizedBox(width: 24),
            tile('assets/brand/logo_head_white.png'),
            const SizedBox(width: 24),
            const BrandAvatar(size: 28),
            const SizedBox(width: 24),
            const BrandAvatar(size: 64),
          ]),
        ),
      ),
    ));
    await tester.pumpAndSettle();
    // الصور بتتحمّل بشكل غير متزامن: لازم نستناها تتحمّل قبل الصورة.
    await tester.runAsync(() async {
      for (final a in const [
        'assets/brand/logo_white.png',
        'assets/brand/logo_head_white.png',
      ]) {
        await precacheImage(AssetImage(a), tester.element(find.byType(Scaffold)));
      }
    });
    await tester.pumpAndSettle();
    await expectLater(find.byType(Center).last,
        matchesGoldenFile('goldens/avatar_variants.png'));
  });

  testWidgets('chat with the new avatar', (tester) async {
    tester.view.physicalSize = const Size(1080, 1400);
    tester.view.devicePixelRatio = 2.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.lightTheme,
      home: Scaffold(
        backgroundColor: AppTheme.lightScaffold,
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                _row(text: 'عندي ميعاد مع دكتور أسنان بكرة الساعة 6.', assistant: true),
                _row(text: 'تمام، سجله', assistant: false),
                _row(
                    text:
                        'سجلت ميعاد واحد «دكتور أسنان» — قلت نفس الحاجة مرتين.',
                    assistant: true),
              ],
            ),
          ),
        ),
      ),
    ));
    await tester.pumpAndSettle();
    // الصور بتتحمّل بشكل غير متزامن: لازم نستناها تتحمّل قبل الصورة.
    await tester.runAsync(() async {
      for (final a in const [
        'assets/brand/logo_white.png',
        'assets/brand/logo_head_white.png',
      ]) {
        await precacheImage(AssetImage(a), tester.element(find.byType(Scaffold)));
      }
    });
    await tester.pumpAndSettle();
    await expectLater(find.byType(SafeArea).last,
        matchesGoldenFile('goldens/chat_brand_avatar.png'));
  });
}
