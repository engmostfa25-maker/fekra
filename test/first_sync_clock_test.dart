// أول مزامنة على جهاز: ساعة الموبايل مش دليل. تعديل لسه حاصل لازم يكسب
// نسخة قديمة على السيرفر، حتى لو ساعة الجهاز متأخرة.
import 'package:fekra/features/sync/state_merge.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final localAt = DateTime.utc(2026, 12, 9, 15, 0); // ساعة الجهاز متأخرة
  final remoteAt = DateTime.utc(2026, 12, 9, 18, 30);

  Map<String, dynamic> local() => {
        'profile': {'fullName': 'مصطفي', 'specialization': 'مبرمج'},
        'settings': {'workStartHour': 11, 'workEndHour': 22},
      };

  Map<String, dynamic> remote() => {
        'profile': {'fullName': 'مصطفي', 'specialization': 'مبرمج'},
        'settings': {'workStartHour': 9, 'workEndHour': 17},
      };

  test('حفظ حصل بعد ما التطبيق فتح بيكسب نسخة السيرفر الأقدم', () {
    final merged = mergeSnapshots(
      local: local(),
      remote: remote(),
      base: null,
      localAt: localAt,
      remoteAt: remoteAt,
      localWrittenThisSession: true,
    );
    expect(merged['settings']['workStartHour'], 11);
    expect(merged['settings']['workEndHour'], 22);
  });

  test('من غير الحفظ ده، النسخة الأحدث على السيرفر هي اللي بتفضل', () {
    final merged = mergeSnapshots(
      local: local(),
      remote: remote(),
      base: null,
      localAt: localAt,
      remoteAt: remoteAt,
    );
    expect(merged['settings']['workStartHour'], 9);
    expect(merged['settings']['workEndHour'], 17);
  });
}
