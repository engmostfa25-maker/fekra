import 'package:fekra/features/voice_call/services/gemini_tts_service.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('الرد بيتقسم لجمل عشان أول جملة تتقال بدري', () {
    final parts = GeminiTtsService.splitSentences(
        'محمود منصور ليك عنده 20000 جنيه. الحركة الأخيرة كانت يوم 9 ديسمبر. تحب أفتحلك حسابه دلوقتي ولا بعدين؟');
    expect(parts.length, 3);
    expect(parts.first.endsWith('.'), isTrue);
    expect(parts.first.contains('20000'), isTrue);
  });

  test('القطع القصيرة بتتلزق في اللي قبلها بدل ما تطلع صوت مقطّع', () {
    final parts = GeminiTtsService.splitSentences('تمام. الرصيد اللي فاضل 3000 جنيه لحد القبض.');
    // «تمام.» لوحدها قصيرة، فبتتقري مع الجملة اللي بعدها.
    expect(parts.length, 1);
    expect(parts.first.contains('تمام'), isTrue);
    expect(parts.first.contains('3000'), isTrue);
  });

  test('جملة واحدة بتفضل جملة واحدة', () {
    final parts = GeminiTtsService.splitSentences('فاضل معاك 4500 جنيه لحد القبض');
    expect(parts.length, 1);
  });

  test('سؤال واستفهام بيتقسموا صح', () {
    final parts = GeminiTtsService.splitSentences(
        'القسط الجاي يوم 10 الشهر الجاي؟ عايز أفكرك قبلها بيومين؟');
    expect(parts.length, 2);
  });
}
