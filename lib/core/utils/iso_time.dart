/// تحويل نص وقت جاي من برّه (موديل، Supabase، إدج فانكشن) لساعة الجهاز.
///
/// السيرفر والموديل بيرجّعوا الوقت أحياناً بـ "+02:00" أو "Z".
/// DateTime.parse بتحوّل النص ده للحظة UTC، فلما الشاشة تطبع الساعة بتطبع
/// ساعة UTC بدل ساعة المستخدم: مستخدم القاهرة كان بيشوف 10:05 ص بدل 12:05.
/// toLocal() بترجّع الساعة لساعة الجهاز، ولو النص أصلاً محلي (من غير أوفست)
/// مابتغيّرش حاجة.
DateTime? parseIsoLocal(Object? raw) {
  final text = raw?.toString().trim() ?? '';
  if (text.isEmpty) return null;
  return DateTime.tryParse(text)?.toLocal();
}
