import 'package:fekra/features/notifications/services/notification_diagnostics.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('مفيش تنبيه اتنشر', () {
    expect(adhanNotifiedLabel(null, null), isNull);
  });

  test('اسم الصلاة والساعة', () {
    expect(adhanNotifiedLabel(DateTime(2026, 12, 8, 5, 7), 'الفجر'), 'الفجر — 05:07');
  });

  test('من غير اسم بيعرض الساعة بس', () {
    expect(adhanNotifiedLabel(DateTime(2026, 12, 8, 18, 16), '  '), '18:16');
  });
}
