// التصحيح على اقتراح مفتوح: «لأ مش بكرة، الجمعة» يعدّل نفس الاقتراح.
import 'package:fekra/features/ai_companion/services/offline_layer0.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('اليوم بيتغيّر والباقي بيفضل', () {
    final merged = applyCorrection('ميعاد دكتور بكرة الساعة 8', 'لأ مش بكرة، الجمعة');
    expect(merged, isNotNull);
    expect(merged, contains('الجمعة'));
    expect(merged, isNot(contains('بكرة')));
    expect(merged, contains('الساعة 8'));
  });

  test('الوقت بيتغيّر لوحده', () {
    final merged = applyCorrection('ميعاد دكتور بكرة الساعة 8', 'خليها الساعة 6');
    expect(merged, isNotNull);
    expect(merged, contains('الساعة 6'));
    expect(merged, contains('بكرة'));
  });

  test('المبلغ بيتغيّر بالرقم اللي بعد «مش»', () {
    final merged = applyCorrection('سجل مصروف 300 جنيه بنزين', 'لأ 200 مش 300');
    expect(merged, isNotNull);
    expect(merged, contains('200'));
    expect(merged, isNot(contains('300')));
  });

  test('يوم الشهر بيتغيّر', () {
    final merged = applyCorrection('ميعاد يوم 15 الساعة 10', 'لأ يوم 20');
    expect(merged, isNotNull);
    expect(merged, contains('يوم 20'));
    expect(merged, isNot(contains('يوم 15')));
  });

  test('الكلام العادي مش تصحيح', () {
    expect(isCorrection('تمام'), isFalse);
    expect(isCorrection('شكرا'), isFalse);
    expect(isCorrection('لأ مش بكرة، الجمعة'), isTrue);
    expect(applyCorrection('ميعاد بكرة', 'شكرا'), isNull);
  });
}
