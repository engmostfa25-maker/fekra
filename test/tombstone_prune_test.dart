import 'package:fekra/features/sync/state_merge.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final accountAt = DateTime.utc(2026, 12, 8, 18, 16, 50);

  test('tombstone قديم والحساب مابقاش فاكره بيتشال', () {
    final kept = pruneStaleTombstones(
      local: {
        'events': {'e1': '2026-12-08T17:16:43.154Z', 'e2': '2026-12-08T17:16:43.155Z'},
      },
      remoteDeleted: const {},
      remoteUpdatedAt: accountAt,
    );
    expect(kept, isEmpty, reason: 'الحساب اتصحّح، يبقى مفيش حاجة تحجب العناصر');
  });

  test('tombstone الحساب لسه معتبره محذوف بيتحترم', () {
    final kept = pruneStaleTombstones(
      local: {
        'events': {'e1': '2026-12-08T17:16:43.154Z'},
      },
      remoteDeleted: {
        'events': {'e1': '2026-12-08T17:16:43.154Z'},
      },
      remoteUpdatedAt: accountAt,
    );
    expect(kept['events']?['e1'], isNotNull);
  });

  test('tombstone أحدث من آخر تحديث للحساب بيتحترم', () {
    final kept = pruneStaleTombstones(
      local: {
        'events': {'e9': '2026-12-08T19:00:00.000Z'},
      },
      remoteDeleted: const {},
      remoteUpdatedAt: accountAt,
    );
    expect(kept['events']?['e9'], isNotNull, reason: 'لسه جديد، ممكن ميكونش اترفع');
  });

  test('من غير تاريخ تحديث للحساب مفيش شيل', () {
    final local = {'events': {'e1': '2026-12-08T17:16:43.154Z'}};
    expect(pruneStaleTombstones(local: local, remoteDeleted: const {}, remoteUpdatedAt: null), local);
  });
}
