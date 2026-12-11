// صور للمعاينة: سطر التكرار في شيت الميعاد، وشيت اختيار التكرار.
import 'dart:io';

import 'package:fekra/features/agenda/edit_time_sheet.dart';
import 'package:fekra/features/agenda/recurrence.dart';
import 'package:fekra/features/agenda/repeat_sheet.dart';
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

void main() {
  setUpAll(() async {
    await _loadFont('Cairo',
        '/usr/share/fonts/truetype/noto/NotoSansArabic-Regular.ttf');
    await _loadFont('Cairo',
        '/usr/share/fonts/truetype/noto/NotoSansArabic-Bold.ttf');
    // الأيقونات: من غير الخطين دول بتطلع مربعات فاضية في الصورة.
    await _loadFont('MaterialIcons',
        '/home/sandbox/sdk/flutter/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf');
    // الأيقونات الكوبيرتينو بتتسجل باسم الباكدج مش باسم الخط.
    await _loadFont('packages/cupertino_icons/CupertinoIcons',
        '/home/sandbox/.pub-cache/hosted/pub.dev/cupertino_icons-1.0.9/assets/CupertinoIcons.ttf');
  });

  Future<void> shot(WidgetTester tester, Widget child, String file) async {
    tester.view.physicalSize = const Size(1080, 1900);
    tester.view.devicePixelRatio = 2.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(
      theme: ThemeData(useMaterial3: true, fontFamily: 'Cairo'),
      home: Scaffold(
        backgroundColor: Colors.grey.shade200,
        body: Align(
          alignment: Alignment.bottomCenter,
          child: SafeArea(child: child),
        ),
      ),
    ));
    await tester.pumpAndSettle();
    await expectLater(find.byType(SafeArea).last, matchesGoldenFile('goldens/$file'));
  }

  testWidgets('repeat sheet from a plain appointment', (tester) async {
    await shot(
        tester,
        RepeatSheet(current: Recurrence.none, startsAt: _event.startTime),
        'repeat_sheet_plain.png');
  });

  testWidgets('repeat sheet on a daily series', (tester) async {
    await shot(
        tester,
        RepeatSheet(current: Recurrence.daily(), startsAt: _event.startTime),
        'repeat_sheet_daily.png');
  });

  testWidgets('edit sheet with the repeat row', (tester) async {
    await shot(
        tester,
        EditTimeSheet(
          event: _event,
          repeats: false,
          initialRule: Recurrence.none,
          onSetRepeat: (_) {},
        ),
        'edit_sheet_repeat_row.png');
  });
}
