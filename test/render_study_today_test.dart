// صورة شاشة «مذاكرة النهاردة» + اختبار العد التنازلي.
import 'dart:io';
import 'dart:typed_data';

import 'package:fekra/core/theme/app_theme.dart';
import 'package:fekra/features/study_planner/exam_models.dart';
import 'package:fekra/features/study_planner/study_today_screen.dart';
import 'package:fekra/models/fekra_models.dart';
import 'package:fekra/providers/fekra_provider.dart';
import 'package:fekra/render/views_preview.dart';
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

DateTime _fixedClock() => DateTime(2026, 12, 14, 10, 0);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    await initializeDateFormatting('ar', null);
    await _loadFont('Cairo', '/usr/share/fonts/truetype/noto/NotoSansArabic-Regular.ttf');
    await _loadFont('Cairo', '/usr/share/fonts/truetype/noto/NotoSansArabic-Bold.ttf');
    await _loadFont('Roboto', '/usr/share/fonts/truetype/noto/NotoSansArabic-Regular.ttf');
    await _loadFont('Roboto', '/usr/share/fonts/truetype/noto/NotoSansArabic-Bold.ttf');
    await _loadFont('MaterialIcons',
        '/home/sandbox/sdk/flutter/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf');
  });

  group('عد تنازلي للامتحان', () {
    test('النهاردة صفر وبكرة واحد والماضي سالب', () {
      final now = _fixedClock();
      expect(ExamEntry(id: '1', subject: 'أحياء', date: DateTime(2026, 12, 14)).daysLeft(now), 0);
      expect(ExamEntry(id: '2', subject: 'كيميا', date: DateTime(2026, 12, 15)).daysLeft(now), 1);
      expect(ExamEntry(id: '3', subject: 'فيزيا', date: DateTime(2026, 12, 10)).daysLeft(now), -4);
    });

    test('حفظ وقراءة الامتحانات', () {
      final list = [
        ExamEntry(id: 'a', subject: 'أحياء', date: DateTime(2026, 12, 18)),
        ExamEntry(id: 'b', subject: 'كيميا', date: DateTime(2026, 12, 22)),
      ];
      final back = ExamEntry.listFromJson(list.map((e) => e.toJson()).toList());
      expect(back.length, 2);
      expect(back.first.subject, 'أحياء');
      expect(back.last.date.day, 22);
    });
  });

  testWidgets('صورة شاشة مذاكرة النهاردة', (tester) async {
    final now = _fixedClock();
    final seeded = FekraState(
      profile: previewProfile,
      settings: AppSettings(lastSyncTime: now),
      vault: const EmergencyVaultConfig(),
      events: [
        FekraEvent(
          id: 's1',
          title: '✍️ مذاكرة أحياء',
          type: EventType.skill,
          startTime: DateTime(2026, 12, 14, 16, 0),
          endTime: DateTime(2026, 12, 14, 17, 0),
        ),
        FekraEvent(
          id: 's2',
          title: '✍️ مذاكرة كيميا',
          type: EventType.skill,
          startTime: DateTime(2026, 12, 14, 19, 0),
          endTime: DateTime(2026, 12, 14, 20, 0),
          isCompleted: true,
        ),
      ],
      exams: [
        ExamEntry(id: 'e1', subject: 'أحياء', date: DateTime(2026, 12, 18)),
        ExamEntry(id: 'e2', subject: 'كيميا', date: DateTime(2026, 12, 22)),
      ],
    );

    tester.view.physicalSize = const Size(780, 1688);
    tester.view.devicePixelRatio = 2.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(ProviderScope(
      overrides: [fekraProvider.overrideWith((ref) => PreviewNotifier(seeded))],
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: AppTheme.lightTheme,
        locale: const Locale('ar'),
        builder: (context, child) =>
            Directionality(textDirection: TextDirection.rtl, child: child!),
        home: StudyTodayScreen(clock: _fixedClock),
      ),
    ));
    await tester.pumpAndSettle();
    expect(find.text('جلسات النهاردة'), findsOneWidget);
    await expectLater(
        find.byType(StudyTodayScreen), matchesGoldenFile('goldens/study_today.png'));
  });
}
