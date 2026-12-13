// صور موك لمواعيد الأكل: محسوبة من إعدادات المستخدم الحقيقية (موجز 7:00 ص،
// تنبيه ليل 9:00 م)، ومعاها شيت بيقول كل وقت جه منين، والإشعار بأزرار التأجيل.
// مش جزء من التطبيق.
import 'dart:io';
import 'dart:typed_data';

import 'package:fekra/core/theme/app_theme.dart';
import 'package:fekra/features/agenda/agenda_common.dart';
import 'package:fekra/features/meals/meal_time_planner.dart';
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

// إعداداته الحقيقية من حالته المتزامنة.
const _hisProfile = UserProfile(
  fullName: 'مصطفى ابو الدهب',
  profession: 'مبرمج',
  currency: 'ج.م',
  monthlySalary: 12000,
  salaryDay: 1,
  workDays: ['الأحد', 'الإثنين', 'الثلاثاء', 'الأربعاء', 'الخميس', 'السبت'],
  workStartHour: 0,
  workEndHour: 22,
  targetSkill: 'Flutter',
);

final _hisSettings = AppSettings(
  lastSyncTime: DateTime(2026, 12, 9),
  quietHoursEnabled: false,
  quietStartHour: 23,
  quietEndHour: 7,
  nightlyCheckIn: true,
  nightlyHour: 21,
  dailyBriefEnabled: true,
  dailyBriefMinuteOfDay: 420,
);

MealPlan _plan(DateTime day) => planMealTimes(
      profile: _hisProfile,
      settings: _hisSettings,
      transactions: const [],
      day: day,
      now: day,
    );

Widget _frame(Widget child) => MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: AppTheme.lightTheme,
      locale: const Locale('ar'),
      builder: (context, inner) =>
          Directionality(textDirection: TextDirection.rtl, child: inner!),
      home: child,
    );

String _hm(DateTime t) {
  final period = t.hour < 12 ? 'ص' : 'م';
  final h = t.hour % 12 == 0 ? 12 : t.hour % 12;
  return '$h:${t.minute.toString().padLeft(2, '0')} $period';
}

