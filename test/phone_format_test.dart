import 'package:fekra/features/auth/services/phone_format.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('normalizes Egyptian mobiles', () {
    expect(EgyptPhone.normalize('01012345678'), '+201012345678');
    expect(EgyptPhone.normalize('+20 101 234 5678'), '+201012345678');
    expect(EgyptPhone.normalize('201112345678'), '+201112345678');
    expect(EgyptPhone.normalize('00201212345678'), '+201212345678');
    expect(EgyptPhone.normalize('01512345678'), '+201512345678');
  });
  test('rejects bad numbers', () {
    expect(EgyptPhone.normalize(''), isNull);
    expect(EgyptPhone.normalize('0101234567'), isNull);
    expect(EgyptPhone.normalize('01312345678'), isNull);
    expect(EgyptPhone.normalize('0221234567'), isNull);
    expect(EgyptPhone.normalize('+14155550123'), isNull);
  });
  test('display format', () {
    expect(EgyptPhone.display('+201012345678'), '0101 234 5678');
  });
}
