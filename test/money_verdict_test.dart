// «ما تهوّلش وما تلطّفش»: الحكم على وضع الفلوس بيتحسب من الأرقام، والاختبار
// بيغطي الاتجاهين: مزنوق وأرقامه سليمة، وسليم وأرقامه فيها نقص.
import 'package:fekra/features/ai_companion/services/money_verdict.dart';
import 'package:fekra/features/ai_companion/services/companion_gates.dart';
import 'package:fekra/features/ai_companion/services/offline_layer0.dart';
import 'package:flutter_test/flutter_test.dart';

Map<String, dynamic> _ctx({
  double salary = 12000,
  double commitments = 4000,
  double balance = 6500,
  double spent = 1500,
  double income = 0,
}) =>
    {
      'first_name': 'مصطفي',
      'currency': 'EGP',
      'monthly_salary': salary,
      'monthly_commitments_total': commitments,
      'available_balance': balance,
      'spent_this_month': spent,
      'income_this_month': income,
    };

const _softeners = [
  'بسيطة',
  'بسيطه',
  'مش مشكلة',
  'مش مشكله',
  'متقلقش',
  'مفيش مشكلة',
  'ولا يهمك',
  'كلها هتتحل',
];

void main() {
  test('مزنوق وأرقامه سليمة: مفيش تهويل', () {
    final ctx = _ctx();
    final hit = offlineLayer0('أنا مزنوق خالص ومفيش معايا', ctx);
    expect(hit, isNotNull);
    final reply = hit!.reply;
    // لازم يعرض الأرقام، وميقولش إنه في مشكلة.
    expect(reply.contains('12000'), isTrue);
    expect(reply.contains('4000'), isTrue);
    expect(reply.contains('ناقص'), isFalse);
    expect(moneyVerdict(ctx).kind, MoneyVerdictKind.ok);
  });

  test('أرقامه فيها نقص: مفيش تلطيف', () {
    final ctx = _ctx(commitments: 14000, balance: -500);
    final v = moneyVerdict(ctx);
    expect(v.kind, MoneyVerdictKind.shortfall);
    expect(v.sentence.contains('ناقص'), isTrue);
    expect(v.sentence.contains('2000'), isTrue); // 14000 - 12000
    for (final w in _softeners) {
      expect(v.sentence.contains(w), isFalse, reason: 'مينفعش «$w»');
    }
    final hit = offlineLayer0('أنا مزنوق', ctx);
    expect(hit!.reply.contains('ناقص'), isTrue);
  });

  test('أرقام ناقصة: بيقول الناقص إيه بدل ما يخمّن', () {
    final v = moneyVerdict({'currency': 'EGP', 'monthly_salary': 0});
    expect(v.kind, MoneyVerdictKind.unknown);
    expect(v.sentence.contains('الدخل الشهري'), isTrue);
  });

  test('فاضل قليل بعد الالتزامات: مش نقص، بس مفيش فسحة', () {
    final v = moneyVerdict(_ctx(commitments: 11500));
    expect(v.kind, MoneyVerdictKind.tight);
    expect(v.sentence.contains('مفيش نقص'), isTrue);
    expect(v.sentence.contains('مفيش فسحة'), isTrue);
  });

  gatesTests();
}

// البوابات: نفس القاعدتين، على أي رد بيتكتب (محلي أو من الموديل).
void gatesTests() {
  test('بوابة G5: رد بيلطّف وأرقامه فيها نقص بيتبدّل بالحساب', () {
    final v = moneyVerdict(_ctx(commitments: 14000, balance: -500));
    final out = applyCompanionGates(
      draft: 'بسيطة يا مصطفي، مش مشكلة وهتعدي.',
      results: const [],
      moneyVerdictForTurn: v,
    );
    expect(out.replaced, isTrue);
    expect(out.violations.first.gate, 'G5');
    expect(out.text.contains('ناقص'), isTrue);
  });

  test('بوابة G6: رد بيهوّل وأرقامه سليمة بيتبدّل بالحساب', () {
    final v = moneyVerdict(_ctx());
    final out = applyCompanionGates(
      draft: 'أنت مزنوق ومش هتقدر تكمل الشهر.',
      results: const [],
      moneyVerdictForTurn: v,
    );
    expect(out.replaced, isTrue);
    expect(out.violations.first.gate, 'G6');
    expect(out.text.contains('12000'), isTrue);
  });

  test('رد مطابق لأرقامه بيفضل زي ما هو', () {
    final v = moneyVerdict(_ctx(commitments: 14000, balance: -500));
    final out = applyCompanionGates(
      draft: 'دخلك 12000 والتزاماتك 14000، يعني ناقص 2000.',
      results: const [],
      moneyVerdictForTurn: v,
    );
    // G1 (أرقام من غير سطر) بوابة تانية؛ المهم إن بوابات الفلوس معدّتش.
    expect(out.violations.any((v) => v.gate == 'G5' || v.gate == 'G6'), isFalse);
  });
}
