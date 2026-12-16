// متى نسأل عن الصلاحية: مرة، وبعد الرفض مرة تانية بس في تنبيه جديد.
import 'package:fekra/features/notifications/notification_permissions.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('ممنوحة: مش بنسأل', () {
    expect(
      NotificationPermissions.shouldAsk(
          alreadyAsked: false, granted: true, isNewReminder: true, deniedBefore: true),
      isFalse,
    );
  });

  test('أول مرة وناقصة: بنسأل', () {
    expect(
      NotificationPermissions.shouldAsk(
          alreadyAsked: false, granted: false, isNewReminder: false, deniedBefore: false),
      isTrue,
    );
  });

  test('اتسأل قبل كده ورفض، وفتح عادي: مش بنسأل', () {
    expect(
      NotificationPermissions.shouldAsk(
          alreadyAsked: true, granted: false, isNewReminder: false, deniedBefore: true),
      isFalse,
    );
  });

  test('اتسأل ورفض، وعمل تنبيه جديد: فرصة تانية واحدة', () {
    expect(
      NotificationPermissions.shouldAsk(
          alreadyAsked: true, granted: false, isNewReminder: true, deniedBefore: true),
      isTrue,
    );
  });

  test('اتسأل قبل كده ومرفضش صراحة (مثلاً قفلها بعدين): مش بنزن', () {
    expect(
      NotificationPermissions.shouldAsk(
          alreadyAsked: true, granted: false, isNewReminder: true, deniedBefore: false),
      isFalse,
    );
  });
}
