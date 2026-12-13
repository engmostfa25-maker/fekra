// صورة للمعاينة: زرارين «أثبت» و«إلغاء» تحت سؤال تأكيد من ميرا.
import 'dart:io';

import 'package:fekra/core/theme/app_theme.dart';
import 'package:fekra/features/ai_router/widgets/confirm_actions.dart';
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

Widget _bubble(String text) => Container(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(text,
              style: const TextStyle(
                  fontFamily: 'Cairo', fontSize: 14, height: 1.6, color: AppTheme.lightOnSurface)),
          ConfirmActions(onConfirm: () {}, onCancel: () {}),
        ],
      ),
    );

void main() {
  setUpAll(() async {
    await _loadFont('Cairo', '/usr/share/fonts/truetype/noto/NotoSansArabic-Regular.ttf');
    await _loadFont('Cairo', '/usr/share/fonts/truetype/noto/NotoSansArabic-Bold.ttf');
  });

  testWidgets('buttons under a confirm question', (tester) async {
    tester.view.physicalSize = const Size(1080, 1200);
    tester.view.devicePixelRatio = 2.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(
      theme: ThemeData(useMaterial3: true, fontFamily: 'Cairo'),
      builder: (context, child) => Directionality(textDirection: TextDirection.rtl, child: child!),
      home: Scaffold(
        backgroundColor: AppTheme.lightScaffold,
        body: Align(
          alignment: Alignment.bottomCenter,
          child: SafeArea(
            child: Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _bubble('تمام يا مصطفي، جهزت تسجيل 5000 جنيه. أثبتها؟'),
                  _bubble('فهمتها سلفة لمحمد نزار بمبلغ 500 جنيه. أثبتها؟'),
                ],
              ),
            ),
          ),
        ),
      ),
    ));
    await tester.pumpAndSettle();
    await expectLater(find.byType(SafeArea).last,
        matchesGoldenFile('goldens/confirm_actions.png'));
  });
}
