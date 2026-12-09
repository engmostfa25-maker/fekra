import 'package:flutter/foundation.dart';

/// قياس زمن رد المساعد الصوتي، مرحلة مرحلة.
///
/// الفكرة: علامة وقت عند كل نقطة، وفي الآخر سطر واحد بيتطبع في اللوج وبيبان
/// على الشاشة، عشان نقدر نقول الأرقام الحقيقية على موبايل المستخدم بدل التخمين.
class LatencyProbe {
  LatencyProbe._();

  static const String _tag = 'FekraLatency';

  /// آخر سطر مقروء/متنسخ للمستخدم.
  static final ValueNotifier<String?> lastLine = ValueNotifier<String?>(null);

  static final Map<String, int> _marks = <String, int>{};

  /// بداية تيرن جديد.
  static void reset() {
    _marks.clear();
    lastLine.value = null;
  }

  /// end_of_speech: ساب الزرار/خلص الكلام
  /// transcript: النص النهائي جاهز
  /// request_sent: الطلب خرج للسيرفر
  /// reply_received: الرد كامل وصل
  /// tts_start: بدأنا نجهّز الصوت
  /// first_audio: أول صوت طلع
  static void mark(String stage) {
    _marks[stage] = DateTime.now().millisecondsSinceEpoch;
  }

  static int? _delta(String from, String to) {
    final a = _marks[from];
    final b = _marks[to];
    if (a == null || b == null) return null;
    return b - a;
  }

  static bool get hasMarks => _marks.isNotEmpty;

  /// بيحسب الفروق، بيطبع سطر واحد، وبيحطه على الشاشة.
  static String? finish() {
    final start = _marks.containsKey('end_of_speech') ? 'end_of_speech' : 'transcript';
    final stt = _delta('end_of_speech', 'transcript');
    final model = _delta('request_sent', 'reply_received');
    final tts = _delta('tts_start', 'first_audio');
    final total = _delta(start, 'first_audio');
    if (total == null) return null;

    final parts = <String>[
      if (stt != null) 'stt=${stt}ms',
      if (model != null) 'gemini=${model}ms',
      if (tts != null) 'tts=${tts}ms',
      'total=${total}ms',
    ];
    final line = 'قياس الرد: ${parts.join('  ')}';
    lastLine.value = line;
    debugPrint('$_tag ${parts.join(' ')}');
    // بنحفظ التفصيل عشان يترفع مع الطلب اللي بعده: القياس بيكتمل بعد ما
    // الرد يوصل، فمستحيل يتبعت مع نفس الطلب.
    _lastTurn = {
      if (stt != null) 'stt_ms': stt,
      if (model != null) 'model_ms': model,
      if (tts != null) 'tts_ms': tts,
      'total_ms': total,
      'voice': _marks.containsKey('end_of_speech'),
    };
    return line;
  }

  static Map<String, dynamic>? _lastTurn;

  /// تفصيل آخر تيرن، مرة واحدة بس: بعد ما يتبعت بيتشال عشان ما يتكررش.
  static Map<String, dynamic>? takeLastTurn() {
    final t = _lastTurn;
    _lastTurn = null;
    return t;
  }
}
