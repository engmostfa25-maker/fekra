// توقيت التيرن: تيرن نصي بعد تيرن صوتي لازم يتقاس ويتحسب نصي، والبداية هي
// أول علامة في التيرن مش المحاولة الأخيرة.
import 'package:fekra/core/services/latency_probe.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  setUp(() {
    LatencyProbe.staleMs = 60000;
    LatencyProbe.beginTurn(voice: true);
  });

  test('تيرن صوتي: الفروق بتتحسب والـ stt موجود', () {
    LatencyProbe.mark('end_of_speech');
    LatencyProbe.mark('transcript');
    LatencyProbe.mark('turn_start');
    LatencyProbe.mark('request_sent');
    LatencyProbe.mark('reply_received');
    expect(LatencyProbe.isVoiceTurn, isTrue);
    final t = LatencyProbe.takeLastTurnAfterFinishForTest();
    expect(t, isNotNull);
    expect(t!['voice'], isTrue);
    expect(t['total_ms'], isNotNull);
  });

  test('تيرن نصي بعد تيرن صوتي ما يورثش علاماته', () {
    // تيرن كتابة: بيتعلن بنوعه من أول لحظة، مش من علامة سايبة.
    LatencyProbe.beginTurn(voice: false);
    LatencyProbe.staleMs = 1;
    LatencyProbe.mark('end_of_speech');
    LatencyProbe.mark('transcript');
    // بنستنى شوية عشان العلامات تبقى قديمة
    final until = DateTime.now().add(const Duration(milliseconds: 5));
    while (DateTime.now().isBefore(until)) {}
    LatencyProbe.mark('turn_start');
    LatencyProbe.mark('request_sent');
    LatencyProbe.mark('reply_received');
    expect(LatencyProbe.isVoiceTurn, isFalse,
        reason: 'التيرن ده نصي: مفيش كلام في نفس التيرن');
    final t = LatencyProbe.takeLastTurnAfterFinishForTest();
    expect(t, isNotNull);
    expect(t!['voice'], isFalse);
    expect(t['total_ms'], isNotNull);
  });

  test('turn_start التانية في نفس التيرن ما بتغيّرش البداية', () {
    LatencyProbe.mark('turn_start');
    final first = LatencyProbe.marksForTest()['turn_start'];
    final until = DateTime.now().add(const Duration(milliseconds: 3));
    while (DateTime.now().isBefore(until)) {}
    LatencyProbe.mark('turn_start');
    expect(LatencyProbe.marksForTest()['turn_start'], first);
  });
}
