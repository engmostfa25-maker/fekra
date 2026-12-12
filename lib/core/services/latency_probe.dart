import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// قياس زمن رد المساعد الصوتي، مرحلة مرحلة.
///
/// الفكرة: علامة وقت عند كل نقطة، وفي الآخر سطر واحد بيتطبع في اللوج وبيبان
/// على الشاشة، عشان نقدر نقول الأرقام الحقيقية على موبايل المستخدم بدل التخمين.
class LatencyProbe {
  LatencyProbe._();

  static const String _tag = 'FekraLatency';

  /// آخر سطر مقروء/متنسخ — للتطوير بس. في الريليز السطر ده مش بيتحسب أصلاً،
  /// عشان ما يتكتبش على شاشة المستخدم زي ما حصل.
  static final ValueNotifier<String?> lastLine = ValueNotifier<String?>(null);

  /// للاختبارات بس: بتخلي الاختبار يشوف الشكل اللي الريليز بيطلع بيه من غير
  /// ما نستنى build كامل. في الريليز السطر اللي تحت بيتشال وقت الـ compile.
  @visibleForTesting
  static bool hideReadoutsForTest = false;

  /// السطر بيتشاف ويتحسب في الـ debug بس.
  static bool get readoutsEnabled => kDebugMode && !hideReadoutsForTest;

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
            : (_marks.containsKey('turn_start')
                ? 'turn_start'
                : 'request_sent'));
    final end =
        _marks.containsKey('first_audio') ? 'first_audio' : 'reply_received';
    final stt = _delta('end_of_speech', 'transcript');
    final model = _delta('request_sent', 'reply_received');
    final tts = _delta('tts_start', 'first_audio');
    final total = _delta(start, end);
    if (total == null) return null;

    // نص السطر وصيغة الـ ms بيتقفلوا كلهم ورا kDebugMode، فمش بيتحطوا في
    // الـ build النهائي أصلاً. الأرقام نفسها بتفضل تتبعت للسيرفر تحت.
    if (kDebugMode) {
      final parts = <String>[
        if (stt != null) 'stt=${stt}ms',
        if (model != null) 'gemini=${model}ms',
        if (tts != null) 'tts=${tts}ms',
        'total=${total}ms',
      ];
      if (readoutsEnabled) {
        lastLine.value = 'قياس الرد: ${parts.join('  ')}';
      }
      debugPrint('$_tag ${parts.join(' ')}');
    }
    // نفس حقول الطلب + اللي عرفناه بعد الرد، عشان الـ patch ما يمسحش اللي
    // اتبعت جوه الطلب.
    _lastTurn = <String, dynamic>{
      ...preRequestTiming(),
      if (stt != null) 'stt_ms': stt,
      if (model != null) 'model_ms': model,
      if (tts != null) 'tts_ms': tts,
      'total_ms': total,
      'voice': _marks.containsKey('end_of_speech'),
    };
    // اللي بيتطبع/بيتعرض في التطوير بس؛ في الريليز بيرجع null ومفيش نص.
    return kDebugMode ? '${total}ms' : null;
  }

  /// بيرفع توقيت التيرن على سطر الاستخدام بتاعه، في نفس التيرن.
  static Future<void> ship() async {
    final timing = _lastTurn;
    if (timing == null) return;
    _lastTurn = null;
    final body = {
      'timing_patch': {
        'usage_id': _usageId,
        'route': _route ?? 'text',
        'is_voice': timing['voice'] == true,
        'timing': timing,
      },
    };
    // محاولة تانية بعد ثانية ونص: patch ضايع = رقم ضايع، والتيرن مش بيتكرر.
    for (var attempt = 0; attempt < 2; attempt++) {
      try {
        await Supabase.instance.client.functions
            .invoke('companion-chat', body: body)
            .timeout(const Duration(seconds: 15));
        debugPrint('$_tag shipped route=${_route ?? "text"}');
        return;
      } catch (e) {
        debugPrint('$_tag ship failed (attempt ${attempt + 1}): $e');
        if (attempt == 0) {
          await Future<void>.delayed(const Duration(milliseconds: 1500));
        }
      }
    }
  }

  static Map<String, dynamic>? _lastTurn;

  /// اللي معروف قبل ما الطلب يخرج: leg الـ stt في التيرن الصوتي، والوقت اللي
  /// قعد قبل الطلب. بيروح جوه الطلب نفسه عشان يتكتب على نفس السطر حتى لو
  /// الـ patch اللي بعد الرد ما وصلش. أرقام ومسارات بس، مفيش كلام المستخدم.
  static Map<String, dynamic> preRequestTiming() {
    final stt = _delta('end_of_speech', 'transcript');
    final started = _marks['end_of_speech'] ?? _marks['turn_start'];
    final sent = _marks['request_sent'];
    return <String, dynamic>{
      if (stt != null) 'stt_ms': stt,
      if (started != null && sent != null) 'pre_request_ms': sent - started,
      'voice': isVoiceTurn,
      if (started != null) 'turn_started_at': started,
    };
  }

  /// تفصيل آخر تيرن، مرة واحدة بس: بعد ما يتبعت بيتشال عشان ما يتكررش.
  static Map<String, dynamic>? takeLastTurn() {
    final t = _lastTurn;
    _lastTurn = null;
    return t;
  }
}
