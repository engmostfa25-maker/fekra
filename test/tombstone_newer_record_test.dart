import 'package:fekra/features/sync/state_merge.dart';
import 'package:flutter_test/flutter_test.dart';

Map<String, dynamic> _snap(
  List<Map<String, dynamic>> events, {
  Map<String, String> deletedEvents = const {},
}) =>
    {
      'profile': {'fullName': 'مصطفي', 'profession': 'مبرمج'},
      'events': events,
      'transactions': [],
      'people': [],
      'commitments': [],
      'goals': [],
      'projects': [],
      if (deletedEvents.isNotEmpty) 'deleted': {'events': deletedEvents},
    };

void main() {
  // الـtombstone اتكتب الساعة 9:00، والسجل اتعدّل الساعة 10:00.
  const deletedAt = '2026-12-08T09:00:00.000Z';
  const newerThanDelete = '2026-12-08T10:00:00.000Z';
  const olderThanDelete = '2026-12-08T08:00:00.000Z';

  test('سجل أحدث من المسح بيفضل والـtombstone بيتشال', () {
    final local = _snap([
      {'id': 'e1', 'title': 'موعد عدّلته بعد المسح', 'updatedAt': newerThanDelete},
    ]);
    final remote = _snap(<Map<String, dynamic>>[], deletedEvents: {'e1': deletedAt});
    final merged = mergeSnapshots(
      local: local,
      remote: remote,
      base: null,
      localAt: DateTime.utc(2026, 12, 8, 10, 0, 0),
      remoteAt: DateTime.utc(2026, 12, 8, 11, 0, 0),
    );
    final events = (merged['events'] as List).cast<Map>();
    expect(events.map((e) => e['id']), contains('e1'),
        reason: 'سجل أحدث من المسح مينفعش يتمسح بسببه');
    final deleted = (merged['deleted'] as Map?)?['events'] as Map?;
    expect(deleted?.containsKey('e1') ?? false, isFalse,
        reason: 'الـtombstone القديم مبقاش سارٍ');
  });

  test('سجل أقدم من المسح بيتشال زي الأول', () {
    final local = _snap([
      {'id': 'e2', 'title': 'موعد قديم', 'updatedAt': olderThanDelete},
    ]);
    final remote = _snap(<Map<String, dynamic>>[], deletedEvents: {'e2': deletedAt});
    final merged = mergeSnapshots(
      local: local,
      remote: remote,
      base: null,
      localAt: DateTime.utc(2026, 12, 8, 10, 0, 0),
      remoteAt: DateTime.utc(2026, 12, 8, 11, 0, 0),
    );
    expect((merged['events'] as List), isEmpty);
  });

  test('السجل الأحدث وصل من الجهاز التاني والمسح محلي', () {
    final local = _snap(<Map<String, dynamic>>[], deletedEvents: {'e3': deletedAt});
    final remote = _snap([
      {'id': 'e3', 'title': 'اتعدّل على الموبايل التاني', 'updatedAt': newerThanDelete},
    ]);
    final merged = mergeSnapshots(
      local: local,
      remote: remote,
      base: null,
      localAt: DateTime.utc(2026, 12, 8, 8, 0, 0),
      remoteAt: DateTime.utc(2026, 12, 8, 11, 0, 0),
    );
    final events = (merged['events'] as List).cast<Map>();
    expect(events.map((e) => e['id']), contains('e3'));
    final deleted = (merged['deleted'] as Map?)?['events'] as Map?;
    expect(deleted?.containsKey('e3') ?? false, isFalse);
  });

  test('tombstone من غير وقت بيتحترم', () {
    final local = _snap([
      {'id': 'e4', 'title': 'موعد', 'updatedAt': newerThanDelete},
    ]);
    final remote = _snap(<Map<String, dynamic>>[], deletedEvents: {'e4': ''});
    final merged = mergeSnapshots(
      local: local,
      remote: remote,
      base: null,
      localAt: DateTime.utc(2026, 12, 8, 10, 0, 0),
      remoteAt: DateTime.utc(2026, 12, 8, 11, 0, 0),
    );
    expect((merged['events'] as List), isEmpty);
  });

  test('سجل مش بيقول وقته: الـtombstone بيكسب', () {
    final local = _snap([
      {'id': 'e5', 'title': 'موعد من غير وقت تعديل'},
    ]);
    final remote = _snap(<Map<String, dynamic>>[], deletedEvents: {'e5': deletedAt});
    final merged = mergeSnapshots(
      local: local,
      remote: remote,
      base: null,
      localAt: DateTime.utc(2026, 12, 8, 10, 0, 0),
      remoteAt: DateTime.utc(2026, 12, 8, 11, 0, 0),
    );
    expect((merged['events'] as List), isEmpty);
  });
}
