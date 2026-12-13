// صور للمعاينة فقط: الأسبوع مليان وجبات ووقت شغل، والشهر اللي جاي فيه
// الميعاد الشهري يوم 15، والنسخة اللي اتأجلت بعد إعادة تشغيل.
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

  Future<void> shoot(WidgetTester tester, Widget app, String name) async {
    tester.view.physicalSize = const Size(780, 1688);
    tester.view.devicePixelRatio = 2.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(app);
    await tester.pump(const Duration(milliseconds: 500));
    expect(tester.takeException(), isNull);
    await expectLater(
        find.byType(CalendarScreen), matchesGoldenFile('goldens/$name.png'));
  }

  testWidgets('week with meals and work hours', (tester) async {
    final clock = DateTime(2026, 12, 12, 10); // سبت
    await shoot(tester, _app(_state(clock), AgendaViewMode.timeline, clock),
        'recurrence_week');
  });

  testWidgets('monthly item on the 15th of the next month', (tester) async {
    final clock = DateTime(2027, 1, 10, 10);
    await shoot(tester, _app(_state(clock), AgendaViewMode.calendar, clock),
        'recurrence_month_15');
  });

  testWidgets('moved occurrence survives a restart', (tester) async {
    final clock = DateTime(2027, 1, 15, 10);
    final provider = FekraNotifier();
    final before = _state(clock).copyWith(events: [
      ..._state(clock).events,
      FekraEvent(
        id: exceptionRowId('doctor', DateTime(2027, 1, 15)),
        title: 'دكتور',
        type: EventType.medical,
        startTime: DateTime(2027, 1, 15, 20),
        endTime: DateTime(2027, 1, 15, 21),
        seriesId: 'doctor',
        occurrenceDate: DateTime(2027, 1, 15),
      ),
    ]);
    // إعادة تشغيل: تشفير زي التخزين ثم فك التشفير.
    final after = provider.debugDecodeState(provider.debugEncodeState(before));
    expect(
      after
          .eventsOn(DateTime(2027, 1, 15))
          .firstWhere((e) => e.title == 'دكتور')
          .startTime
          .hour,
      20,
    );
    await shoot(tester, _app(after, AgendaViewMode.list, clock),
        'recurrence_moved_after_restart');
  });

  testWidgets('monthly item unmoved on the 15th of the next month', (tester) async {
    final clock = DateTime(2027, 1, 15, 10);
    await shoot(tester, _app(_state(clock), AgendaViewMode.list, clock),
        'recurrence_month_15_list');
  });
}
