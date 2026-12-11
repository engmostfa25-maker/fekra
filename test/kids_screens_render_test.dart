// صور للشاشات الحقيقية لقسم الأولاد، بمقاس موبايل 390×844 (مش جزء من التطبيق).
import 'dart:io';
import 'dart:typed_data';

import 'package:fekra/core/theme/app_theme.dart';
import 'package:fekra/features/kids/kid_screen.dart';
import 'package:fekra/features/kids/kids_screen.dart';
import 'package:fekra/models/fekra_models.dart';
import 'package:fekra/models/kids_models.dart';
import 'package:fekra/providers/fekra_provider.dart';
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

const _youssef = Kid(
  id: 'k-youssef',
  name: 'يوسف',
  age: 10,
  school: 'مدرسة النيل',
  allowanceAmount: 200,
);

const _maryam = Kid(
  id: 'k-maryam',
  name: 'مريم',
  age: 7,
  school: 'مدرسة النيل',
);

const _lessons = <KidLesson>[
  KidLesson(
      id: 'l1', kidId: 'k-youssef', subject: 'فيزياء', teacher: 'مستر أحمد',
      place: 'سنتر النور', day: 'السبت', hour: 16, amount: 300),
  KidLesson(
      id: 'l2', kidId: 'k-youssef', subject: 'كيمياء', teacher: 'مستر خالد',
      place: 'البيت', day: 'الأحد', hour: 18, amount: 100),
  KidLesson(
      id: 'l3', kidId: 'k-youssef', subject: 'رياضيات', teacher: 'مس مريم',
      place: 'أونلاين', day: 'الثلاثاء', hour: 17, minute: 30, amount: 250),
  KidLesson(
      id: 'l4', kidId: 'k-youssef', subject: 'إنجليزي', teacher: 'مستر بيتر',
      place: 'سنتر النور', day: 'الخميس', hour: 16, minute: 30, amount: 200),
  KidLesson(
      id: 'l5', kidId: 'k-maryam', subject: 'عربي', teacher: 'مس هالة',
      place: 'البيت', day: 'الأحد', hour: 17, amount: 300),
];

/// notifier جاهز بحالة فيها الأولاد من غير أي شبكة ولا تخزين.
class _Seeded extends FekraNotifier {
  _Seeded({List<FekraTransaction> transactions = const []}) {
    state = state.copyWith(
      cloudSynced: true,
      // التذكير الليلي بيظهر بعد الساعة 9، والبادج بيغيّر الصورة حسب وقت
      // تشغيل الاختبار. مقفول هنا عشان الصورة تبقى ثابتة.
      settings: state.settings.copyWith(nightlyCheckIn: false),
      profile: state.profile.copyWith(fullName: 'مصطفي ابو الدهب'),
      kids: const [_youssef, _maryam],
      kidLessons: _lessons,
      transactions: transactions,
    );
  }
}

Widget _app(FekraNotifier notifier, Widget screen) => ProviderScope(
      overrides: [fekraProvider.overrideWith((ref) => notifier)],
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: AppTheme.lightTheme,
        locale: const Locale('ar'),
        builder: (context, child) =>
            Directionality(textDirection: TextDirection.rtl, child: child!),
        home: screen,
      ),
    );

void _phone(WidgetTester t) {
  t.view.physicalSize = const Size(1170, 2532);
  t.view.devicePixelRatio = 3.0;
  addTearDown(t.view.reset);
}

Future<void> _shoot(WidgetTester t, FekraNotifier n, Widget screen, String name) async {
  _phone(t);
  await t.pumpWidget(_app(n, screen));
  await t.pump(const Duration(milliseconds: 400));
  await expectLater(find.byType(MaterialApp), matchesGoldenFile('goldens/$name.png'));
}

void main() {
  setUpAll(() async {
    await initializeDateFormatting('ar', null);
    // DejaVu الأول عشان الرموز (• و +)، والعربي بيتاخد من Noto.
    await _loadFont('Cairo', '/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf');
    await _loadFont('Cairo', '/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf');
    await _loadFont('Cairo', '/usr/share/fonts/truetype/noto/NotoSansArabic-Regular.ttf');
    await _loadFont('Cairo', '/usr/share/fonts/truetype/noto/NotoSansArabic-Bold.ttf');
    await _loadFont('Roboto', '/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf');
    await _loadFont('Roboto', '/usr/share/fonts/truetype/noto/NotoSansArabic-Regular.ttf');
    const cupertino =
        '/home/sandbox/.pub-cache/hosted/pub.dev/cupertino_icons-1.0.9/assets/CupertinoIcons.ttf';
    await _loadFont('CupertinoIcons', cupertino);
    await _loadFont('packages/cupertino_icons/CupertinoIcons', cupertino);
    await _loadFont('MaterialIcons',
        '/home/sandbox/sdk/flutter/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf');
  });

  testWidgets('kids list', (t) async {
    await _shoot(t, _Seeded(), const KidsScreen(), 'kids_real_1_list');
  });

  testWidgets('kid open', (t) async {
    await _shoot(t, _Seeded(), const KidScreen(kidId: 'k-youssef'), 'kids_real_2_kid');
  });

  testWidgets('add lesson sheet', (t) async {
    _phone(t);
    await t.pumpWidget(_app(_Seeded(), const KidScreen(kidId: 'k-youssef')));
    await t.pump(const Duration(milliseconds: 400));
    await t.tap(find.text('+ حصة'));
    await t.pumpAndSettle();
    await expectLater(find.byType(MaterialApp), matchesGoldenFile('goldens/kids_real_3_add.png'));
  });

  testWidgets('wallet lines', (t) async {
    // تاريخ ثابت: المحفظة بتكتب يوم العملية، ولو خدت النهارده الصورة بتفشل بكره.
    final now = DateTime(2026, 12, 9, 10, 0);
    final tx = [
      FekraTransaction(
        id: 't1', type: TransactionType.expense, amount: 850, category: 'دروس',
        description: 'دروس يوسف', date: now, isRecurringSub: true, personName: 'يوسف',
      ),
      FekraTransaction(
        id: 't2', type: TransactionType.expense, amount: 300, category: 'دروس',
        description: 'دروس مريم', date: now, isRecurringSub: true, personName: 'مريم',
      ),
    ];
    await _shoot(t, _Seeded(transactions: tx), const WalletScreen(), 'kids_real_4_wallet');
  });
}
