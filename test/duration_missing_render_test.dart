// صورة معاينة بس: صف الميعاد والمدة مش محددة.
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fekra/features/ai_router/models/parsed_command_models.dart';
import 'package:fekra/features/ai_router/widgets/confirmation_bottom_sheet.dart';

Future<void> _loadFont(String family, String path) async {
  final file = File(path);
  if (!file.existsSync()) return;
  final bytes = file.readAsBytesSync();
  final loader = FontLoader(family)
    ..addFont(Future.value(ByteData.view(Uint8List.fromList(bytes).buffer)));
  await loader.load();
}

void main() {
  setUpAll(() async {
    await initializeDateFormatting('ar', null);
    await _loadFont('Cairo', '/usr/share/fonts/truetype/noto/NotoSansArabic-Regular.ttf');
    await _loadFont('Cairo', '/usr/share/fonts/truetype/noto/NotoSansArabic-Bold.ttf');
    await _loadFont('Roboto', '/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf');
  });

  testWidgets('duration missing row', (tester) async {
    tester.view.physicalSize = const Size(1080, 1500);
    tester.view.devicePixelRatio = 2.0;
    addTearDown(tester.view.reset);

    final response = ParsedCommandResponse(
      transcribedText: 'تسجيل ميعاد دكتور أسنان الساعة 12:05',
      events: [
        ParsedEventItem(
          title: 'موعد دكتور أسنان',
          category: 'appointment',
          startTime: DateTime(2026, 12, 9, 12, 5),
          durationMinutes: 0,
          durationNeedsConfirm: true,
        ),
      ],
      transactions: const [],
      debts: const [],
      commitments: const [],
      projects: const [],
    );

    await tester.pumpWidget(MaterialApp(
      theme: ThemeData(useMaterial3: true, fontFamily: 'Cairo'),
      home: Scaffold(
        backgroundColor: Colors.grey.shade200,
        body: Align(
          alignment: Alignment.bottomCenter,
          child: CategorizedConfirmationSheet(
            initialResponse: response,
            onConfirm: (_) {},
            onCancel: () {},
          ),
        ),
      ),
    ));
    await tester.pumpAndSettle();
    await expectLater(find.byType(CategorizedConfirmationSheet),
        matchesGoldenFile('goldens/duration_missing.png'));
  });
}
