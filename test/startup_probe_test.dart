// قياس الإقلاع: بيبدأ من main، ويسجّل أول فريم ولحظة اختفاء شاشة الإطلاق.
import 'package:fekra/core/services/startup_probe.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('أول فريم ولحظة الإطلاق بيتسجلوا بالمللي', () {
    StartupProbe.resetForTest();
    StartupProbe.start();
    StartupProbe.firstFrame();
    StartupProbe.introDone();
    final t = StartupProbe.timingForTest();
    expect(t['first_frame_ms'], isA<int>());
    expect(t['first_frame_ms'] as int, greaterThanOrEqualTo(0));
    expect(t['intro_ms'] as int, greaterThanOrEqualTo(0));
  });

  test('لو ما اتندهش، الأرقام تفضل -1 مش صفر', () {
    StartupProbe.resetForTest();
    final t = StartupProbe.timingForTest();
    expect(t['first_frame_ms'], -1);
    expect(t['intro_ms'], -1);
  });
}
