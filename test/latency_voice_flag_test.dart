import 'package:fekra/core/services/latency_probe.dart';
import 'package:flutter_test/flutter_test.dart';

/// القاعدة اللي اتكسرت: نوع التيرن بيتحدد من اللي بدأه، مش من علامة سايبة من
/// التيرن اللي قبله. تيرن كتابة جاي بعد تيرن صوتي بأقل من دقيقة كان بيتحسب
/// صوتي، فالتوقيت بتاعه ما كانش بيتبعت خالص، وسطور الموديل فضلت من غير قياس.
void main() {
  test('تيرن كتابة بعد تيرن صوتي مبيتحولش لصوتي', () {
    LatencyProbe.beginTurn(voice: true);
    LatencyProbe.mark('end_of_speech');
    expect(LatencyProbe.isVoiceTurn, isTrue);

    LatencyProbe.beginTurn(voice: false);
    expect(LatencyProbe.isVoiceTurn, isFalse,
        reason: 'العلامة القديمة مش المفروض تحدد نوع التيرن الجديد');
  });

  test('تيرن كتابة بيطلع بتوقيت كامل من غير أي رجل صوت', () {
    LatencyProbe.beginTurn(voice: false);
    LatencyProbe.mark('turn_start');
    LatencyProbe.mark('request_sent');
    LatencyProbe.mark('reply_received');
    final line = LatencyProbe.finish();
    expect(line, isNotNull, reason: 'تيرن نصي لازم يقدر يقيس نفسه');
  });

  test('تيرن صوتي بيتقاس من آخر الكلام لأول صوت', () {
    LatencyProbe.beginTurn(voice: true);
    LatencyProbe.mark('end_of_speech');
    LatencyProbe.mark('transcript');
    LatencyProbe.mark('request_sent');
    LatencyProbe.mark('reply_received');
    LatencyProbe.mark('tts_start');
    LatencyProbe.mark('first_audio');
    expect(LatencyProbe.isVoiceTurn, isTrue);
    expect(LatencyProbe.finish(), isNotNull);
  });
}
