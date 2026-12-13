import 'dart:async';

/// هل نعيد إرسال التيرن تلقائيًا بعد ما فشل؟
///
/// إعادة الإرسال بتبعت الطلب تاني. لو الطلب الأول وصل السيرفر واتحسب وبس
/// الرد اتأخر (تايم آوت)، التانية بتخلّي الموديل يرد مرتين وتتحسب مرتين،
/// والمستخدم بيشوف ردّين على رسالة واحدة. فبنعيد بس لما يكون الفشل حصل قبل
/// ما الطلب يوصل: فشل اتصال أو شبكة مقطوعة.
bool shouldRetryTurn(Object error) {
  // الطلب راح والرد اتأخر: ممكن يكون اتنفّذ عند السيرفر.
  if (error is TimeoutException) return false;
  // أي رد جاي من الفنكشن نفسها (٥٠٣، ٥٠٠، حد الرسايل...) معناه الطلب وصل
  // واتنفّذ. الخدمة نفسها بتعمل محاولتها الساكتة على ٥٠٣.
  final name = error.runtimeType.toString();
  if (name.contains('FunctionException')) return false;
  if (name.contains('TimeoutException')) return false;
  return true;
}
