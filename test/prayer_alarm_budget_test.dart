import 'package:fekra/features/muslim/services/prayer_time_service.dart';
import 'package:flutter_test/flutter_test.dart';

/// سقف أندرويد: ٥٠٠ منبه لكل تطبيق. لو عدّيناه، AlarmManager بيرمي استثناء
/// والمنبهات اللي بعده مب تتظبطش — يعني الأذان نفسه هو اللي يقع. الاختبار ده
/// بيقفل الرقم ده: أي حد يزوّد النافذة بعد كده لازم يعدّي من هنا.
void main() {
  const androidCap = 500;
  const otherAlarms = 100; // دروس + اشتراكات + تذكيرات
  const adhanSlots = 150; // AdhanScheduler.MAX_ALARMS

  test('مع الأذان: التنبيهات + منبهات الأذان + باقي التطبيق تحت السقف', () {
    final days = PrayerTimeService.notificationWindowDays(adhanSound: true);
    final alarms = days * 5 + adhanSlots + otherAlarms;
    expect(days, greaterThanOrEqualTo(45), reason: 'أقل من شهر ونص يبقى مش تسليح');
    expect(alarms, lessThanOrEqualTo(androidCap));
  });

  test('من غير الأذان: التنبيهات لوحدها تحت السقف', () {
    final days = PrayerTimeService.notificationWindowDays(adhanSound: false);
    final alarms = days * 5 + otherAlarms;
    expect(days, greaterThan(60), reason: 'من غير أذان التنبيهات هي اللي شايلة');
    expect(alarms, lessThanOrEqualTo(androidCap));
  });

  test('أفق الأذان ٩٠ يوم وأعلى id بيغطي المدى كله', () {
    expect(PrayerTimeService.lastPrayerNotificationId, 50000 + 90 * 5);
  });
}
