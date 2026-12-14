// إعادة تمثيل الجمل اللي ميرا غلطت فيها، قبل وبعد.
import 'package:flutter_test/flutter_test.dart';
import 'package:fekra/features/ai_companion/services/chat_intent.dart';
import 'package:fekra/features/ai_companion/services/offline_layer0.dart';

void main() {
  final ctx = <String, dynamic>{
    'first_name': 'مصطفى',
    'spent_today': 120,
    'available_balance': 3400,
    'days_until_salary': 12,
    'spent_this_month': 5200,
    'top_categories_this_month': [
      {'category': 'أكل', 'amount': 2000}
    ],
    'person_focus': {
      'name': 'محمود منصور',
      'net_balance': 20000,
      'movements': [],
    },
  };
  const turns = [
    'تقدر تبعتي له وتساب',
    'النهارده ايه جاري دخان 100 جنيه',
    'سجل 100 جنيه شغل كاميرات ايراد',
  ];
  test('print', () {
    for (final t in turns) {
      final r = offlineLayer0(t, ctx);
      // ignore: avoid_print
      print('TURN|$t|INTENT=${classifyChatIntent(t).name}|'
          'REPLY=${r == null ? '<للموديل>' : r.reply}|'
          'ACTION=${r == null ? '-' : r.actionText}');
    }
  });
}
