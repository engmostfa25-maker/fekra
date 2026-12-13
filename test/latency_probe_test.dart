// أرقام التيرن: اللي بيتبعت جوه الطلب، واللي بيتبعت بعد الرد.
import 'package:fekra/core/services/latency_probe.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  setUp(LatencyProbe.reset);

  test('تيرن نصي: pre_request وبعده total', () {
    LatencyProbe.mark('turn_start');
    LatencyProbe.mark('request_sent');
    final pre = LatencyProbe.preRequestTiming();
    expect(pre['voice'], isFalse);
    expect(pre.containsKey('pre_request_ms'), isTrue);
    expect(pre.containsKey('stt_ms'), isFalse);

    LatencyProbe.mark('reply_received');
    final line = LatencyProbe.finish();
    expect(line, isNotNull);
    final t = LatencyProbe.takeLastTurn()!;
    expect(t['total_ms'], isA<int>());
    expect(t['voice'], isFalse);
    expect(t['model_ms'], isA<int>());
    expect(t.containsKey('tts_ms'), isFalse);
  });

  test('تيرن صوتي: stt وtts وtotal', () {
    LatencyProbe.beginTurn(voice: true);
    LatencyProbe.mark('end_of_speech');
    LatencyProbe.mark('transcript');
    final pre = LatencyProbe.preRequestTiming();
    expect(pre['voice'], isTrue);
    expect(pre['stt_ms'], isA<int>());

    LatencyProbe.mark('request_sent');
    LatencyProbe.mark('reply_received');
    LatencyProbe.mark('tts_start');
    LatencyProbe.mark('first_audio');
    LatencyProbe.finish();
    final t = LatencyProbe.takeLastTurn()!;
    expect(t['voice'], isTrue);
    expect(t['stt_ms'], isA<int>());
    expect(t['model_ms'], isA<int>());
    expect(t['tts_ms'], isA<int>());
    expect(t['total_ms'], isA<int>());
  });

  test('الطلب بيشيل أربع حقول بالظبط، كلها أرقام أو boolean', () {
    LatencyProbe.mark('end_of_speech');
    LatencyProbe.mark('transcript');
    LatencyProbe.mark('request_sent');
    final pre = LatencyProbe.preRequestTiming();
    expect(pre.keys.toSet(), {'voice', 'stt_ms', 'pre_request_ms', 'turn_started_at'});
    for (final v in pre.values) {
      expect(v is int || v is bool, isTrue, reason: 'قيمة مش رقم: $v');
    }
  });

  test('تيرن نصي: الطلب من غير stt', () {
    LatencyProbe.mark('turn_start');
    LatencyProbe.mark('request_sent');
    final pre = LatencyProbe.preRequestTiming();
    expect(pre.keys.toSet(), {'voice', 'pre_request_ms', 'turn_started_at'});
    for (final v in pre.values) {
      expect(v is int || v is bool, isTrue, reason: 'قيمة مش رقم: $v');
    }
  });

  test('مفيش كلام ولا نص في الحمولة', () {
    LatencyProbe.mark('end_of_speech');
    LatencyProbe.mark('transcript');
    LatencyProbe.mark('request_sent');
    LatencyProbe.mark('reply_received');
    LatencyProbe.mark('tts_start');
    LatencyProbe.mark('first_audio');
    LatencyProbe.finish();
    final t = LatencyProbe.takeLastTurn()!;
    expect(t.keys.toSet(), {
      'voice', 'turn_started_at', 'stt_ms', 'pre_request_ms',
      'model_ms', 'tts_ms', 'total_ms',
    });
    // أي نص في الحمولة معناه إن كلام المستخدم اتسرب. مفيش غير أرقام وboolean.
    for (final v in t.values) {
      expect(v is int || v is bool, isTrue, reason: 'قيمة مش رقم: $v');
    }
  });
}
