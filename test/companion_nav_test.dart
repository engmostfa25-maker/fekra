import 'package:flutter_test/flutter_test.dart';
import 'package:fekra/features/ai_companion/companion_nav.dart';

void main() {
  String? r(String s) => matchCompanionNav(s)?.route;

  test('opens tools by spoken sentence', () {
    expect(r('افتح المحفظة'), '/wallet');
    expect(r('وريني مواعيدي'), '/calendar');
    expect(r('وديني للأهداف'), '/goals');
    expect(r('عايز اشوف الديون'), '/people');
    expect(r('افتح الإعدادات'), '/settings');
    expect(r('روح للمذاكرة'), '/student-hub');
    expect(r('افتحلي المهارات'), '/skills');
  });

  test('actions and chat are never treated as navigation', () {
    expect(r('صرفت 50 على الغدا'), isNull);
    expect(r('ضيف ميعاد بكرة الساعة 5'), isNull);
    expect(r('كان يومي طويل'), isNull);
    expect(r('المحفظة'), isNull); // no verb
  });

  test('every tool is reachable and has a label', () {
    for (final t in kCompanionTools) {
      expect(t.label.isNotEmpty && t.route.startsWith('/'), true);
    }
  });
}
