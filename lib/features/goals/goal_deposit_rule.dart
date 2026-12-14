import '../../core/money/money_out_rule.dart';

/// قاعدة إيداع في حصالة هدف: ممنوع أي إيداع يخلّي المتاح بالسالب.
///
/// نفس القاعدة العامة بتاعة كل خصم، بس بنص خاص بالإيداع في الهدف.
String? goalDepositError({
  required double amount,
  required double available,
  required String currency,
}) =>
    moneyOutError(
      amount: amount,
      available: available,
      currency: currency,
      what: 'تحجز',
    );
