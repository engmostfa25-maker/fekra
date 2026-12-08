import 'package:fekra/core/format/signed_money.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('الرقم الموجب زي ما هو', () {
    expect(formatAmount(12000), '12000');
  });
  test('الرقم السالب بين علامتي عزل عشان الناقص يفضل على شماله', () {
    expect(formatAmount(-20643), '\u2066-20643\u2069');
  });
  test('الصفر مش سالب', () {
    expect(formatAmount(0), '0');
  });
}
