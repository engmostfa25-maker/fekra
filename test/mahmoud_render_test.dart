
// صور معاينة: كلام محمود الحقيقي بعد الإصلاح، من نفس المحلل اللي في التطبيق.
import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:fekra/database/app_database.dart';
import 'package:fekra/features/ai_router/services/command_execution_router.dart';
import 'package:fekra/features/ai_companion/services/offline_layer0.dart';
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

  Future<void> shot(WidgetTester tester, String said, String file) async {
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    final client = SupabaseClient('https://example.supabase.co', 'anon-key',
        authOptions: const AuthClientOptions(autoRefreshToken: false));
    final router = CommandExecutionRouter(supabase: client, db: db);
    final hit = offlineLayer0(said, <String, dynamic>{'first_name': 'Mahmoud'})!;
    final response = await router.parseInput(text: hit.actionText, localOnly: true);

    tester.view.physicalSize = const Size(1080, 1900);
    tester.view.devicePixelRatio = 2.0;
    addTearDown(tester.view.reset);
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
        matchesGoldenFile('goldens/$file'));
    client.dispose();
    await db.close();
  }

  testWidgets('turn1', (tester) async {
    await shot(tester, 'عندي حقنه الساعه 12:00 النهارده فكرني بيهم',
        'mahmoud_turn1_sheet.png');
  });

  testWidgets('turn4', (tester) async {
    await shot(tester, 'سجل لي النهارده حقنه الساعه 12:00 في شربين',
        'mahmoud_turn4_sheet.png');
  });
}
