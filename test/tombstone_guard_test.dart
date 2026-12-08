import 'package:fekra/features/sync/state_merge.dart';
import 'package:flutter_test/flutter_test.dart';

Map<String, dynamic> _snap(List<Map<String, dynamic>> events) => {
      'profile': {'fullName': 'مصطفي', 'profession': 'مبرمج'},
      'events': events,
      'transactions': [],
      'people': [],
      'commitments': [],
      'goals': [],
      'projects': [],
    };

List<Map<String, dynamic>> _events(int n) => List.generate(
      n,
      (i) => {'id': 'e$i', 'title': 'موعد $i', 'updatedAt': '2026-12-08T10:00:0${i % 10}.000Z'},
    );

void main() {
  test('سحب فاضي مش بيمسح المواعيد المحلية', () {
    final local = _snap(_events(5));
    final base = _snap(_events(5));
    final remote = _snap(<Map<String, dynamic>>[]);
    final merged = mergeSnapshots(
      local: local,
      remote: remote,
      base: base,
      localAt: DateTime.utc(2026, 12, 8, 10, 0, 0),
      remoteAt: DateTime.utc(2026, 12, 8, 11, 0, 0),
    );
    final events = (merged['events'] as List).cast<Map>();
    expect(events.length, 5, reason: 'مفيش مواعيد تتمدح');
    final deleted = (merged['deleted'] as Map?)?['events'] as Map?;
    expect(deleted ?? {}, isEmpty, reason: 'مفيش tombstones');
  });

  test('مسح عنصر واحد مقصود لسه بيوصل', () {
    final local = _snap(_events(5));
    final base = _snap(_events(5));
    final remote = _snap(_events(5)..removeAt(2));
    final merged = mergeSnapshots(
      local: local,
      remote: remote,
      base: base,
      localAt: DateTime.utc(2026, 12, 8, 10, 0, 0),
      remoteAt: DateTime.utc(2026, 12, 8, 11, 0, 0),
    );
    final deleted = (merged['deleted'] as Map?)?['events'] as Map?;
    expect(deleted, isNotNull);
    expect(deleted!.containsKey('e2'), isTrue);
  });
}
