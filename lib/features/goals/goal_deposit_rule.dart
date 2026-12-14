/// قاعدة إيداع في حصالة هدف: ممنوع أي إيداع يخلّي المتاح بالسالب.
///
/// المتاح في التطبيق = إجمالي الفلوس ناقص اللي محجوز في الأهداف. فإيداع أكبر
/// من المتاح بيخلّي الرقم بالسالب، وده اللي المستخدم شافه في المحفظة.
/// القاعدة هنا لوحدها عشان تتختبر من غير واجهة ولا قاعدة بيانات.
String? goalDepositError({
  required double amount,
  required double available,
  required String currency,
}) {
  if (amount <= 0) return 'المبلغ لازم يكون أكبر من صفر.';
  final free = available < 0 ? 0.0 : available;
  if (amount <= free) return null;
  final freeTxt = free.toStringAsFixed(0);
  final amountTxt = amount.toStringAsFixed(0);
  return 'المتاح معاك $freeTxt $currency، ومش هينفع تحجز $amountTxt $currency في الهدف. '
      'قلّل المبلغ أو سجّل دخل الأول.';
}
