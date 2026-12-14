// بيانات الدوا والدورة مابتترفعش للسحابة، ومابتتمسحش من الجهاز بعد الدمج.
import 'package:fekra/features/sync/state_merge.dart';
import 'package:flutter_test/flutter_test.dart';

Map<String, dynamic> snapshotWithHealth() => {
      'isGuest': false,
      'authProviderName': 'Google',
      'profile': {'fullName': 'مصطفى', 'profession': 'مبرمج', 'monthlySalary': 12000},
      'events': [
        {'id': 'e1', 'title': 'ميعاد'}
      ],
      'medications': {
        'plans': [
          {'id': 'med1', 'name': 'ميتفورمين', 'times': ['08:00'], 'taken': {'2026-12-14|08:00': 'x'}}
        ]
      },
      'cycle': {'lastStart': '2026-12-03T00:00:00.000', 'cycleLength': 28},
      'quranWird': {'enabled': true, 'cursorPage': 41},
    };

void main() {
  test('الدوا والدورة بيتشالوا قبل الرفع، والباقي بيفضل', () {
    final stripped = stripForUpload(snapshotWithHealth());
    expect(stripped.containsKey('medications'), isFalse);
    expect(stripped.containsKey('cycle'), isFalse);
    // اللي مش صحي بيفضل زي ما هو
    expect(stripped.containsKey('profile'), isTrue);
    expect(stripped.containsKey('events'), isTrue);
    expect(stripped.containsKey('quranWird'), isTrue);
    // مفاتيح الجهاز التانية بتتشال برضه
    expect(stripped.containsKey('isGuest'), isFalse);
  });

  test('الدمج مش بيمسح الدوا والدورة من الجهاز', () {
    final local = snapshotWithHealth();
    final remote = stripForUpload(snapshotWithHealth());
    final merged = mergeSnapshots(
      local: local,
      remote: remote,
      base: null,
      localAt: DateTime(2026, 12, 14, 10),
      remoteAt: DateTime(2026, 12, 14, 9),
      localWrittenThisSession: true,
    );
    expect(merged['medications'], isNotNull);
    expect((merged['medications'] as Map)['plans'], isNotEmpty);
    expect(merged['cycle'], isNotNull);
    expect((merged['cycle'] as Map)['cycleLength'], 28);
  });

  test('جهاز جديد من غير داتا مابياخدش داتا صحية من السيرفر (لأنها مش مرفوعة)', () {
    final remote = stripForUpload(snapshotWithHealth());
    final merged = mergeSnapshots(
      local: const {},
      remote: remote,
      base: null,
      localAt: DateTime(2026, 12, 14, 10),
      remoteAt: DateTime(2026, 12, 14, 11),
    );
    expect(merged.containsKey('medications'), isFalse);
    expect(merged.containsKey('cycle'), isFalse);
  });
}
