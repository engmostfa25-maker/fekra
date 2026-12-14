// جملة طويلة بالصوت لازم تفضل كاملة: كل جزء جديد بيتضاف مش بيستبدل.
import 'package:fekra/core/utils/transcript_append.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('الجزء الجديد بيتضاف على القديم', () {
    expect(appendTranscript('', 'الجملة الأولى'), 'الجملة الأولى');
    expect(appendTranscript('الجملة الأولى', 'وبعدها التانية'),
        'الجملة الأولى وبعدها التانية');
  });

  test('جزء فاضي مابيمسحش اللي موجود', () {
    expect(appendTranscript('الكلام اللي اتقال', ''), 'الكلام اللي اتقال');
    expect(appendTranscript('الكلام اللي اتقال', '   '), 'الكلام اللي اتقال');
  });

  test('جملة ١٠ كلمات + سكتة + جملة تانية: الاتنين بيفضلوا', () {
    var text = '';
    for (final seg in [
      'عايز أسجل مصروف أكل النهارده خمسين جنيه',
      'وكمان دخان ماية جنيه',
      'ده غير البنزين',
    ]) {
      text = appendTranscript(text, seg);
    }
    expect(text, startsWith('عايز أسجل مصروف أكل'));
    expect(text, contains('دخان ماية جنيه'));
    expect(text, endsWith('ده غير البنزين'));
    expect(text.split(' ').length, greaterThan(10));
  });
}
