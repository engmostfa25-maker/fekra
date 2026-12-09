// ساعات العمل بترجع زي ما كانت بعد قفل الموبايل وفتحه.
//
// السبب: isBlankValue كانت بتعتبر أي صفر «فاضي»، والساعة 12 ص بتتخزن 0.
// فالدمج مع الحساب كان بيرجّع 9 (أو أي قيمة قديمة) من غير ما يكتب أي حاجة
// ولا يزوّد rev، فالتعديل كان بيختفي في أول sync بعد فتح التطبيق.
import 'package:fekra/features/sync/state_merge.dart';
import 'package:fekra/providers/fekra_provider.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

Map<String, dynamic> snap({
  int start = 9,
  int end = 17,
  int years = 3,
  int salary = 12000,
}) =>
    {
      'isGuest': false,
      'authProviderName': 'Google',
      'profile': {
        'fullName': 'مصطفى',
        'profession': 'مبرمج',
        'monthlySalary': salary,
        'workStartHour': start,
        'workEndHour': end,
        'yearsExperience': years,
        'workDays': ['الأحد', 'الإثنين', 'الثلاثاء', 'الأربعاء', 'الخميس'],
      },
      'settings': {'monthlyBudgetLimit': 15000, 'themeMode': 'light'},
      'transactions': <Map<String, dynamic>>[],
      'events': <Map<String, dynamic>>[],
      'people': <Map<String, dynamic>>[],
      'commitments': <Map<String, dynamic>>[],
      'goals': <Map<String, dynamic>>[],
    };

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final old = DateTime.utc(2026, 12, 1);
  final recent = DateTime.utc(2026, 12, 3);

  group('ساعة 0 (12 ص) بتتحفظ', () {
    test('لو ظبط البداية 12 ص، الحساب القديم (9) ما بيرجعهاش', () {
      final base = snap(start: 9);
      final local = snap(start: 0);
      final remote = snap(start: 9);
      final m = mergeSnapshots(
          local: local, remote: remote, base: base, localAt: recent, remoteAt: old);
      expect(m['profile']['workStartHour'], 0);
    });

    test('نفس الحالة على السيرفر: 0 أحدث بيكسب', () {
      final base = snap(start: 9);
      final local = snap(start: 9);
      final remote = snap(start: 0);
      final m = mergeSnapshots(
          local: local, remote: remote, base: base, localAt: old, remoteAt: recent);
      expect(m['profile']['workStartHour'], 0);
    });

    test('من غير baseline (أول sync على الجهاز)', () {
      final local = snap(start: 0);
      final remote = snap(start: 9);
      final m = mergeSnapshots(local: local, remote: remote, localAt: recent, remoteAt: old);
      expect(m['profile']['workStartHour'], 0);
    });

    test('النهاية 12 ص كمان', () {
      final base = snap(end: 17);
      final local = snap(end: 0);
      final remote = snap(end: 17);
      final m = mergeSnapshots(
          local: local, remote: remote, base: base, localAt: recent, remoteAt: old);
      expect(m['profile']['workEndHour'], 0);
    });

    test('سنين الخبرة 0 (خريج جديد) ما بترجعش 3', () {
      final base = snap(years: 3);
      final local = snap(years: 0);
      final remote = snap(years: 3);
      final m = mergeSnapshots(
          local: local, remote: remote, base: base, localAt: recent, remoteAt: old);
      expect(m['profile']['yearsExperience'], 0);
    });
  });

  group('قاعدة الصفر «فاضي» لسه شغالة في باقي الخانات', () {
    test('راتب 0 على الجهاز ما بيمسحش 12000 من الحساب', () {
      final local = snap(salary: 0);
      final remote = snap(salary: 12000);
      final m = mergeSnapshots(local: local, remote: remote, localAt: recent, remoteAt: old);
      expect(m['profile']['monthlySalary'], 12000);
    });

    test('ساعات عمل حقيقية بتتحدّث عادي', () {
      final base = snap(start: 9, end: 17);
      final local = snap(start: 11, end: 19);
      final remote = snap(start: 9, end: 17);
      final m = mergeSnapshots(
          local: local, remote: remote, base: base, localAt: recent, remoteAt: old);
      expect(m['profile']['workStartHour'], 11);
      expect(m['profile']['workEndHour'], 19);
    });
  });

  group('الحفظ مش مرهون بإعادة ضبط التنبيهات', () {
    test('لو التنبيهات وقعت، ساعات العمل بتتحفظ وبتفضل بعد إعادة التشغيل',
        () async {
      SharedPreferences.setMockInitialValues({});
      final n = FekraNotifier();
      await n.hydrateFromLocalAndDb();
      FekraNotifier.debugReminderFailure =
          () => throw StateError('reminder platform down');
      n.updateProfile(n.state.profile.copyWith(workStartHour: 11, workEndHour: 19));
      FekraNotifier.debugReminderFailure = null;
      await Future<void>.delayed(const Duration(milliseconds: 100));

      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString('fekra_app_state_v1') ?? '';
      expect(raw.contains('"workStartHour":11'), isTrue,
          reason: 'التعديل لازم يكون على الجهاز مش في الذاكرة بس');

      // «قفل وفتح»: كائن جديد بيقرا من التخزين المحلي.
      final again = FekraNotifier();
      await again.hydrateFromLocalAndDb();
      expect(again.state.profile.workStartHour, 11);
      expect(again.state.profile.workEndHour, 19);
    });
  });
}
