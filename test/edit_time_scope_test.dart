// شيت تعديل الوقت: اليوم ده بس مقابل كل الأيام، على وجبة متكررة.
import 'dart:io';
import 'dart:typed_data';

import 'package:fekra/core/theme/app_theme.dart';
import 'package:fekra/features/agenda/agenda_common.dart';
import 'package:fekra/features/agenda/agenda_expander.dart';
import 'package:fekra/features/meals/meal_entries.dart';
import 'package:fekra/models/fekra_models.dart';
import 'package:fekra/providers/fekra_provider.dart';
import 'package:fekra/render/views_preview.dart';
import 'package:fekra/screens/calendar.dart';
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

const _profile = UserProfile(
  fullName: 'مصطفى',
  profession: 'مبرمج',
  currency: 'ج.م',
  monthlySalary: 12000,
  salaryDay: 1,
  workDays: ['السبت', 'الأحد', 'الإثنين', 'الثلاثاء', 'الأربعاء'],
  workStartHour: 12,
  workEndHour: 22,
  targetSkill: 'Flutter',
  vacationStudyMinutes: 90,
);

FekraState _state(DateTime clock) => FekraState(
      profile: _profile,
      settings: AppSettings(
        lastSyncTime: DateTime(2026, 12, 10),
        mealsEnabled: true,
      ),
      vault: const EmergencyVaultConfig(),
      clock: () => clock,
      events: [
        FekraEvent(
          id: 'doctor',
          title: 'دكتور',
          type: EventType.medical,
          startTime: DateTime(2026, 12, 15, 18),
          endTime: DateTime(2026, 12, 15, 19),
          recurrenceRule: 'MONTHLY:15',
        ),
      ],
    );

Widget _app(FekraState state, AgendaViewMode mode, DateTime clock) =>
    ProviderScope(
      overrides: [fekraProvider.overrideWith((ref) => PreviewNotifier(state))],
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: AppTheme.lightTheme,
        locale: const Locale('ar'),
        builder: (context, child) =>
            Directionality(textDirection: TextDirection.rtl, child: child!),
        home: CalendarScreen(initialMode: mode, clock: () => clock),
      ),
    );

Widget _appN(PreviewNotifier n, DateTime clock,
        [AgendaViewMode mode = AgendaViewMode.list]) => ProviderScope(
      overrides: [fekraProvider.overrideWith((ref) => n)],
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: AppTheme.lightTheme,
        locale: const Locale('ar'),
        builder: (context, child) =>
            Directionality(textDirection: TextDirection.rtl, child: child!),
        home: CalendarScreen(initialMode: mode, clock: () => clock),
      ),
    );

