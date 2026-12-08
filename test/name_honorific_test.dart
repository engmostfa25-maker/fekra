import 'package:fekra/features/people/person_ledger.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('محمد is a name, not an honorific', () {
    expect(samePersonName('محمد سيد', 'سيد'), isFalse);
    expect(samePersonName('محمد أحمد إبراهيم الششتاوي', 'أحمد إبراهيم الششتاوي'), isFalse);
    expect(normalizePersonName('محمد سيد'), 'محمد سيد');
  });

  test('real honorifics are still stripped', () {
    expect(samePersonName('م. أحمد سيد', 'أحمد سيد'), isTrue);
    expect(samePersonName('المهندس أحمد سيد', 'أحمد سيد'), isTrue);
    expect(samePersonName('استاذ محمود', 'محمود'), isTrue);
  });

  test('the same person typed two ways is still one person', () {
    expect(samePersonName('مصطفى', 'مصطفى محمد'), isTrue);
    expect(samePersonName('أحمد', 'احمد'), isTrue);
    expect(samePersonName('فاطمة', 'فاطمه'), isTrue);
  });
}
