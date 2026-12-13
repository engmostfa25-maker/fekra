// رسالة واحدة من المايك = تيرن واحد، مهما وصل نفس الكلام من كذا حدث.
import 'package:fekra/features/ai_companion/services/utterance_dedupe.dart';
import 'package:flutter_test/flutter_test.dart';

/// نفس ترتيب الشات: البوابة بتسأل، وبعدها بتسجّل، وبعدها بتبعت.
int sendsFor(List<String> events, {Duration window = const Duration(seconds: 8)}) {
  final gate = UtteranceDedupe(window: window);
  var sent = 0;
  var clock = DateTime(2026, 12, 12, 18, 29, 39);
  for (final text in events) {
    if (!gate.isRepeat(text, now: clock)) {
      gate.markSent(text, now: clock);
      sent++;
    }
    clock = clock.add(const Duration(seconds: 2));
  }
  return sent;
}

void main() {
  test('نفس الكلام من نتيجة المتعرّف والوقفة = إرسال واحد', () {
    const question = 'وايهاب عليه عنده قد ايه';
    // اللي حصل فعلاً: نتيجة نهائية، وقفة، ونتيجة تانية بعد ثانيتين.
    expect(sendsFor([question, question, question]), 1);
  });

  test('تلات تيرنات من ثلاث جمل مختلفة = تلات إرسالات', () {
    expect(
      sendsFor([
        'محمود منصور عليه فلوس قد ايه',
        'وايهاب عليه عنده قد ايه',
        'ايهاب على اللي هي فلوس قد ايه',
      ]),
      3,
    );
  });

  test('مسافات زيادة أو سطر جديد مش بيخلّوا الجملة جديدة', () {
    expect(sendsFor(['ايهاب عليه كام', '  ايهاب   عليه كام  ']), 1);
  });

  test('نفس السؤال بعد ما تنتهي المدة بيتعاد عادي', () {
    final gate = UtteranceDedupe(window: const Duration(seconds: 8));
    final t0 = DateTime(2026, 12, 12, 18, 0, 0);
    expect(gate.isRepeat('ايهاب عليه كام', now: t0), isFalse);
    gate.markSent('ايهاب عليه كام', now: t0);
    expect(gate.isRepeat('ايهاب عليه كام', now: t0.add(const Duration(seconds: 3))),
        isTrue);
    expect(gate.isRepeat('ايهاب عليه كام', now: t0.add(const Duration(seconds: 9))),
        isFalse);
  });

  test('النص الفاضي ما بيتسجلش', () {
    final gate = UtteranceDedupe();
    gate.markSent('   ');
    expect(gate.isRepeat('ايهاب', now: DateTime(2026)), isFalse);
  });
}
