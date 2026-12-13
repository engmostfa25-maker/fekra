import 'package:fekra/core/utils/arabic_numbers.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('الأرقام المنطوقة', () {
    expect(digitsForSpokenNumbers('صرفت خمسين جنيه'), 'صرفت 50 جنيه');
    expect(digitsForSpokenNumbers('قبضت ألفين ومية'), 'قبضت 2100');
    expect(digitsForSpokenNumbers('دفعت تلات تلاف'), 'دفعت 3000');
    expect(digitsForSpokenNumbers('مية وعشرين جنيه'), '120 جنيه');
    expect(digitsForSpokenNumbers('خمسة وتلاتين'), '35');
    expect(digitsForSpokenNumbers('عشرين'), '20');
    expect(digitsForSpokenNumbers('ألفين'), '2000');
    expect(digitsForSpokenNumbers('ميتين على الحاجة'), '200 على الحاجة');
  });
  test('الكلام العادي مايتغيرش', () {
    expect(digitsForSpokenNumbers('عندي ميعاد بكرة'), 'عندي ميعاد بكرة');
    expect(digitsForSpokenNumbers('روحت الشغل'), 'روحت الشغل');
    expect(digitsForSpokenNumbers('كلمت سارة'), 'كلمت سارة');
  });
  test('أرقام مع كلام حواليها', () {
    expect(digitsForSpokenNumbers('صرفت خمسة وتلاتين على القهوة وتلاتين على الساندوتش'),
        'صرفت 35 على القهوة 30 على الساندوتش');
  });
}
