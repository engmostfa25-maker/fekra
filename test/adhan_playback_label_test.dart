import 'package:fekra/features/notifications/services/notification_diagnostics.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('لسه مفيش تشغيل متسجل', () {
    expect(adhanPlaybackLabel(null), isNull);
    expect(adhanPlaybackLabel('   '), isNull);
  });

  test('الصوت اشتغل من خدمة الأذان', () {
    expect(adhanPlaybackLabel('service'), 'اتشغّل من خدمة الأذان');
  });

  test('الخدمة اترفضت والصوت اشتغل من التطبيق', () {
    expect(
      adhanPlaybackLabel('in-process'),
      'الخدمة اترفضت، والصوت اشتغل من التطبيق نفسه',
    );
  });

  test('الخدمة اتأخرت والصوت اشتغل من التطبيق', () {
    expect(
      adhanPlaybackLabel('in-process-after-service'),
      'الخدمة مااشتغلتش في وقتها، والصوت اشتغل من التطبيق نفسه',
    );
  });

  test('الصوت مااشتغلش خالص', () {
    expect(adhanPlaybackLabel('in-process-failed'), 'الصوت مااشتغلش خالص');
  });

  test('قيمة غريبة بتتعرض زي ما هي', () {
    expect(adhanPlaybackLabel('weird'), 'weird');
  });
}
