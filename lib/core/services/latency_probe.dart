import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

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
    _route = null;
    _usageId = null;
  }

  static String? _route;
  static String? _usageId;

  /// بيربط التيرن بسطر الاستخدام اللي السيرفر كتبه، عشان التوقيت يتكتب على
  /// نفس السطر بدل ما يتأجل للطلب اللي بعده.
  static void bindReply({String? route, String? usageId}) {
    if (route != null && route.isNotEmpty) _route = route;
    if (usageId != null && usageId.isNotEmpty) _usageId = usageId;
  }

  /// تيرن صوتي؟ (اتكلم قبل ما الطلب يخرج)
  static bool get isVoiceTurn => _marks.containsKey('end_of_speech');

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
  ///
  /// تيرن نصي مالوش stt ولا tts، فبدايته لحظة ما التيرن بدأ ونهايته لحظة ما
  /// الرد وصل. تيرن صوتي بدايته آخر الكلام ونهايته أول صوت.
  static String? finish() {
    final start = _marks.containsKey('end_of_speech')
        ? 'end_of_speech'
        : (_marks.containsKey('transcript')
            ? 'transcript'
            : (_marks.containsKey('turn_start') ? 'turn_start' : 'request_sent'));
    final end = _marks.containsKey('first_audio') ? 'first_audio' : 'reply_received';
    final stt = _delta('end_of_speech', 'transcript');
    final model = _delta('request_sent', 'reply_received');
    final tts = _delta('tts_start', 'first_audio');
    final total = _delta(start, end);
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
    _lastTurn = {
      if (stt != null) 'stt_ms': stt,
      if (model != null) 'model_ms': model,
      if (tts != null) 'tts_ms': tts,
      'total_ms': total,
      'voice': _marks.containsKey('end_of_speech'),
    };
    return line;
  }

  /// بيرفع توقيت التيرن على سطر الاستخدام بتاعه، في نفس التيرن.
  static Future<void> ship() async {
    final timing = _lastTurn;
    if (timing == null) return;
    _lastTurn = null;
    try {
      await Supabase.instance.client.functions.invoke(
        'companion-chat',
        body: {
          'timing_patch': {
            'usage_id': _usageId,
            'route': _route ?? 'text',
            'is_voice': timing['voice'] == true,
            'timing': timing,
          },
        },
      ).timeout(const Duration(seconds: 15));
      debugPrint('$_tag shipped route=${_route ?? "text"}');
    } catch (e) {
      debugPrint('$_tag ship failed: $e');
    }
  }

  static Map<String, dynamic>? _lastTurn;

  /// تفصيل آخر تيرن، مرة واحدة بس: بعد ما يتبعت بيتشال عشان ما يتكررش.
  static Map<String, dynamic>? takeLastTurn() {
    final t = _lastTurn;
    _lastTurn = null;
    return t;
  }
}
