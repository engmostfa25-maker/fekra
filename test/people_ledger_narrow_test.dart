// الشاشات الضيقة: الناس والإعدادات أول مرة. الاختبار ده بيمسك الفيض اللي
// المراجعة لقيته على ٣٢٠ و٣٩٠ بكسل، ومش بيقارن صورة — بيسأل: في خطأ رندر؟
import 'dart:io';
import 'dart:typed_data';

import 'package:fekra/core/theme/app_theme.dart';
import 'package:fekra/features/profile/widgets/profile_intro_sheet.dart';
import 'package:fekra/models/fekra_models.dart';
import 'package:fekra/providers/fekra_provider.dart';
import 'package:fekra/render/views_preview.dart';
import 'package:fekra/screens/people_ledger.dart';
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

// أسماء وأرقام طويلة عن قصد: دي اللي بتفيض على الشاشات الضيقة.
const _longName = 'عبد الرحمن محمد عبد الرحمن الششتاوي';
const _longTag = 'صاحب الشغل القديم في الشركة';

FekraState _stateWithPeople() => FekraState(
      profile: previewProfile,
      settings: AppSettings(lastSyncTime: DateTime(2026, 12, 9)),
      vault: const EmergencyVaultConfig(),
      people: const [
        PersonAccount(
          id: 'p1',
          name: _longName,
          phone: '01000000000',
          relationTag: _longTag,
          netBalance: 1234567,
          openingBalance: 20000,
        ),
        PersonAccount(
          id: 'p2',
          name: 'محمود منصور',
          phone: '01111111111',
          relationTag: 'صديق',
          netBalance: -987654,
          openingBalance: -350,
        ),
      ],
    );

Widget _wrap(Widget home, FekraState state) => ProviderScope(
      overrides: [fekraProvider.overrideWith((ref) => PreviewNotifier(state))],
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: AppTheme.lightTheme,
        locale: const Locale('ar'),
        builder: (context, child) =>
            Directionality(textDirection: TextDirection.rtl, child: child!),
        home: home,
      ),
    );

Future<void> _pumpAt(WidgetTester tester, Widget child, Size size) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(child);
  await tester.pump(const Duration(milliseconds: 400));
}

void main() {
  setUpAll(() async {
    await initializeDateFormatting('ar', null);
    await _loadFont('Cairo', '/usr/share/fonts/truetype/noto/NotoSansArabic-Regular.ttf');
    await _loadFont('Cairo', '/usr/share/fonts/truetype/noto/NotoSansArabic-Bold.ttf');
    await _loadFont('Roboto', '/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf');
    await _loadFont('MaterialIcons',
        '/home/sandbox/sdk/flutter/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf');
    await _loadFont('CupertinoIcons',
        '/home/sandbox/.pub-cache/hosted/pub.dev/cupertino_icons-1.0.9/assets/CupertinoIcons.ttf');
    await _loadFont('packages/cupertino_icons/CupertinoIcons',
        '/home/sandbox/.pub-cache/hosted/pub.dev/cupertino_icons-1.0.9/assets/CupertinoIcons.ttf');
  });

  for (final size in const [Size(320, 720), Size(390, 844)]) {
    testWidgets('دفتر الناس من غير فيض على ${size.width.toInt()} بكسل', (tester) async {
      await _pumpAt(tester, _wrap(const PeopleLedgerScreen(), _stateWithPeople()), size);
      expect(tester.takeException(), isNull,
          reason: 'في فيض أو خطأ رندر على ${size.width.toInt()} بكسل');
    });
  }

  testWidgets('شيت البروفايل أول مرة مع الكيبورد مابيفيضش على 390x844', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    // الكيبورد بياكل نص الشاشة، والشيت بيتفتح كـbottom sheet عادي زي التطبيق.
    tester.view.viewInsets = const FakeViewPadding(bottom: 320);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(_wrap(
      Builder(
        builder: (context) => Scaffold(
          body: Center(
            child: TextButton(
              onPressed: () => showModalBottomSheet<void>(
                context: context,
                builder: (_) => const ProfileIntroSheet(),
              ),
              child: const Text('افتح'),
            ),
          ),
        ),
      ),
      _stateWithPeople(),
    ));
    await tester.tap(find.text('افتح'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(tester.takeException(), isNull, reason: 'الشيت فايض والكيبورد مفتوح');
  });
}
