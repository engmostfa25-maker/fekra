// صور معاينة للشكل الحقيقي: شيت مواعيد الأكل وكارت تذكير الوجبة.
// بتتولد بالـ --update-goldens وبنتفرج عليها قبل الشحن.
import 'dart:io';
import 'dart:typed_data';

import 'package:fekra/core/theme/app_theme.dart';
import 'package:fekra/features/meals/meal_reminder_card.dart';
import 'package:fekra/features/meals/meal_times_sheet.dart';
import 'package:fekra/models/fekra_models.dart';
import 'package:fekra/providers/fekra_provider.dart';
import 'package:fekra/render/views_preview.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

Future<void> _loadFont(String family, String path) async {
  final file = File(path);
  if (!file.existsSync()) return;
  final bytes = file.readAsBytesSync();
  final loader = FontLoader(family)
    ..addFont(Future.value(ByteData.view(Uint8List.fromList(bytes).buffer)));
  await loader.load();
}

// إعداداته الحقيقية: موجز 7:00 ص، تنبيه ليل 9:00 م، ساعات هدوء مقفولة.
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

FekraState _seeded() => FekraState(
      profile: _hisProfile,
      settings: AppSettings(
        lastSyncTime: DateTime(2026, 12, 9),
        quietHoursEnabled: false,
        nightlyCheckIn: true,
        nightlyHour: 21,
        dailyBriefEnabled: true,
        dailyBriefMinuteOfDay: 420,
        mealsEnabled: true,
      ),
      vault: const EmergencyVaultConfig(),
      events: const [],
    );

Widget _frame(Widget child) => MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: AppTheme.lightTheme,
      locale: const Locale('ar'),
      builder: (context, inner) =>
          Directionality(textDirection: TextDirection.rtl, child: inner!),
      home: child,
    );

void main() {
  setUpAll(() async {
    // Cairo في التطبيق بيغطي العربي والأقواس مع بعض؛ هنا بنحمّل الاتنين
    // على نفس العيلة عشان الصورة تبان زي الشاشة.
    await _loadFont('Cairo', '/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf');
    await _loadFont('Cairo', '/usr/share/fonts/truetype/noto/NotoSansArabic-Regular.ttf');
    await _loadFont('Cairo', '/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf');
    await _loadFont('Cairo', '/usr/share/fonts/truetype/noto/NotoSansArabic-Bold.ttf');
    await _loadFont('Roboto', '/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf');
    await _loadFont('MaterialIcons',
        '/home/sandbox/sdk/flutter/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf');
  });

  testWidgets('meal times sheet live', (tester) async {
    tester.view.physicalSize = const Size(1170, 2200);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(ProviderScope(
      overrides: [
        fekraProvider.overrideWith((ref) => PreviewNotifier(_seeded())),
      ],
      child: _frame(Scaffold(
        backgroundColor: const Color(0xFFEDEFF4),
        body: Center(
          child: Consumer(
            builder: (context, ref, _) => Builder(
              builder: (ctx) => CupertinoLikeButton(
                onTap: () => showMealTimesSheet(ctx, ref),
              ),
            ),
          ),
        ),
      )),
    ));
    await tester.tap(find.text('افتح مواعيد الأكل'));
    await tester.pumpAndSettle();

    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/meals_live_1_sheet.png'),
    );
  });

  testWidgets('meal reminder card live', (tester) async {
    tester.view.physicalSize = const Size(1170, 700);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);

    final now = DateTime(2026, 12, 9, 7, 30);
    await tester.pumpWidget(_frame(Scaffold(
      backgroundColor: const Color(0xFFEDEFF4),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: MealReminderCard(
          event: FekraEvent(
            id: 'meal-breakfast-2026-12-09',
            title: 'فطار',
            type: EventType.personal,
            startTime: now,
            endTime: now.add(const Duration(minutes: 30)),
          ),
          onQuarter: () {},
          onHalf: () {},
          onPick: () {},
        ),
      ),
    )));
    await tester.pumpAndSettle();

    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/meals_live_2_reminder.png'),
    );
  });
}

class CupertinoLikeButton extends StatelessWidget {
  final VoidCallback onTap;
  const CupertinoLikeButton({super.key, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return ElevatedButton(onPressed: onTap, child: const Text('افتح مواعيد الأكل'));
  }
}
