// إيه اللي بيتحسب «ناقص» في طريق التنبيهات، والترتيب اللي بيتعرض بيه.
import 'package:fekra/features/notifications/notification_readiness.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('كله مظبوط = مفيش حاجة ناقصة', () {
    expect(
      NotificationReadiness.blockersFor(
          notificationsEnabled: true, exactAlarms: true, batteryExempt: true),
      isEmpty,
    );
  });

  test('التلاتة ناقصة: بيطلعوا بالترتيب الصح', () {
    expect(
      NotificationReadiness.blockersFor(
          notificationsEnabled: false, exactAlarms: false, batteryExempt: false),
      [
        NotifBlocker.notificationsOff,
        NotifBlocker.exactAlarmsOff,
        NotifBlocker.batteryOptimized,
      ],
    );
  });

  test('البطارية لوحدها ناقصة', () {
    expect(
      NotificationReadiness.blockersFor(
          notificationsEnabled: true, exactAlarms: true, batteryExempt: false),
      [NotifBlocker.batteryOptimized],
    );
  });

  test('المنبهات الدقيقة لوحدها ناقصة', () {
    expect(
      NotificationReadiness.blockersFor(
          notificationsEnabled: true, exactAlarms: false, batteryExempt: true),
      [NotifBlocker.exactAlarmsOff],
    );
  });

  test('ready بيتبع نفس الحساب', () {
    const r = NotificationReadiness(
        notificationsEnabled: true, exactAlarms: false, batteryExempt: true);
    expect(r.ready, isFalse);
    expect(r.blockers, [NotifBlocker.exactAlarmsOff]);
  });
}
