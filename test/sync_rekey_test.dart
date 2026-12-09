// تغيير مفتاح السجل مش مسح: نفس العنوان ونفس وقت البداية بمفتاح جديد.
// ده اللي حصل مع «زياره دكتور» و«مشوار» في ٩ ديسمبر.
import 'package:fekra/features/sync/state_merge.dart';
import 'package:flutter_test/flutter_test.dart';

Map<String, dynamic> _event(String id, String title, String start, {bool? done}) => {
      'id': id,
      'title': title,
      'startTime': start,
      'type': 'personal',
      if (done != null) 'isCompleted': done,
    };

Map<String, dynamic> _snap(List<dynamic> events, {List<dynamic>? transactions}) => {
      '_v': 2,
      'events': events,
      'transactions': transactions ?? const [],
    };

void main() {
  final localAt = DateTime.utc(2026, 12, 9, 12, 50);
  final remoteAt = DateTime.utc(2026, 12, 9, 12, 49);

  test('سجل اتغيّر مفتاحه بيفضل موجود ومفيش tombstone', () {
    const oldId = '1796774792645694';
    const newId = '7ac92b09-c851-4f6e-a541-f4d8bf64537d';
    final local = _snap([_event(oldId, 'مشوار', '2026-12-09T14:07:00.000', done: true)]);
    final remote = _snap([_event(newId, 'مشوار', '2026-12-09T14:07:00.000')]);
    final base = _snap([_event(oldId, 'مشوار', '2026-12-09T14:07:00.000')]);

    final merged = mergeSnapshots(
      local: local,
      remote: remote,
      base: base,
      localAt: localAt,
      remoteAt: remoteAt,
    );

    final events = (merged['events'] as List).cast<Map>();
    expect(events.length, 1, reason: 'السجل مايتكررش');
    expect(events.first['id'], newId, reason: 'بيفضل تحت المفتاح الجديد');
    expect(events.first['title'], 'مشوار');
    expect(events.first['startTime'], '2026-12-09T14:07:00.000');
    expect(events.first['isCompleted'], isTrue, reason: 'الحقول اللي عندنا بتتكمّل');

    final tombstones = (merged['deleted'] as Map?)?['events'] as Map?;
    expect(tombstones == null || !tombstones.containsKey(oldId), isTrue,
        reason: 'تغيير المفتاح مش مسح');
  });

  test('سجل مش موجود في الحساب ومفيش له نسخة بمفتاح تاني = مسح حقيقي', () {
    const goneId = '1796780664367016';
    final local = _snap([
      _event(goneId, 'زياره دكتور', '2026-12-09T03:45:00.000'),
      _event('7ac92b09-c851-4f6e-a541-f4d8bf64537d', 'مشوار', '2026-12-09T14:07:00.000'),
    ]);
    final remote = _snap([
      _event('33d33168-ba17-426b-86ac-e4a52a5f50f3', 'موعد دكتور أسنان', '2026-12-08T12:00:00.000'),
    ]);
    final base = _snap([
      _event(goneId, 'زياره دكتور', '2026-12-09T03:45:00.000'),
      _event('7ac92b09-c851-4f6e-a541-f4d8bf64537d', 'مشوار', '2026-12-09T14:07:00.000'),
    ]);

    final merged = mergeSnapshots(
      local: local,
      remote: remote,
      base: base,
      localAt: localAt,
      remoteAt: remoteAt,
    );

    final tombstones = (merged['deleted'] as Map?)?['events'] as Map?;
    expect(tombstones, isNotNull);
    expect(tombstones!.containsKey(goneId), isTrue, reason: 'المسح الحقيقي بيفضل متسجل');
    final ids = (merged['events'] as List).cast<Map>().map((e) => e['id']).toList();
    expect(ids, isNot(contains(goneId)));
  });

  test('قوايم تانية زي الفلوس بتتحترم زي الأول (مسح = tombstone)', () {
    final local = _snap(
      const [],
      transactions: [
        {'id': 'tx-old', 'description': 'قهوة', 'amount': 20, 'date': '2026-12-09T09:00:00.000'},
      ],
    );
    final remote = _snap(
      const [],
      transactions: [
        {'id': 'tx-new', 'description': 'قهوة', 'amount': 20, 'date': '2026-12-09T09:00:00.000'},
      ],
    );
    final base = _snap(
      const [],
      transactions: [
        {'id': 'tx-old', 'description': 'قهوة', 'amount': 20, 'date': '2026-12-09T09:00:00.000'},
      ],
    );

    final merged = mergeSnapshots(
      local: local,
      remote: remote,
      base: base,
      localAt: localAt,
      remoteAt: remoteAt,
    );

    final tombstones = (merged['deleted'] as Map?)?['transactions'] as Map?;
    expect(tombstones, isNotNull);
    expect(tombstones!.containsKey('tx-old'), isTrue);
  });

  test('لو الحساب فاضي خالص مفيش tombstone على أي حاجة', () {
    const id = '1796774792645694';
    final local = _snap([_event(id, 'مشوار', '2026-12-09T14:07:00.000')]);
    final remote = _snap(const []);
    final base = _snap([_event(id, 'مشوار', '2026-12-09T14:07:00.000')]);

    final merged = mergeSnapshots(
      local: local,
      remote: remote,
      base: base,
      localAt: localAt,
      remoteAt: remoteAt,
    );

    final ids = (merged['events'] as List).cast<Map>().map((e) => e['id']).toList();
    expect(ids, contains(id), reason: 'النسخة الناقصة مش مسح');
    final tombstones = (merged['deleted'] as Map?)?['events'] as Map?;
    expect(tombstones == null || !tombstones.containsKey(id), isTrue);
  });
}
