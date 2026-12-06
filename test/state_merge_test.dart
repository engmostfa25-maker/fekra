import 'package:flutter_test/flutter_test.dart';
import 'package:fekra/features/sync/state_merge.dart';

Map<String, dynamic> st({
  String name = 'منى',
  List<Map<String, dynamic>> tx = const [],
  List<Map<String, dynamic>> ev = const [],
  bool isPro = false,
  double budget = 15000,
}) =>
    {
      'isGuest': false,
      'authProviderName': 'Google',
      'profile': {'fullName': name},
      'settings': {'monthlyBudgetLimit': budget, 'isPro': isPro, 'themeMode': 'light'},
      'transactions': tx,
      'events': ev,
      'people': <Map<String, dynamic>>[],
      'commitments': <Map<String, dynamic>>[],
      'goals': <Map<String, dynamic>>[],
    };

void main() {
  final old = DateTime.utc(2026, 12, 1);
  final recent = DateTime.utc(2026, 12, 3);

  test('lists are united by id, nothing is lost', () {
    final local = st(tx: [{'id': 'a', 'amount': 10}]);
    final remote = st(tx: [{'id': 'b', 'amount': 20}]);
    final m = mergeSnapshots(local: local, remote: remote, localAt: old, remoteAt: recent);
    expect((m['transactions'] as List).map((e) => e['id']).toSet(), {'a', 'b'});
  });

  test('same id: newer snapshot wins', () {
    final local = st(ev: [{'id': 'e1', 'isCompleted': false}]);
    final remote = st(ev: [{'id': 'e1', 'isCompleted': true}]);
    final newerRemote = mergeSnapshots(local: local, remote: remote, localAt: old, remoteAt: recent);
    expect((newerRemote['events'] as List).single['isCompleted'], true);
    final newerLocal = mergeSnapshots(local: local, remote: remote, localAt: recent, remoteAt: old);
    expect((newerLocal['events'] as List).single['isCompleted'], false);
  });

  test('empty remote never wipes local', () {
    final local = st(tx: [{'id': 'a'}]);
    final remote = st(name: '');
    final m = mergeSnapshots(local: local, remote: remote, localAt: old, remoteAt: recent);
    expect((m['transactions'] as List).length, 1);
    expect(m['profile']['fullName'], 'منى');
  });

  test('empty local takes remote but keeps device-local keys', () {
    final local = st(name: '', isPro: true);
    final remote = st(tx: [{'id': 'x'}], budget: 9000);
    final m = mergeSnapshots(local: local, remote: remote, localAt: recent, remoteAt: old);
    expect((m['transactions'] as List).length, 1);
    expect(m['settings']['monthlyBudgetLimit'], 9000);
    expect(m['settings']['isPro'], true);
  });

  test('device-local keys stay local on a normal merge', () {
    final local = st(isPro: true, tx: [{'id': 'a'}]);
    final remote = st(isPro: false, budget: 7000, tx: [{'id': 'b'}]);
    final m = mergeSnapshots(local: local, remote: remote, localAt: old, remoteAt: recent);
    expect(m['settings']['isPro'], true);
    expect(m['settings']['monthlyBudgetLimit'], 7000);
  });

  test('stripForUpload removes device-local keys', () {
    final u = stripForUpload(st(isPro: true));
    expect(u.containsKey('isGuest'), false);
    expect((u['settings'] as Map).containsKey('isPro'), false);
    expect((u['settings'] as Map)['monthlyBudgetLimit'], 15000);
  });

  test('merge is idempotent', () {
    final local = st(tx: [{'id': 'a'}]);
    final remote = st(tx: [{'id': 'b'}]);
    final m1 = mergeSnapshots(local: local, remote: remote, localAt: old, remoteAt: recent);
    final m2 = mergeSnapshots(local: m1, remote: remote, localAt: recent, remoteAt: recent);
    expect((m2['transactions'] as List).length, 2);
  });

  group('reinstall and sign-in', () {
    // What a fresh install looks like right after Google sign-in: the name is
    // filled in, everything else is still the default.
    Map<String, dynamic> freshInstall({String name = 'محمد نزار'}) => {
          'isGuest': false,
          'authProviderName': 'google',
          'profile': {
            'fullName': name,
            'profession': '',
            'currency': 'ج.م',
            'monthlySalary': 0,
            'salaryDay': 1,
          },
          'settings': {'monthlyBudgetLimit': 15000, 'themeMode': 'light'},
          'transactions': <Map<String, dynamic>>[],
          'events': <Map<String, dynamic>>[],
          'people': <Map<String, dynamic>>[],
          'commitments': <Map<String, dynamic>>[],
          'goals': <Map<String, dynamic>>[],
          'projects': <Map<String, dynamic>>[],
        };

    Map<String, dynamic> account() => {
          'isGuest': false,
          'profile': {
            'fullName': 'محمد نزار',
            'profession': 'مهندس',
            'currency': 'ج.م',
            'monthlySalary': 12000,
            'salaryDay': 28,
          },
          'settings': {'monthlyBudgetLimit': 9000, 'themeMode': 'dark'},
          'transactions': [
            {'id': 't1', 'amount': 250, 'type': 'expense'},
          ],
          'events': <Map<String, dynamic>>[],
          'people': <Map<String, dynamic>>[],
          'commitments': <Map<String, dynamic>>[],
          'goals': [
            {'id': 'g1', 'title': 'لابتوب', 'targetAmount': 40000},
          ],
          'projects': [
            {'id': 'p1', 'title': 'موقع', 'totalAmount': 8000},
          ],
        };

    test('a fresh install never replaces the account copy', () {
      final m = mergeSnapshots(
        local: freshInstall(),
        remote: account(),
        base: null,
        localAt: recent,
        remoteAt: old,
      );
      expect((m['profile'] as Map)['monthlySalary'], 12000);
      expect((m['profile'] as Map)['profession'], 'مهندس');
      expect((m['profile'] as Map)['fullName'], 'محمد نزار');
      expect((m['settings'] as Map)['themeMode'], 'dark');
      expect((m['settings'] as Map)['monthlyBudgetLimit'], 9000);
      expect((m['transactions'] as List).single['id'], 't1');
      expect((m['goals'] as List).single['id'], 'g1');
      expect((m['projects'] as List).single['id'], 'p1');
    });

    test('a brand-new phone with nothing on it takes the account whole', () {
      final m = mergeSnapshots(
        local: <String, dynamic>{},
        remote: account(),
        base: null,
        localAt: old,
        remoteAt: old,
      );
      expect((m['profile'] as Map)['monthlySalary'], 12000);
      expect((m['transactions'] as List).length, 1);
      expect((m['projects'] as List).length, 1);
    });

    test('a guest who signs in later keeps both sides', () {
      final guest = {
        'isGuest': true,
        'profile': {'fullName': 'محمد', 'monthlySalary': 5000},
        'settings': {'monthlyBudgetLimit': 15000},
        'transactions': [
          {'id': 'g1', 'amount': 100},
        ],
        'events': <Map<String, dynamic>>[],
        'people': <Map<String, dynamic>>[],
        'commitments': <Map<String, dynamic>>[],
        'goals': <Map<String, dynamic>>[],
      };
      final m = mergeSnapshots(
        local: guest,
        remote: account(),
        base: null,
        localAt: recent,
        remoteAt: old,
      );
      final ids = (m['transactions'] as List).map((e) => e['id']).toSet();
      expect(ids, {'g1', 't1'});
      // The value the person typed on this phone is kept.
      expect((m['profile'] as Map)['monthlySalary'], 5000);
      // What only the account had is filled in.
      expect((m['profile'] as Map)['profession'], 'مهندس');
      expect((m['goals'] as List).single['id'], 'g1');
    });

    test('a second phone with a baseline keeps the other phone\'s edit', () {
      final base = account();
      final local = account();
      final remote = account()..['profile'] = {
        ...(account()['profile'] as Map<String, dynamic>),
        'monthlySalary': 15000,
      };
      final m = mergeSnapshots(
        local: local,
        remote: remote,
        base: base,
        localAt: recent,
        remoteAt: recent,
      );
      expect((m['profile'] as Map)['monthlySalary'], 15000);
    });

    test('a deletion on one phone does not come back from the other', () {
      final base = {
        'profile': {'fullName': 'س'},
        'events': [
          {'id': 'e1', 'title': 'قديم'},
          {'id': 'e2', 'title': 'باقي'},
        ],
        'transactions': <Map<String, dynamic>>[],
      };
      final local = {
        'profile': {'fullName': 'س'},
        'events': [
          {'id': 'e2', 'title': 'باقي'},
        ],
        'transactions': <Map<String, dynamic>>[],
      };
      final remote = {
        'profile': {'fullName': 'س'},
        'events': [
          {'id': 'e1', 'title': 'قديم'},
          {'id': 'e2', 'title': 'باقي'},
        ],
        'transactions': <Map<String, dynamic>>[],
      };
      final m = mergeSnapshots(
        local: local,
        remote: remote,
        base: base,
        localAt: recent,
        remoteAt: old,
      );
      final ids = (m['events'] as List).map((e) => e['id']).toSet();
      expect(ids, {'e2'});
      expect(((m['deleted'] as Map)['events'] as Map).containsKey('e1'), true);
    });

    test('a device-local key is never taken from the cloud', () {
      final m = mergeSnapshots(
        local: {
          ...freshInstall(),
          'settings': {
            'monthlyBudgetLimit': 15000,
            'themeMode': 'light',
            'appLockEnabled': true,
            'appLockMethod': 'بصمة',
          },
        },
        remote: account(),
        base: null,
        localAt: recent,
        remoteAt: old,
      );
      expect((m['settings'] as Map)['appLockEnabled'], true);
      expect((m['settings'] as Map)['themeMode'], 'dark');
    });
  });
}
