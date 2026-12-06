import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fekra/features/muslim/providers/muslim_provider.dart';
import 'package:fekra/features/muslim/widgets/location_confirm.dart';
import 'package:fekra/core/utils/time_format.dart';
import 'package:fekra/features/muslim/models/muslim_settings_model.dart';
import 'package:fekra/features/muslim/services/prayer_time_service.dart';

void main() {
  test('12-hour display uses ص and م with 12 for midnight and noon', () {
    expect(fmtTime12(DateTime(2026, 1, 1, 0, 5)), '12:05 ص');
    expect(fmtTime12(DateTime(2026, 1, 1, 12, 0)), '12:00 م');
    expect(fmtTime12(DateTime(2026, 1, 1, 17, 30)), '5:30 م');
    expect(fmtTime12(DateTime(2026, 1, 1, 9, 0)), '9:00 ص');
    expect(fmtHour12(23), '11:00 م');
  });

  test('12-hour entry converts back to the stored 24-hour hour', () {
    expect(hour24From(12, false), 0);
    expect(hour24From(12, true), 12);
    expect(hour24From(5, true), 17);
    expect(hour24From(9, false), 9);
    for (var h = 0; h < 24; h++) {
      expect(hour24From(hour12Of(h), h >= 12), h);
    }
  });

  test('confirmed location survives the json round trip', () {
    final s = const MuslimSettings().copyWith(
      cityName: 'لندن، بريطانيا',
      latitude: 51.5072,
      longitude: -0.1276,
      locationSource: 'manual',
      locationConfirmed: true,
    );
    final back = MuslimSettings.fromJson(s.toJson());
    expect(back.cityName, 'لندن، بريطانيا');
    expect(back.locationConfirmed, true);
    expect(back.locationSource, 'manual');
    expect(const MuslimSettings().locationConfirmed, false);
  });

  test('prayer times follow the coordinates, not Cairo', () {
    final cairo = PrayerTimeService.calculateForDate(DateTime.utc(2026, 6, 21, 12), const MuslimSettings());
    final jakarta = PrayerTimeService.calculateForDate(
      DateTime.utc(2026, 6, 21, 12),
      const MuslimSettings().copyWith(latitude: -6.2088, longitude: 106.8456, calculationMethodKey: 'muslim_world_league'),
    );
    // Same instant of day in UTC differs by ~4.5h of longitude between them.
    final diff = cairo.dhuhr.toUtc().difference(jakarta.dhuhr.toUtc()).inMinutes.abs();
    expect(diff > 200 && diff < 400 || diff > 1100, true, reason: 'diff=$diff');
  });

  testWidgets('refusing GPS leads to a city list and the choice is stored as manual', (tester) async {
    late WidgetRef captured;
    await tester.pumpWidget(ProviderScope(
      child: MaterialApp(
        home: Consumer(builder: (context, ref, _) {
          captured = ref;
          return Scaffold(
            body: Center(
              child: TextButton(
                onPressed: () => showLocationConfirm(context, ref.read(muslimSettingsProvider.notifier)),
                child: const Text('go'),
              ),
            ),
          );
        }),
      ),
    ));
    await tester.tap(find.text('go'));
    await tester.pumpAndSettle();
    expect(find.text('أكد موقعك'), findsOneWidget);
    await tester.tap(find.text('هختار مدينتي بإيدي'));
    await tester.pumpAndSettle();
    expect(find.textContaining('اختار مدينتك'), findsOneWidget);
    await tester.enterText(find.byType(EditableText), 'لندن');
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(ListTile, 'لندن'));
    await tester.pumpAndSettle();
    final m = captured.read(muslimSettingsProvider);
    expect(m.cityName, contains('لندن'));
    expect(m.locationConfirmed, true);
    expect(m.locationSource, 'manual');
    await tester.pump(const Duration(seconds: 4));
  });
}
