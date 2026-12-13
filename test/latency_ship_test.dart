import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:fekra/core/services/latency_probe.dart';

void main() {
  test('تيرن نصي بيطلع توقيت كامل من غير stt ولا tts', () {
    LatencyProbe.reset();
    LatencyProbe.mark('turn_start');
    LatencyProbe.mark('request_sent');
    LatencyProbe.mark('reply_received');
    final line = LatencyProbe.finish();
    expect(line, isNotNull);
    final timing = LatencyProbe.takeLastTurn();
    expect(timing, isNotNull);
    expect(timing!['total_ms'], isA<int>());
    expect(timing['model_ms'], isA<int>());
    expect(timing['voice'], false);
    expect(timing.containsKey('stt_ms'), false);
    expect(timing.containsKey('tts_ms'), false);
  });

  test('تيرن صوتي بيكمّل لحد أول صوت', () {
    LatencyProbe.beginTurn(voice: true);
    LatencyProbe.mark('end_of_speech');
    LatencyProbe.mark('transcript');
    LatencyProbe.mark('request_sent');
    LatencyProbe.mark('reply_received');
    LatencyProbe.mark('tts_start');
    LatencyProbe.mark('first_audio');
    expect(LatencyProbe.isVoiceTurn, true);
    expect(LatencyProbe.finish(), isNotNull);
    final timing = LatencyProbe.takeLastTurn()!;
    expect(timing['voice'], true);
    expect(timing['stt_ms'], isA<int>());
    expect(timing['tts_ms'], isA<int>());
    expect(timing['total_ms'], isA<int>());
  });

  test('التوقيت بيتبعت في نفس التيرن، مش معلّق للطلب اللي بعده', () {
    final service = File('lib/features/ai_companion/services/companion_chat_service.dart').readAsStringSync();
    final probe = File('lib/core/services/latency_probe.dart').readAsStringSync();
    final voice = File('lib/features/voice_call/services/voice_call_reminder_service.dart').readAsStringSync();
    // التيرن النصي: بيخلص ويشحن هنا.
    expect(service.contains('LatencyProbe.finish()'), true);
    expect(service.contains('LatencyProbe.ship()'), true);
    // مفيش تأجيل للطلب اللي بعده.
    expect(service.contains('takeLastTurn()'), false);
    // اللي بيروح جوه الطلب هو اللي معروف قبل الرد بس (stt والوقت قبل الطلب)،
    // والباقي بيتبعت بعد الرد على نفس السطر.
    expect(service.contains("'client_timing': LatencyProbe.preRequestTiming()"), true);
    expect(probe.contains('preRequestTiming'), true);
    // التيرن الصوتي: بيشحن بعد أول صوت.
    expect(voice.contains('LatencyProbe.ship()'), true);
    // الشحن بيروح على مسار التوقيت اللي بيعدّل نفس السطر.
    expect(probe.contains("'timing_patch'"), true);
    expect(probe.contains("'usage_id'"), true);
  });

  test('السيرفر بيملأ server_ms و model_ms لكل مسار وبيستخدم السطر اللي اتعمل', () {
    final fn = File('supabase/functions/companion-chat/index.ts').readAsStringSync();
    expect(fn.contains('timing_patch'), true);
    expect(fn.contains('resolvedModelMs'), true);
    expect(fn.contains('Prefer: "return=representation"'), true);
    expect(fn.contains('usage_id: lastUsageId'), true);
  });
}
