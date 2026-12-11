// صور للمعاينة: شيبس التثبيت تحت الاقتراح، وبعد «تعديل»، وبعد التثبيت.
import 'dart:io';

import 'package:fekra/core/theme/app_theme.dart';
import 'package:fekra/features/agenda/edit_time_sheet.dart';
import 'package:fekra/features/ai_router/widgets/confirm_chips.dart';
import 'package:fekra/models/fekra_models.dart';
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

final _event = FekraEvent(
  id: 'e1',
  title: 'دكتور أسنان',
  type: EventType.medical,
  startTime: DateTime(2026, 12, 12, 18),
  endTime: DateTime(2026, 12, 12, 19),
);

Widget _bubble({required String text, Widget? footer}) {
  return Container(
    margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
    padding: const EdgeInsets.all(14),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(18),
      boxShadow: [
        BoxShadow(
          color: Colors.black.withValues(alpha: 0.05),
          blurRadius: 10,
          offset: const Offset(0, 4),
        ),
      ],
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          text,
          style: const TextStyle(
              fontFamily: 'Cairo', fontSize: 14, height: 1.6, color: AppTheme.lightOnSurface),
        ),
        if (footer != null) footer,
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
    await _loadFont('MaterialIcons',
        '/home/sandbox/sdk/flutter/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf');
  });

  Future<void> shot(WidgetTester tester, Widget child, String file,
      {Size size = const Size(1080, 1500)}) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 2.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(
      theme: ThemeData(
          useMaterial3: true,
          fontFamily: 'Cairo',
          fontFamilyFallback: const ['Roboto']),
      home: Scaffold(
        backgroundColor: AppTheme.lightScaffold,
        body: Align(
          alignment: Alignment.bottomCenter,
          child: SafeArea(
            child: Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: child,
            ),
          ),
        ),
      ),
    ));
    await tester.pumpAndSettle();
    await expectLater(
        find.byType(SafeArea).last, matchesGoldenFile('goldens/$file'));
  }

  testWidgets('proposal with chips', (tester) async {
    await shot(
        tester,
        _bubble(
          text:
              'عندي ميعاد مع دكتور أسنان بكرة الساعة 6، وصرفت 200 على الدوا.',
          footer: ConfirmChips(
            onConfirm: () {},
            onEdit: () {},
            onLater: () {},
          ),
        ),
        'chips_proposal.png');
  });

  testWidgets('edit sheet filled from the proposal', (tester) async {
    await shot(
        tester,
        Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _bubble(
              text: 'عندي ميعاد مع دكتور أسنان بكرة الساعة 6.',
              footer: ConfirmChips(
                onConfirm: () {},
                onEdit: () {},
                onLater: () {},
              ),
            ),
            EditTimeSheet(event: _event, repeats: false),
          ],
        ),
        'chips_edit_sheet.png',
        size: const Size(1080, 2400));
  });

  testWidgets('two items, two chip rows', (tester) async {
    await shot(
        tester,
        Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _bubble(
              text: 'عندي ميعاد مع دكتور أسنان بكرة الساعة 6.',
              footer: ConfirmChips(
                onConfirm: () {},
                onEdit: () {},
                onLater: () {},
              ),
            ),
            _bubble(
              text: 'وصرفت 200 على الدوا النهاردة.',
              footer: ConfirmChips(
                onConfirm: () {},
                onEdit: () {},
                onLater: () {},
              ),
            ),
          ],
        ),
        'chips_two_items.png');
  });

  testWidgets('after commit', (tester) async {
    await shot(
        tester,
        _bubble(
          text: 'ثبتّ ميعاد دكتور أسنان بكرة 6:00 م، ومصروف 200 ج.م على الدوا.',
          footer: ConfirmChips(
            onConfirm: () {},
            onEdit: () {},
            onLater: () {},
            resolved: true,
            resolvedLabel: 'اتثبت',
          ),
        ),
        'chips_committed.png');
  });
}
