/// بوابة الكلام اللي جاي من المايك: نفس الكلام ما يتبعتش مرتين.
///
/// المتعرّف بيرجّع النتيجة النهائية أكتر من مرة، وبيعيد آخر نتيجة لما السماع
/// يبدأ من جديد. من غير البوابة دي الكلام الواحد بيتحوّل لتيرنين: رسالتين
/// للمستخدم في الشات، وردّين، وأول رد بيرجّع إجابة اللي قبلها (لأن السياق
/// اللي راح للموديل فيه السؤال مرتين).
class UtteranceDedupe {
  UtteranceDedupe({this.window = const Duration(seconds: 8)});

  /// المدة اللي جواها نفس النص بيتحسب تكرار.
  final Duration window;

  String? _last;
  DateTime? _lastAt;

  /// true لو النص ده نفسه اتبعت قبل كده جوه [window].
  bool isRepeat(String text, {DateTime? now}) {
    final key = keyOf(text);
    if (key.isEmpty) return true;
    final at = _lastAt;
    if (key != _last || at == null) return false;
    return (now ?? DateTime.now()).difference(at) < window;
  }

  /// بيسجّل النص كآخر كلام اتبعت. بينده قبل الإرسال مباشرة، عشان النسخة
  /// التانية اللي بتوصل في نفس اللحظة تتلقط.
  void markSent(String text, {DateTime? now}) {
    final key = keyOf(text);
    if (key.isEmpty) return;
    _last = key;
    _lastAt = now ?? DateTime.now();
  }

  /// مفتاح المقارنة: مسافات زيادة أو سطر جديد ما يخلّوش نفس الجملة تتعدى.
  static String keyOf(String text) => text.trim().replaceAll(RegExp(r'\s+'), ' ');
}
