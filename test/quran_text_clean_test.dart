// النص القرآني والأذكار لازم يطلعوا من غير علامات الوقف والنجوم.
import 'dart:convert';
import 'dart:io';

import 'package:fekra/core/arabic_text.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('مفيش علامات وقف في أي آية بعد التنضيف', () {
    final raw = File('assets/quran/quran_pages.json').readAsStringSync();
    final map = jsonDecode(raw) as Map<String, dynamic>;
    final ayahs = map['ayahs'] as List;
    expect(ayahs.length, 6236);

    var rawMarks = 0;
    var dirtyAfterClean = 0;
    for (final row in ayahs) {
      final text = (row as List)[4].toString();
      for (final rune in text.runes) {
        if (kQuranMarks.runes.contains(rune)) rawMarks++;
      }
      final clean = cleanQuranText(text);
      for (final rune in clean.runes) {
        if (kQuranMarks.runes.contains(rune)) dirtyAfterClean++;
      }
      expect(clean.contains('*'), isFalse);
    }
    // المصدر فيه علامات فعلًا، والتنضيف بيشيلها كلها
    expect(rawMarks, greaterThan(1000));
    expect(dirtyAfterClean, 0);
  });

  test('الحروف والتشكيل بيفضلوا زي ما هم', () {
    const ayah = 'قُلْ هُوَ ٱللَّهُ أَحَدٌ۞';
    expect(cleanQuranText(ayah), 'قُلْ هُوَ ٱللَّهُ أَحَدٌ');
    expect(cleanQuranText('قَلِيلًاۖ مِّنْهُمْ'), 'قَلِيلًا مِّنْهُمْ');
  });

  test('نجمة الأذكار بتتشال', () {
    final raw = File('assets/azkar/morning_evening.json').readAsStringSync();
    final list = (jsonDecode(raw) as Map)['items'] as List;
    expect(list, isNotEmpty);
    for (final item in list) {
      final text = cleanAzkarText((item as Map)['text'].toString());
      expect(text.contains('*'), isFalse);
      expect(text.contains('  '), isFalse);
    }
  });
}
