import 'package:fekra/features/muslim/models/muslim_settings_model.dart';
import 'package:fekra/features/muslim/services/prayer_time_service.dart';
import 'package:fekra/features/notifications/services/notification_ledger.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('القسم مقفول: السبب بيتسجل في الدفتر', () async {
    SharedPreferences.setMockInitialValues({});
    await PrayerTimeService.schedulePrayerNotifications(const MuslimSettings());
    final err = await NotificationLedger.lastError();
    expect(err, isNotNull);
    expect(err!.message, 'مواقيت الصلاة متوقفة من إعدادات التطبيق');
  });

  test('القسم شغال والتنبيهات مقفولة: السبب بيفرق', () async {
    SharedPreferences.setMockInitialValues({});
    await PrayerTimeService.schedulePrayerNotifications(
      const MuslimSettings(isEnabled: true, enablePrayerNotifications: false),
    );
    final err = await NotificationLedger.lastError();
    expect(err, isNotNull);
    expect(err!.message, 'تنبيهات الصلاة متوقفة من إعدادات التطبيق');
  });
}
