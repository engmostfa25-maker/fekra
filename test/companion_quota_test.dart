import 'package:flutter_test/flutter_test.dart';
import 'package:fekra/features/ai_companion/services/companion_chat_service.dart';

void main() {
  test('unlimited or missing quota parses to null', () {
    expect(CompanionQuota.fromJson({'unlimited': true}), isNull);
    expect(CompanionQuota.fromJson(null), isNull);
  });
  test('quota fields parse and clamp', () {
    final q = CompanionQuota.fromJson({'plan': 'x', 'allowance': 100, 'used': 99, 'remaining': -3, 'warning': true, 'exceeded': true})!;
    expect(q.allowance, 100);
    expect(q.remaining, 0);
    expect(q.warning, isTrue);
    expect(q.exceeded, isTrue);
  });
}
