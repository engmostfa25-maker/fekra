import 'package:fekra/features/sync/state_merge.dart';
import 'package:flutter_test/flutter_test.dart';

/// الحساب زي ما هو على السيرفر.
Map<String, dynamic> account() => {
      'profile': {
        'fullName': 'مصطفي',
        'profession': 'مبرمج',
        'specialization': 'مبرمج',
        'monthlySalary': 12000,
        'targetSkill': 'البرجمه',
      },
      'settings': {'themeMode': 'light'},
      'events': [
        {'id': 'ev-1', 'title': 'موعد', 'isCompleted': false},
      ],
      'transactions': [
        {'id': 'tx-1', 'amount': 100, 'type': 'expense'},
      ],
      'people': [
        {'id': 'p-1', 'name': 'محمود', 'netBalance': 500},
      ],
      'commitments': [],
      'goals': [],
      'projects': [],
      'skills': [],
      'skillSteps': [],
      'templates': [],
      'goalPlans': [],
      'deleted': {},
    };

Map<String, dynamic> copy(Map<String, dynamic> m) =>
    Map<String, dynamic>.from(m);

void main() {
  final remoteAt = DateTime.utc(2026, 12, 8, 18);
  final localAt = remoteAt.add(const Duration(minutes: 10));

  test('اللي بيتسجل أوفلاين بيوصل للسحابة أول ما النت يرجع', () {
    // الجهاز نزل نسخة الحساب (baseline)، وبعدها النت قطع وسجل عمليتين وموعد.
    final base = account();
    final local = account();
    local['transactions'] = [
      ...(local['transactions'] as List),
      {'id': 'tx-offline-1', 'amount': 75, 'type': 'expense', 'note': 'أوفلاين'},
    ];
    local['events'] = [
      ...(local['events'] as List),
      {'id': 'ev-offline-1', 'title': 'موعد أوفلاين', 'isCompleted': false},
    ];
    local['people'] = [
      ...(local['people'] as List),
      {'id': 'p-offline-1', 'name': 'كريم', 'netBalance': -200},
    ];

    // النت رجع والسيرفر ما اتغيرش.
    final merged = mergeSnapshots(
      local: local,
      remote: account(),
      base: base,
      localAt: localAt,
      remoteAt: remoteAt,
    );

    final txIds = (merged['transactions'] as List).map((e) => e['id']).toSet();
    final evIds = (merged['events'] as List).map((e) => e['id']).toSet();
    final pIds = (merged['people'] as List).map((e) => e['id']).toSet();
    expect(txIds, containsAll(['tx-1', 'tx-offline-1']));
    expect(evIds, containsAll(['ev-1', 'ev-offline-1']));
    expect(pIds, containsAll(['p-1', 'p-offline-1']));

    // ومختلف عن نسخة السيرفر، يعني فعلاً محتاج كتابة (اللي بيعملها syncNow).
    expect(sameSnapshot(merged, account()), isFalse);
  });

  test('تعديل البروفايل أوفلاين ما بيضيعش', () {
    final base = account();
    final local = account();
    (local['profile'] as Map)['specialization'] = 'مهندس برمجيات';
    final merged = mergeSnapshots(
      local: local,
      remote: account(),
      base: base,
      localAt: localAt,
      remoteAt: remoteAt,
    );
    expect((merged['profile'] as Map)['specialization'], 'مهندس برمجيات');
  });

  test('لو السيرفر اتغير كمان، الاتنين بيفضلوا', () {
    final base = account();
    final local = account();
    local['transactions'] = [
      ...(local['transactions'] as List),
      {'id': 'tx-offline-2', 'amount': 40, 'type': 'expense'},
    ];
    final remote = account();
    remote['transactions'] = [
      ...(remote['transactions'] as List),
      {'id': 'tx-remote-2', 'amount': 60, 'type': 'income'},
    ];
    final merged = mergeSnapshots(
      local: local,
      remote: remote,
      base: base,
      localAt: localAt,
      remoteAt: remoteAt,
    );
    final ids = (merged['transactions'] as List).map((e) => e['id']).toSet();
    expect(ids, containsAll(['tx-1', 'tx-offline-2', 'tx-remote-2']));
  });

  test('ومفيش كتابة بتطلع ببروفايل فاضي في أي حالة من دول', () {
    final base = account();
    final local = copy(account());
    local['profile'] = {'fullName': '', 'profession': '', 'specialization': '', 'monthlySalary': 0};
    final merged = mergeSnapshots(
      local: local,
      remote: account(),
      base: base,
      localAt: localAt,
      remoteAt: remoteAt,
    );
    expect(wouldWipeProfile(merged, account()), isFalse);
    expect((merged['profile'] as Map)['specialization'], 'مبرمج');
  });
}
