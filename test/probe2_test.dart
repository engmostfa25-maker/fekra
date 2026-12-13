import 'package:fekra/features/ai_companion/services/offline_layer0.dart';
import 'package:fekra/core/utils/arabic_numbers.dart';
import 'package:flutter_test/flutter_test.dart';
void main() {
  test('probe', () {
    // ignore: avoid_print
    print('norm: ${digitsForSpokenNumbers('سجل 50 قهوة')}');
    final e = offlineLayer0('سجل 50 قهوة', {'first_name': 'م'});
    // ignore: avoid_print
    print('reply=${e?.reply} action=${e?.actionText}');
  });
}
