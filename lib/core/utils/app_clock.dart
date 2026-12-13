/// الساعة اللي الكود بيقرأ منها الوقت الحالي.
///
/// في التطبيق دي `DateTime.now` زي ما هي. الاختبارات بتثبّتها على وقت
/// محدد، عشان «الساعة 8» و«بكرة» يطلعوا نفس النتيجة في أي ساعة يتشغّل
/// فيها الاختبار، بدل ما تعتمد على الساعة اللي اتكتبت فيه.
library;

class AppClock {
  AppClock._();

  /// الوقت الحالي. الافتراضي هو ساعة الجهاز.
  static DateTime Function() now = DateTime.now;

  /// الوقت الحالي كقيمة جاهزة.
  static DateTime get current => now();

  /// بيرجّع الساعة لساعة الجهاز (بعد ما الاختبار يخلص).
  static void reset() => now = DateTime.now;

  /// يثبّت الساعة على وقت واحد في الاختبارات.
  static void freezeAt(DateTime fixed) => now = () => fixed;
}