void main() {
  setUpAll(() async {
    await initializeDateFormatting('ar', null);
    await _loadFont(
        'Cairo', '/usr/share/fonts/truetype/noto/NotoSansArabic-Regular.ttf');
    await _loadFont(
        'Cairo', '/usr/share/fonts/truetype/noto/NotoSansArabic-Bold.ttf');
    await _loadFont('Cairo', '/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf');
    await _loadFont('Roboto', '/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf');
    await _loadFont(
        'Roboto', '/usr/share/fonts/truetype/noto/NotoSansArabic-Regular.ttf');
    await _loadFont('CupertinoIcons',
        '/home/sandbox/.pub-cache/hosted/pub.dev/cupertino_icons-1.0.9/assets/CupertinoIcons.ttf');
    await _loadFont('packages/cupertino_icons/CupertinoIcons',
        '/home/sandbox/.pub-cache/hosted/pub.dev/cupertino_icons-1.0.9/assets/CupertinoIcons.ttf');
    await _loadFont('MaterialIcons',
        '/home/sandbox/sdk/flutter/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf');
  });

  final clock = DateTime(2026, 12, 12, 10);
  final saturday = DateTime(2026, 12, 12);
  final sunday = DateTime(2026, 12, 13);

  void dump(PreviewNotifier n) => print(n.state.eventsOn(sunday).map((e) => e.id).toList());

  FekraEvent lunch(PreviewNotifier n, DateTime day) => n.state
      .eventsOn(day)
      .firstWhere((e) => e.id.contains('meal-lunch'));

  Future<void> shoot(WidgetTester tester, Widget app, String name) async {
    tester.view.physicalSize = const Size(780, 1688);
    tester.view.devicePixelRatio = 2.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(app);
    await tester.pump(const Duration(milliseconds: 500));
    expect(tester.takeException(), isNull);
    await expectLater(find.byType(MaterialApp), matchesGoldenFile('goldens/$name.png'));
  }

  testWidgets('sheet on a repeating meal', (tester) async {
    addTearDown(() async {
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(seconds: 9));
    });
    final n = PreviewNotifier(_state(clock));
    tester.view.physicalSize = const Size(780, 1688);
    tester.view.devicePixelRatio = 2.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(_appN(n, clock));
    await tester.pump(const Duration(milliseconds: 500));
    await tester.tap(find.text(lunch(n, saturday).title).first);
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump(const Duration(milliseconds: 600));
    await tester.pump(const Duration(milliseconds: 600));
    expect(find.byKey(const Key('scope_this_day')), findsOneWidget);
    expect(find.byKey(const Key('scope_series')), findsOneWidget);
    await expectLater(find.byType(Navigator).first, matchesGoldenFile('goldens/edit_time_sheet.png'));
  });

  testWidgets('this day only: only Saturday moves', (tester) async {
    addTearDown(() async {
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(seconds: 9));
    });
    final n = PreviewNotifier(_state(clock));
    final before = lunch(n, sunday).startTime;
    n.changeEventTime(lunch(n, saturday), hour: 15, minute: 30, wholeSeries: false);
    expect(lunch(n, saturday).startTime.hour, 15);
    expect(lunch(n, saturday).startTime.minute, 30);
    expect(lunch(n, sunday).startTime, before);
  });

  testWidgets('whole series: every day moves, including the one edited', (tester) async {
    addTearDown(() async {
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(seconds: 9));
    });
    final n = PreviewNotifier(_state(clock));
    n.changeEventTime(lunch(n, saturday), hour: 15, minute: 30, wholeSeries: true);
    for (final d in [saturday, sunday, DateTime(2026, 12, 20)]) {
      expect(lunch(n, d).startTime.hour, 15, reason: '$d');
      expect(lunch(n, d).startTime.minute, 30, reason: '$d');
    }
  });

  testWidgets('whole series keeps a day he moved by hand', (tester) async {
    addTearDown(() async {
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(seconds: 9));
    });
    final n = PreviewNotifier(_state(clock));
    n.changeEventTime(lunch(n, sunday), hour: 18, minute: 0, wholeSeries: false);
    n.changeEventTime(lunch(n, saturday), hour: 15, minute: 30, wholeSeries: true);
    expect(lunch(n, sunday).startTime.hour, 18);
    expect(lunch(n, DateTime(2026, 12, 14)).startTime.hour, 15);
  });

  testWidgets('stored series: this day vs all days', (tester) async {
    addTearDown(() async {
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(seconds: 9));
    });
    final n = PreviewNotifier(_state(DateTime(2027, 1, 10, 10)));
    DateTime d(int day) => DateTime(2027, 1, day);
    FekraEvent doctor(DateTime day) =>
        n.state.eventsOn(day).firstWhere((e) => e.title == 'دكتور');
    n.changeEventTime(doctor(d(15)), hour: 20, minute: 0, wholeSeries: false);
    expect(doctor(d(15)).startTime.hour, 20);
    expect(doctor(DateTime(2027, 2, 15)).startTime.hour, 18);
    n.changeEventTime(doctor(DateTime(2027, 2, 15)), hour: 19, minute: 0, wholeSeries: true);
    expect(doctor(DateTime(2027, 3, 15)).startTime.hour, 19);
    expect(doctor(d(15)).startTime.hour, 20, reason: 'a day he moved by hand stays moved');
    expect(doctor(DateTime(2027, 2, 15)).title, 'دكتور');
  });

  testWidgets('meal exception keeps the meal name (edit, complete, delete)', (tester) async {
    addTearDown(() async {
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(seconds: 9));
    });
    final n = PreviewNotifier(_state(clock));
    final original = lunch(n, saturday).title;
    expect(original, 'غدا');
    n.changeEventTime(lunch(n, saturday), hour: 15, minute: 30, wholeSeries: false);
    expect(lunch(n, saturday).title, 'غدا');
    expect(lunch(n, saturday).startTime.hour, 15);
    // علّمها خلصت: الاسم يفضل.
    n.toggleEventCompleted(lunch(n, saturday).id);
    expect(lunch(n, saturday).title, 'غدا');
    expect(lunch(n, saturday).isCompleted, isTrue);
    // تعديل تاني على نفس اليوم ثم كل الأيام: الاسم يفضل وكل الأيام تتحرك.
    n.changeEventTime(lunch(n, saturday), hour: 16, minute: 0, wholeSeries: true);
    expect(lunch(n, saturday).title, 'غدا');
    expect(lunch(n, saturday).startTime.hour, 16);
    expect(lunch(n, sunday).startTime.hour, 16);
    // مسح النسخة المتحركة بيخفي اليوم ده بس، مش بيرجّعها وقت الخطة.
    n.deleteEvent(lunch(n, saturday).id);
    expect(n.state.eventsOn(saturday).where((e) => e.id.contains('meal-lunch')), isEmpty);
    expect(lunch(n, sunday).title, 'غدا');
    // مسح نسخة مولدة عادية: نفس الشيء، واسم الباقي سليم.
    final dinner = n.state.eventsOn(sunday).firstWhere((e) => e.id.contains('meal-dinner'));
    n.deleteEvent(dinner.id);
    expect(n.state.eventsOn(sunday).where((e) => e.id.contains('meal-dinner')), isEmpty);
    expect(n.state.eventsOn(DateTime(2026, 12, 14)).where((e) => e.id.contains('meal-dinner')), isNotEmpty);
  });

  for (final mode in [
    AgendaViewMode.calendar,
    AgendaViewMode.kanban,
    AgendaViewMode.timeline,
  ]) {
    testWidgets('sheet opens from ${mode.name} on a repeating meal', (tester) async {
      addTearDown(() async {
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump(const Duration(seconds: 9));
      });
      final n = PreviewNotifier(_state(clock));
      tester.view.physicalSize = const Size(780, 1688);
      tester.view.devicePixelRatio = 2.0;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(_appN(n, clock, mode));
      await tester.pump(const Duration(milliseconds: 500));
      await tester.tap(find.text('غدا').first);
      await tester.pump(const Duration(milliseconds: 700));
      if (mode == AgendaViewMode.kanban) {
        await tester.pump(const Duration(seconds: 1));
        await tester.tap(find.text('غيّر الوقت'));
        await tester.pump(const Duration(milliseconds: 400));
        await tester.pump(const Duration(milliseconds: 700));
        await tester.pump(const Duration(milliseconds: 700));
      }
      expect(find.byKey(const Key('scope_this_day')), findsOneWidget);
      expect(find.byKey(const Key('scope_series')), findsOneWidget);
      await tester.pump(const Duration(milliseconds: 600));
      await expectLater(find.byType(Navigator).first,
          matchesGoldenFile('goldens/edit_time_sheet_${mode.name}.png'));
      // الاختيار بيقفل الشيت من غير أخطاء.
      await tester.tap(find.byKey(const Key('scope_this_day')));
      await tester.pump(const Duration(milliseconds: 700));
      await tester.pump(const Duration(milliseconds: 700));
      await tester.pump(const Duration(milliseconds: 700));
      expect(tester.takeException(), isNull);
      expect(find.byKey(const Key('scope_this_day')), findsNothing);
    });
  }

  testWidgets('render: after this day only', (tester) async {
    addTearDown(() async {
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(seconds: 9));
    });
    final n = PreviewNotifier(_state(clock));
    n.changeEventTime(lunch(n, saturday), hour: 15, minute: 30, wholeSeries: false);
    await shoot(tester, _appN(n, clock), 'edit_time_this_day_sat');
    final n2 = PreviewNotifier(n.state);
    final sunClock = DateTime(2026, 12, 13, 10);
    await shoot(tester, _appN(n2, sunClock), 'edit_time_this_day_sun');
  });

  testWidgets('render: after whole series', (tester) async {
    addTearDown(() async {
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(seconds: 9));
    });
    final n = PreviewNotifier(_state(clock));
    n.changeEventTime(lunch(n, saturday), hour: 15, minute: 30, wholeSeries: true);
    await shoot(tester, _appN(n, clock), 'edit_time_series_sat');
    final n2 = PreviewNotifier(n.state);
    await shoot(tester, _appN(n2, DateTime(2026, 12, 13, 10)), 'edit_time_series_sun');
  });
}
