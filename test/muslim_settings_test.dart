import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:fekra/features/muslim/models/muslim_settings_model.dart';
import 'package:fekra/features/muslim/services/prayer_time_service.dart';
import 'package:fekra/features/muslim/widgets/muslim_settings_card.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('Muslim Mode Settings & Widget Tests', () {
    test('Calculates prayer times and formats without DateFormat exception', () {
      const settings = MuslimSettings(
        isEnabled: true,
        cityName: 'القاهرة والجيزة، مصر',
        latitude: 30.0444,
        longitude: 31.2357,
      );

      final prayers = PrayerTimeService.calculateToday(settings);
      expect(prayers.mandatoryPrayers.length, 5);

      for (final p in prayers.mandatoryPrayers) {
        expect(p.formattedHourMinute, isNotEmpty);
        expect(p.formattedPeriod, isIn(['ص', 'م']));
        expect(p.formattedTime, isNotEmpty);
      }
    });

    testWidgets('Toggling Muslim Mode on renders card and prayer times without crash',
        (WidgetTester tester) async {
      await tester.pumpWidget(
        const ProviderScope(
          child: MaterialApp(
            home: Scaffold(
              body: SingleChildScrollView(
                child: MuslimSettingsCard(),
              ),
            ),
          ),
        ),
      );

      expect(find.byType(MuslimSettingsCard), findsOneWidget);
      // العنوان بقى «المسلم» بس بعد ما القسم بقى مطوي افتراضيًا.
      expect(find.text('المسلم'), findsOneWidget);

      // Tap the switch to enable Muslim mode
      final switchFinder = find.byType(CupertinoSwitch);
      expect(switchFinder, findsOneWidget);

      await tester.tap(switchFinder);
      await tester.pumpAndSettle();

      // القسم مطوي افتراضيًا، فبنتأكد إن المواقيت مش معروضة قبل الفتح،
      // وبعدين بنفتح القسم بالسهم/العنوان.
      expect(find.text('مواقيت صلوات اليوم'), findsNothing);
      await tester.tap(find.text('المسلم'));
      await tester.pumpAndSettle();

      // Verify the expanded card and prayer times are rendered without any exception
      expect(find.text('مواقيت صلوات اليوم'), findsOneWidget);
      expect(find.text('الظهر'), findsOneWidget);
      expect(find.text('العصر'), findsOneWidget);
      expect(find.text('المغرب'), findsOneWidget);
      expect(find.text('العشاء'), findsOneWidget);

      // The account sync that follows a settings change is debounced by 3s.
      await tester.pump(const Duration(seconds: 4));
      await tester.pump(const Duration(seconds: 1));

    });
  });
}
