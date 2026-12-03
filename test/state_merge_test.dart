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
}
