/// قاعدة واحدة لكل خصم في التطبيق: ممنوع أي عملية تخلّي المتاح أقل من صفر.
///
/// المتاح = إجمالي الفلوس ناقص اللي محجوز في الأهداف. القاعدة هنا لوحدها عشان
/// تتختبر من غير واجهة ولا قاعدة بيانات، وتتستخدم من كل مسار بيخصم: مصاريف،
/// أقساط، جمعية، دروس، وأهداف.
///
/// مثال اللي المستخدم طلبه بالحرف: «عليك قسط للتليفون ١٠٠٠٠ جنيه، والفلوس اللي
/// معاك ١٠٠٠ جنيه، وعايز تسحب الفلوس كلها مرة واحدة — ده غلط». فالعملية
/// بتترفض، والرسالة بتقول الرقمين وتقترح البديل.
String? moneyOutError({
  required double amount,
  required double available,
  required String currency,
  String what = 'العملية',
}) {
  if (amount <= 0) return 'المبلغ لازم يكون أكبر من صفر.';
  final free = available < 0 ? 0.0 : available;
  if (amount <= free) return null;
  final freeTxt = free.toStringAsFixed(0);
  final amountTxt = amount.toStringAsFixed(0);
  return 'المتاح معاك $freeTxt $currency، ومش هينفع $what بـ$amountTxt $currency. '
      'قلّل المبلغ أو سجّل دخل الأول.';
}