/// شيت مواعيد الأكل: الأوقات مليانة من الأول، وتحت كل وجبة سطر بيقول جت منين.
class MealTimesSheetMock extends StatelessWidget {
  final MealPlan plan;
  const MealTimesSheetMock({super.key, required this.plan});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    Widget row(MealSlot s) => Container(
          margin: const EdgeInsets.only(bottom: 8),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          decoration: BoxDecoration(
            color: scheme.surface,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: scheme.outlineVariant.withValues(alpha: 0.7)),
          ),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                decoration: BoxDecoration(
                  color: const Color(0xFF2563EB).withValues(alpha: 0.10),
                  borderRadius: BorderRadius.circular(11),
                ),
                child: Text(_hm(s.start),
                    style: const TextStyle(
                        fontFamily: 'Cairo',
                        fontSize: 13,
                        fontWeight: FontWeight.w800,
                        color: Color(0xFF1D4ED8))),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(s.name,
                        style: const TextStyle(
                            fontFamily: 'Cairo',
                            fontWeight: FontWeight.w800,
                            fontSize: 15)),
                    const SizedBox(height: 2),
                    Text(s.reason,
                        style: TextStyle(
                            fontFamily: 'Cairo',
                            fontSize: 11.5,
                            height: 1.45,
                            color: scheme.onSurfaceVariant)),
                  ],
                ),
              ),
            ],
          ),
        );

    return Scaffold(
      backgroundColor: const Color(0x66000000),
      body: Align(
        alignment: Alignment.bottomCenter,
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.fromLTRB(18, 14, 18, 16),
          decoration: BoxDecoration(
            color: scheme.surfaceContainerLowest,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 44,
                  height: 4,
                  decoration: BoxDecoration(
                    color: scheme.outlineVariant,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              const Text('مواعيد الأكل',
                  style: TextStyle(
                      fontFamily: 'Cairo',
                      fontSize: 18,
                      fontWeight: FontWeight.w800)),
              const SizedBox(height: 4),
              Text(
                  'حسبناها من يومك: موجزك الصباحي 7:00 ص، وتنبيه الليل 9:00 م. '
                  'اسحب أي وجبة أو دوس عليها تعدّل وقتها.',
                  style: TextStyle(
                      fontFamily: 'Cairo',
                      fontSize: 12,
                      height: 1.5,
                      color: scheme.onSurfaceVariant)),
              const SizedBox(height: 12),
              for (final s in plan.slots) row(s),
              const SizedBox(height: 4),
              Row(
                children: [
                  Icon(Icons.notifications_active_outlined,
                      size: 15, color: scheme.onSurfaceVariant),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                        'كل وجبة بتنزل في مواعيدي ومعاها تذكير قبلها بنص ساعة، '
                        'ولو مش جاهز دوس «ربع ساعة» أو «نص ساعة» والوجبة نفسها بتتأجل.',
                        style: TextStyle(
                            fontFamily: 'Cairo',
                            fontSize: 11.5,
                            height: 1.45,
                            color: scheme.onSurfaceVariant)),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// الإشعار بأزرار التأجيل.
class MealReminderMock extends StatelessWidget {
  const MealReminderMock({super.key});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    Widget action(String label, {bool filled = false}) => Container(
          margin: const EdgeInsets.only(left: 6),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
          decoration: BoxDecoration(
            color: filled
                ? const Color(0xFF2563EB).withValues(alpha: 0.12)
                : Colors.transparent,
            borderRadius: BorderRadius.circular(9),
            border: Border.all(
                color: filled
                    ? const Color(0xFF2563EB).withValues(alpha: 0.35)
                    : scheme.outlineVariant),
          ),
          child: Text(label,
              style: TextStyle(
                  fontFamily: 'Cairo',
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: filled ? const Color(0xFF1D4ED8) : scheme.onSurface)),
        );

    return Scaffold(
      backgroundColor: const Color(0xFFEDEFF4),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            children: [
              const SizedBox(height: 40),
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(20),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.10),
                      blurRadius: 18,
                      offset: const Offset(0, 6),
                    ),
                  ],
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          width: 34,
                          height: 34,
                          decoration: BoxDecoration(
                            color: const Color(0xFF2563EB),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: const Icon(Icons.restaurant_outlined,
                              size: 18, color: Colors.white),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  const Text('فكرة',
                                      style: TextStyle(
                                          fontFamily: 'Cairo',
                                          fontSize: 12,
                                          fontWeight: FontWeight.w700,
                                          color: Color(0xFF6B7280))),
                                  const Spacer(),
                                  Text('دلوقتي',
                                      style: TextStyle(
                                          fontFamily: 'Cairo',
                                          fontSize: 11.5,
                                          color: scheme.onSurfaceVariant)),
                                ],
                              ),
                              const SizedBox(height: 4),
                              const Text('فطار',
                                  style: TextStyle(
                                      fontFamily: 'Cairo',
                                      fontSize: 15,
                                      fontWeight: FontWeight.w800)),
                              const SizedBox(height: 2),
                              Text('ميعاد الفطار بعد نص ساعة — كل يوم 7:30 ص',
                                  style: TextStyle(
                                      fontFamily: 'Cairo',
                                      fontSize: 13,
                                      height: 1.5,
                                      color: scheme.onSurfaceVariant)),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    const Divider(height: 1),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        action('ربع ساعة', filled: true),
                        action('نص ساعة', filled: true),
                        action('وقت تاني'),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

void main() {
  setUpAll(() async {
    await initializeDateFormatting('ar', null);
    await _loadFont('Cairo', '/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf');
    await _loadFont('Cairo', '/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf');
    await _loadFont('Cairo', '/usr/share/fonts/truetype/noto/NotoSansArabic-Regular.ttf');
    await _loadFont('Cairo', '/usr/share/fonts/truetype/noto/NotoSansArabic-Bold.ttf');
    await _loadFont('Roboto', '/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf');
    await _loadFont('Roboto', '/usr/share/fonts/truetype/noto/NotoSansArabic-Regular.ttf');
    await _loadFont('MaterialIcons',
        '/home/sandbox/sdk/flutter/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf');
    await _loadFont('CupertinoIcons',
        '/home/sandbox/.pub-cache/hosted/pub.dev/cupertino_icons-1.0.9/assets/CupertinoIcons.ttf');
    await _loadFont('packages/cupertino_icons/CupertinoIcons',
        '/home/sandbox/.pub-cache/hosted/pub.dev/cupertino_icons-1.0.9/assets/CupertinoIcons.ttf');
  });

  testWidgets('agenda with derived meals', (t) async {
    // وقت ثابت: أوقات الأكل وأجندة اليوم بتتحسب من «النهارده»، والصورة لازم
    // تفضل هي هي بكره.
    final now = DateTime(2026, 12, 9, 10, 0);
    final plan = _plan(now);
    final today = agendaDayOf(now);
    final seeded = FekraState(
      profile: _hisProfile,
      settings: _hisSettings,
      vault: const EmergencyVaultConfig(),
      events: [
        for (final s in plan.slots)
          FekraEvent(
            id: 'meal_${s.key}',
            title: s.name,
            type: EventType.personal,
            startTime: s.start,
            endTime: s.end,
          ),
      ],
    );
    t.view.physicalSize = const Size(1170, 2532);
    t.view.devicePixelRatio = 3.0;
    addTearDown(t.view.reset);
    await t.pumpWidget(ProviderScope(
      overrides: [fekraProvider.overrideWith((ref) => PreviewNotifier(seeded))],
      // الساعة مثبتة على نفس يوم المواعيد: القايمة بقت بتعرض مواعيد اليوم
      // اللي الشاشة شايفاه بس (مصدر واحد للحقيقة)، مش أي ميعاد في الحالة.
      child: _frame(CalendarScreen(
          initialMode: AgendaViewMode.list, clock: () => now)),
    ));
    await t.pump(const Duration(milliseconds: 500));
    await expectLater(find.byType(CalendarScreen),
        matchesGoldenFile('goldens/meals_mock_1_agenda.png'));
  });

  testWidgets('meal times sheet', (t) async {
    t.view.physicalSize = const Size(1170, 2532);
    t.view.devicePixelRatio = 3.0;
    addTearDown(t.view.reset);
    await t.pumpWidget(_frame(MealTimesSheetMock(plan: _plan(DateTime(2026, 12, 9, 10, 0)))));
    await t.pump(const Duration(milliseconds: 400));
    await expectLater(find.byType(MaterialApp),
        matchesGoldenFile('goldens/meals_mock_2_sheet.png'));
  });

  testWidgets('meal reminder with postpone', (t) async {
    t.view.physicalSize = const Size(1170, 2532);
    t.view.devicePixelRatio = 3.0;
    addTearDown(t.view.reset);
    await t.pumpWidget(_frame(const MealReminderMock()));
    await t.pump(const Duration(milliseconds: 400));
    await expectLater(find.byType(MaterialApp),
        matchesGoldenFile('goldens/meals_mock_3_reminder.png'));
  });
}
