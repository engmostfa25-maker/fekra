// رِندَر لكروت «أفكار» الأربعة على 390×844 (مقاس موبايل منطقي).
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:fekra/core/theme/app_theme.dart';
import 'package:fekra/features/ideas/ideas_logic.dart';
import 'package:fekra/features/ideas/habit_models.dart';
import 'package:fekra/features/ideas/ideas_screen.dart';
import 'package:fekra/features/sync/state_merge.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';

final String _outDir =
    Platform.environment['IDEAS_RENDER_DIR'] ?? Directory.systemTemp.path;

const double _w = 390;
const double _h = 844;

Future<void> _loadFonts() async {
  // خط أيقونات ماتيريال من الـSDK، عشان أيقونات العادات تطلع أيقونات مش مربعات.
  final icons = File(
      '${Platform.environment['HOME']}/sdk/flutter/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf');
  if (icons.existsSync()) {
    final l = FontLoader('MaterialIcons')
      ..addFont(Future.value(icons.readAsBytesSync().buffer.asByteData()));
    await l.load();
  }
  final loader = FontLoader('Cairo');
  for (final p in [
    'assets/fonts/NotoNaskhArabic-Regular.ttf',
    'assets/fonts/NotoNaskhArabic-Bold.ttf',
  ]) {
    final f = File(p);
    if (f.existsSync()) {
      loader.addFont(Future.value(f.readAsBytesSync().buffer.asByteData()));
    }
  }
  await loader.load();
}

final _today = DateTime(2026, 12, 15);

List<Habit> _habits() => [
      Habit(id: 'h1', title: 'مشي نص ساعة', done: {
        _today,
        _today.subtract(const Duration(days: 1)),
        _today.subtract(const Duration(days: 2)),
        _today.subtract(const Duration(days: 3)),
      }),
      Habit(id: 'h2', title: 'قراية ١٠ صفحات'),
      Habit(id: 'h3', title: 'مفيش سكر', done: {
        _today,
      }),
    ];

MonthForecast _forecast() => const MonthForecast(
      spentSoFar: 3000,
      incomeSoFar: 6000,
      dailyAverage: 200,
      projectedSpend: 6200,
      projectedEnd: 1800,
      daysLeft: 16,
      daysInMonth: 31,
    );

WeeklyReview _review() => const WeeklyReview(
      spent: 600,
      income: 1000,
      topCategory: 'أكل',
      topCategoryAmount: 500,
      lastWeekSpent: 400,
      completedEvents: 5,
      missedEvents: 1,
    );

List<IdleSlot> _slots() => [
      IdleSlot(
          start: DateTime(2026, 12, 15, 8), end: DateTime(2026, 12, 15, 9)),
      IdleSlot(
          start: DateTime(2026, 12, 15, 13), end: DateTime(2026, 12, 15, 14)),
      IdleSlot(
          start: DateTime(2026, 12, 15, 14, 20),
          end: DateTime(2026, 12, 15, 17)),
      IdleSlot(
          start: DateTime(2026, 12, 15, 18), end: DateTime(2026, 12, 15, 20)),
    ];

Widget _frame(Widget card) {
  // الاتجاه بيتحط جوه الـMaterialApp، لأن MaterialApp بيفرض اتجاه من الـlocale.
  return MaterialApp(
    debugShowCheckedModeBanner: false,
    theme: AppTheme.lightTheme,
    locale: const Locale('ar'),
    home: Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        body: SafeArea(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
            children: [card],
          ),
        ),
      ),
    ),
  );
}

Future<void> _render(WidgetTester tester, String path, Widget widget) async {
  final key = GlobalKey();
  await tester.pumpWidget(RepaintBoundary(key: key, child: widget));
  await tester.pump(const Duration(milliseconds: 200));
  final boundary =
      key.currentContext!.findRenderObject() as RenderRepaintBoundary;
  late Uint8List bytes;
  await tester.runAsync(() async {
    final image = await boundary.toImage(pixelRatio: 2.0);
    final data = await image.toByteData(format: ui.ImageByteFormat.png);
    bytes = data!.buffer.asUint8List();
  });
  File(path).writeAsBytesSync(bytes);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    await initializeDateFormatting('ar', null);
    await _loadFonts();
  });

  setUp(() {
    final view = TestWidgetsFlutterBinding.instance.platformDispatcher.views.first;
    view.physicalSize = const Size(_w, _h);
    view.devicePixelRatio = 1.0;
  });

  tearDown(() {
    final view = TestWidgetsFlutterBinding.instance.platformDispatcher.views.first;
    view.resetPhysicalSize();
    view.resetDevicePixelRatio();
  });

  testWidgets('رِندَر العادات بعد المزامنة بين جهازين', (tester) async {
    Map<String, dynamic> snap(List<String> days) => {
          'profile': {'name': 'مصطفى'},
          'habits': [
            {'id': 'h1', 'title': 'مشي نص ساعة'},
            {'id': 'h2', 'title': 'قراية ١٠ صفحات'},
          ],
          'habitDays': [
            for (final d in days)
              {'id': 'h1|$d', 'habitId': 'h1', 'day': d}
          ],
        };
    // الجهاز أ: ١٢ و١٣ و١٤. الجهاز ب: نفسه + ١٥ (يعني عمل النهاردة).
    final a = snap(['2026-12-12', '2026-12-13', '2026-12-14']);
    final b = snap(['2026-12-12', '2026-12-13', '2026-12-14', '2026-12-15']);
    final merged = mergeSnapshots(
      local: b,
      remote: a,
      base: a,
      localAt: DateTime(2026, 12, 15, 20),
      remoteAt: DateTime(2026, 12, 15, 9),
    );
    final habits = habitsFrom(
      HabitDef.listFromJson(merged['habits']),
      HabitDay.listFromJson(merged['habitDays']),
    );
    expect(habits.first.streakOn(_today), 4);
    await _render(tester, '$_outDir/ideas_5_habits_after_sync.png',
        _frame(HabitsCard(habits: habits, today: _today)));
    expect(File('$_outDir/ideas_5_habits_after_sync.png').existsSync(), isTrue);
  });

  testWidgets('رِندَر أول تجربة: مفيش عادات وزرار الإضافة', (tester) async {
    await _render(tester, '$_outDir/ideas_6_empty_state.png',
        _frame(HabitsCard(
          habits: const [],
          today: _today,
          onAdd: (_) {},
        )));
    await _render(tester, '$_outDir/ideas_7_with_add.png',
        _frame(HabitsCard(
          habits: _habits(),
          today: _today,
          onAdd: (_) {},
        )));
    expect(File('$_outDir/ideas_6_empty_state.png').existsSync(), isTrue);
  });

  testWidgets('رِندَر كروت أفكار', (tester) async {
    await _render(tester, '$_outDir/ideas_1_habits.png',
        _frame(HabitsCard(habits: _habits(), today: _today)));
    await _render(tester, '$_outDir/ideas_2_forecast.png',
        _frame(ForecastCard(forecast: _forecast(), today: _today)));
    await _render(tester, '$_outDir/ideas_3_review.png',
        _frame(ReviewCard(review: _review())));
    await _render(tester, '$_outDir/ideas_4_idle.png',
        _frame(IdleCard(slots: _slots(), today: _today)));
    for (final n in ['1_habits', '2_forecast', '3_review', '4_idle']) {
      expect(File('$_outDir/ideas_$n.png').existsSync(), isTrue, reason: n);
    }
  });
}
