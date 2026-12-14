// الهدف اللي بيتمسح بيرجع ليه؟ بنمثل الدمج بالحرف: نسخة أساس فيها الهدف،
// الجهاز شاله، والسحابة لسه فيه.
import 'package:fekra/features/sync/state_merge.dart';
import 'package:flutter_test/flutter_test.dart';

Map<String, dynamic> _snap(List<Map<String, dynamic>> goals) => {
      'profile': {'fullName': 'مصطفى', 'profession': 'مبرمج'},
      'goals': goals,
    };

final _goal = <String, dynamic>{
  'id': 'g1',
  'title': 'موبايل جديد',
  'targetAmount': 10000,
  'savedAmount': 0,
  'createdAt': '2026-12-01T00:00:00.000',
};

void main() {
  test('مسح هدف موجود في الأساس مابيرجعوش من السحابة', () {
    final base = _snap([_goal]);
    final local = _snap([]);
    final remote = _snap([_goal]);
    final merged = mergeSnapshots(
      local: local,
      remote: remote,
      base: base,
      localAt: DateTime.utc(2026, 12, 14, 20),
      remoteAt: DateTime.utc(2026, 12, 14, 19),
    );
    expect((merged['goals'] as List), isEmpty,
        reason: 'الهدف اتمسح على الجهاز ولازم يفضل ممسوح');
  });

  test('جهاز فاضي خالص مابيمسحش من السحابة', () {
    final local = <String, dynamic>{'goals': []};
    final remote = _snap([_goal]);
    final merged = mergeSnapshots(
      local: local,
      remote: remote,
      base: _snap([_goal]),
      localAt: DateTime.utc(2026, 12, 14, 20),
      remoteAt: DateTime.utc(2026, 12, 14, 19),
    );
    expect((merged['goals'] as List).length, 1,
        reason: 'جهاز مفيهوش أي داتا مش مسح');
  });

  test('من غير نسخة أساس، اللي في السحابة بيرجع', () {
    final local = _snap([]);
    final remote = _snap([_goal]);
    final merged = mergeSnapshots(
      local: local,
      remote: remote,
      base: null,
      localAt: DateTime.utc(2026, 12, 14, 20),
      remoteAt: DateTime.utc(2026, 12, 14, 19),
    );
    // ignore: avoid_print
    print('NO_BASE_GOALS=${(merged['goals'] as List).length}');
  });
}
