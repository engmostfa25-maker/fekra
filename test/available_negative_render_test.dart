// صور معاينة للرصيد السالب — مش جزء من التطبيق.
import 'dart:io';
import 'dart:typed_data';

import 'package:fekra/core/theme/app_theme.dart';
import 'package:fekra/models/fekra_models.dart';
import 'package:fekra/providers/fekra_provider.dart';
import 'package:fekra/render/views_preview.dart';
import 'package:fekra/screens/dashboard.dart';
import 'package:fekra/screens/wallet.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';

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
    await _loadFont('Cairo', '/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf');
    await _loadFont('Roboto', '/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf');
    await _loadFont('Roboto', '/usr/share/fonts/truetype/noto/NotoSansArabic-Regular.ttf');
    await _loadFont('MaterialIcons',
        '/home/sandbox/sdk/flutter/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf');
    await _loadFont('CupertinoIcons',
        '/home/sandbox/.pub-cache/hosted/pub.dev/cupertino_icons-1.0.9/assets/CupertinoIcons.ttf');
    await _loadFont('packages/cupertino_icons/CupertinoIcons',
        '/home/sandbox/.pub-cache/hosted/pub.dev/cupertino_icons-1.0.9/assets/CupertinoIcons.ttf');
  });

  // الفلوس 12,000 والمحجوز في الحصالة 32,643 → المتاح -20,643
  final negative = FekraState(
    clock: () => DateTime(2026, 12, 9, 9),
    profile: previewProfile,
    settings: AppSettings(
        lastSyncTime: DateTime(2026, 12, 9, 9), nightlyCheckIn: false),
    vault: const EmergencyVaultConfig(),
    events: previewSampleEvents(DateTime.now()),
    goals: const [
      SavingsGoal(
        id: 'g1',
        title: 'لابتوب',
        targetAmount: 60000,
        savedAmount: 32643,
        planType: 'monthly',
        monthlyAllocation: 2000,
      ),
    ],
  );

  // بصمة البيلد بتتطبع في اللوج مش في الصورة: لما كانت بتترسم جوه الصورة،
  // الصورة كانت بتفشل مع كل بيلد جديد لمجرد إن الـsha اتغير، والفشل مكانش
  // بيعني أي حاجة عن الرصيد السالب نفسه.
  const buildSha = String.fromEnvironment('BUILD_SHA', defaultValue: 'unknown');
  // ignore: avoid_print
  print('golden render build sha: $buildSha');

  Widget wrap(Widget home) => ProviderScope(
        overrides: [fekraProvider.overrideWith((ref) => PreviewNotifier(negative))],
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: AppTheme.lightTheme,
          locale: const Locale('ar'),
          builder: (context, child) =>
              Directionality(textDirection: TextDirection.rtl, child: child!),
          home: Column(
            children: [
              Container(
                width: double.infinity,
                color: const Color(0xFF111111),
                padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 8),
                child: Text(
                  'BUILD',
                  textDirection: TextDirection.ltr,
                  style: const TextStyle(
                      color: Color(0xFF33FF99), fontSize: 11, fontFamily: 'Roboto'),
                ),
              ),
              Expanded(child: home),
            ],
          ),
        ),
      );

  testWidgets('dashboard negative available', (tester) async {
    tester.view.physicalSize = const Size(780, 1688);
    tester.view.devicePixelRatio = 2.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(wrap(const DashboardScreen()));
    await tester.pump(const Duration(milliseconds: 600));
    await expectLater(
        find.byType(DashboardScreen), matchesGoldenFile('goldens/neg_dashboard.png'));
  });

  testWidgets('wallet negative available', (tester) async {
    tester.view.physicalSize = const Size(780, 1688);
    tester.view.devicePixelRatio = 2.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(wrap(const WalletScreen()));
    await tester.pump(const Duration(milliseconds: 600));
    await expectLater(
        find.byType(WalletScreen), matchesGoldenFile('goldens/neg_wallet.png'));
  });
}
