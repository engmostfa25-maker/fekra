// صورة شاشة الذهب والدولار.
import 'dart:io';
import 'dart:typed_data';

import 'package:fekra/core/theme/app_theme.dart';
import 'package:fekra/features/prices/prices_api.dart';
import 'package:fekra/features/prices/prices_models.dart';
import 'package:fekra/features/prices/prices_screen.dart';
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

class _FakeApi implements PricesApi {
  _FakeApi(this.snapshot);
  final PriceSnapshot? snapshot;
  int calls = 0;

  @override
  Future<PriceSnapshot?> latest() async {
    calls++;
    return snapshot;
  }
}

PriceSnapshot _snapshot() => PriceSnapshot(
      day: DateTime(2026, 12, 14),
      goldUsdOz: 3679.87,
      usdEgp: 54.0918,
      gram24: 6399.64,
      gram21: 5599.68,
      gram18: 4799.73,
      fetchedAt: DateTime(2026, 12, 14, 8, 10),
    );

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    await _loadFont('Cairo', '/usr/share/fonts/truetype/noto/NotoSansArabic-Regular.ttf');
    await _loadFont('Cairo', '/usr/share/fonts/truetype/noto/NotoSansArabic-Bold.ttf');
    await _loadFont('Roboto', '/usr/share/fonts/truetype/noto/NotoSans-Regular.ttf');
    await _loadFont('Roboto', '/usr/share/fonts/truetype/noto/NotoSans-Bold.ttf');
    await _loadFont('MaterialIcons',
        '/home/sandbox/sdk/flutter/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf');
  });

  Future<void> pump(WidgetTester tester, PricesApi api) async {
    tester.view.physicalSize = const Size(780, 1688);
    tester.view.devicePixelRatio = 2.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: AppTheme.lightTheme,
      locale: const Locale('ar'),
      builder: (context, child) =>
          Directionality(textDirection: TextDirection.rtl, child: child!),
      home: PricesScreen(api: api),
    ));
    await tester.pumpAndSettle();
  }

  test('الفاصلة في الآلاف', () {
    expect(PriceSnapshot.thousands(6399.64), '6,400');
    expect(PriceSnapshot.thousands(4799.73), '4,800');
    expect(PriceSnapshot.thousands(3679.87), '3,680');
    expect(PriceSnapshot.thousands(950), '950');
  });

  testWidgets('بيعرض العيارات والدولار', (tester) async {
    await pump(tester, _FakeApi(_snapshot()));
    expect(find.text('6,400'), findsOneWidget);
    expect(find.text('5,600'), findsOneWidget);
    expect(find.text('4,800'), findsOneWidget);
    expect(find.text('54.09 جنيه'), findsOneWidget);
  });

  testWidgets('لما مفيش أسعار بيقول كده', (tester) async {
    await pump(tester, _FakeApi(null));
    expect(find.textContaining('لسه مفيش أسعار'), findsOneWidget);
  });

  testWidgets('صورة شاشة الذهب والدولار', (tester) async {
    await pump(tester, _FakeApi(_snapshot()));
    await expectLater(
        find.byType(PricesScreen), matchesGoldenFile('goldens/prices.png'));
  });
}
