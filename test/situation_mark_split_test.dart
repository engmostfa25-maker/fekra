// تقسيم جملة الإدخال الصوتي: العملية في الوصف، والوضع في علامة الموقف.
import 'package:fekra/features/people/person_ledger.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('بيقطع عند «قاعدين»', () {
    final r = splitSpokenSituation('سلفت أحمد 500 جنيه قاعدين على القهوة');
    expect(r.note, 'سلفت أحمد 500 جنيه');
    expect(r.mark, 'قاعدين على القهوة');
  });

  test('بيقطع عند «قدام»', () {
    final r = splitSpokenSituation('استلفت من محمود 300 جنيه قدام السوبر ماركت');
    expect(r.note, 'استلفت من محمود 300 جنيه');
    expect(r.mark, 'قدام السوبر ماركت');
  });

  test('«في الشغل» و«في البيت»', () {
    expect(splitSpokenSituation('دفعت لمحمد 200 جنيه في الشغل').mark, 'في الشغل');
    expect(splitSpokenSituation('سددت لسارة 150 جنيه في البيت').mark, 'في البيت');
  });

  test('اسم الشخص بيفضل جوه العلامة لو اتقال فيها', () {
    final r = splitSpokenSituation('سلفته 200 جنيه قاعدين مع أحمد');
    expect(r.note, 'سلفته 200 جنيه');
    expect(r.mark, 'قاعدين مع أحمد');
  });

  test('من غير وضع: العلامة فاضية والوصف زي ما هو', () {
    final r = splitSpokenSituation('سلفت أحمد 500 جنيه');
    expect(r.note, 'سلفت أحمد 500 جنيه');
    expect(r.mark, isNull);
  });

  test('«مع» لوحدها مش بداية وضع (عشان ما تقطعش اسم الشخص)', () {
    final r = splitSpokenSituation('سلفت معاذ 100 جنيه');
    expect(r.note, 'سلفت معاذ 100 جنيه');
    expect(r.mark, isNull);
  });

  test('الهمزات والتاء المربوطة بتتطابق', () {
    expect(splitSpokenSituation('سلفت احمد 500 جنيه قاعدين علي القهوه').mark,
        'قاعدين علي القهوه');
    expect(splitSpokenSituation('سددت لفاطمة 90 جنيه في الجامعة').mark,
        'في الجامعة');
  });

  test('جملة فاضية ما بتكسرش', () {
    final r = splitSpokenSituation('   ');
    expect(r.note, '');
    expect(r.mark, isNull);
  });

  test('لو الوضع هو الجملة كلها، مفيش تقسيم', () {
    final r = splitSpokenSituation('قاعدين على القهوة');
    expect(r.note, 'قاعدين على القهوة');
    expect(r.mark, isNull);
  });
}
