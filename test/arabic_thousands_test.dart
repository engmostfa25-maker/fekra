import 'package:fekra/core/utils/arabic_numbers.dart';
import 'package:flutter_test/flutter_test.dart';
void main() {
  test('thousands', () {
    for (final c in {
      '20 الف جنيه': '20000 جنيه',
      'ال 20 الف جنيه': 'ال 20000 جنيه',
      '٢٠ ألف': '20000',
      '5 ك': '5000',
      'خمسة الف': '5000',
      'تلات تلاف': '3000',
      'ألفين ومية': '2100',
      '3 مليون': '3000000',
      '5000 جنيه': '5000 جنيه',
      'مية وعشرين': '120',
      'نص مليون': '500000',
      'ربع مليون': '250000',
      'نص الف': '500',
      'نص مليون جنيه': '500000 جنيه',
    }.entries) {
      expect(digitsForSpokenNumbers(c.key), c.value, reason: c.key);
    }
  });
}
