import 'package:fekra/features/sync/state_merge.dart';
import 'package:flutter_test/flutter_test.dart';

/// نسخة من صف حساب الاختبار على السيرفر (نفس اللي اتزرع فعليًا).
Map<String, dynamic> accountSnapshot() => {
      '_v': 2,
      'hideBalances': false,
      'isGuest': false,
      'authProviderName': 'email',
      'profile': {
        'fullName': 'حساب اختبار المزامنة',
        'profession': 'محاسب',
        'currency': 'ج.م',
        'monthlySalary': 9000,
        'salaryDay': 28,
        'isFreelance': false,
        'workDays': ['الأحد', 'الإثنين', 'الثلاثاء', 'الأربعاء', 'الخميس'],
        'workStartHour': 9,
        'workEndHour': 17,
        'targetSkill': 'Excel',
        'vacationStudyMinutes': 90,
        'avatarUrl': null,
        'specialization': 'محاسبة',
        'graduationYear': 2022,
        'yearsExperience': 3,
        'cvPath': null,
        'cvFileName': null,
        'educationStage': 'جامعة',
      },
      'settings': {'themeMode': 'light', 'monthlyBudgetLimit': 15000},
      'vault': {'enabled': false},
      'events': [
        {'id': 'ev-test-1', 'title': 'موعد دكتور أسنان', 'isCompleted': false},
        {'id': 'ev-test-2', 'title': 'جلسة مذاكرة Excel', 'isCompleted': false},
      ],
      'transactions': [
        {'id': 'tx-test-1', 'type': 'expense', 'amount': 250, 'category': 'طعام وشراب'},
        {'id': 'tx-test-2', 'type': 'income', 'amount': 3000, 'category': 'فريلانس'},
      ],
      'people': [
        {'id': 'p-test-1', 'name': 'محمود منصور', 'netBalance': 500, 'openingBalance': 0},
      ],
      'commitments': [],
      'goals': [],
      'projects': [],
      'skills': [],
      'skillSteps': [],
      'templates': [],
      'goalPlans': [],
      'offlineVoiceLogs': [],
      'muslim': {},
      'deleted': {},
    };

/// تثبيت جديد: مفيش أي حاجة على الجهاز.
Map<String, dynamic> freshDevice() => {
      'isGuest': false,
      'profile': {'fullName': '', 'profession': '', 'specialization': '', 'monthlySalary': 0},
      'settings': {'themeMode': 'light'},
      'events': [],
      'transactions': [],
      'people': [],
      'commitments': [],
      'goals': [],
      'projects': [],
      'skills': [],
      'skillSteps': [],
      'templates': [],
      'goalPlans': [],
    };

void main() {
  final remoteAt = DateTime.utc(2026, 12, 8, 18, 1, 35);
  final longAgo = DateTime.utc(2020);

  test('تثبيت جديد: كل الأقسام بترجع من الحساب', () {
    final m = mergeSnapshots(
      local: freshDevice(),
      remote: accountSnapshot(),
      localAt: longAgo,
      remoteAt: remoteAt,
    );

    final p = m['profile'] as Map;
    expect(p['fullName'], 'حساب اختبار المزامنة');
    expect(p['specialization'], 'محاسبة');
    expect(p['graduationYear'], 2022);
    expect(p['yearsExperience'], 3);
    expect((m['events'] as List).length, 2);
    expect((m['transactions'] as List).length, 2);
    expect((m['people'] as List).length, 1);
  });

  test('خروج ودخول على نفس الجهاز: مفيش حاجة بتضيع', () {
    // الجهاز زامن قبل كده (عنده baseline) وبعده اتسجل خروج ودخول.
    final base = accountSnapshot();
    final local = accountSnapshot();
    final m = mergeSnapshots(
      local: local,
      remote: accountSnapshot(),
      base: base,
      localAt: remoteAt.add(const Duration(minutes: 5)),
      remoteAt: remoteAt,
    );
    expect((m['events'] as List).length, 2);
    expect((m['transactions'] as List).length, 2);
    expect((m['people'] as List).length, 1);
    expect((m['profile'] as Map)['specialization'], 'محاسبة');
  });

  test('جهاز رجع للقيم الافتراضية: الحساب ما بيتمسحش (السيناريو اللي حصل)', () {
    final base = accountSnapshot();
    final local = freshDevice();
    final m = mergeSnapshots(
      local: local,
      remote: accountSnapshot(),
      base: base,
      localAt: remoteAt.add(const Duration(minutes: 5)),
      remoteAt: remoteAt,
    );
    expect((m['profile'] as Map)['specialization'], 'محاسبة');
    expect((m['profile'] as Map)['fullName'], 'حساب اختبار المزامنة');
    expect((m['events'] as List).length, 2);
    expect((m['people'] as List).length, 1);
    // والبوابة الأخيرة كمان مش هتسمح برفع بروفايل فاضي فوق ده.
    expect(wouldWipeProfile(m, accountSnapshot()), isFalse);
  });
}
