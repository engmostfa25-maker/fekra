// أول جملة في الرد الصوتي كانت بتتبلع: الصوت بيبدأ قبل ما مسار الصوت يتحوّل
// من المايك للسماعة، والكلام اللي بيتشغّل في اللحظة دي بيضيع. الاختبار ده
// بيثبّت الشرط: مفيش تشغيل قبل ما المسار يبقى شغال فعلاً.
import 'dart:async';

import 'package:fekra/features/voice_call/services/gemini_tts_service.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('مفيش تشغيل للرد قبل ما المسار يبقى شغال', () async {
    final events = <String>[];
    final route = Completer<void>();

    final started = GeminiTtsService.startFirstSentence(
      preRoll: () async {
        events.add('preroll-start');
        await route.future;
        events.add('preroll-done');
      },
      start: () async => events.add('play'),
    );

    await Future<void>.delayed(const Duration(milliseconds: 60));
    expect(events, ['preroll-start'],
        reason: 'الرد بدأ قبل ما المسار يجهز: أول كلمة هتضيع');

    route.complete();
    expect(await started, isTrue);
    expect(events, ['preroll-start', 'preroll-done', 'play']);
  });

  test('راوت بطيء (800ms، أطول من الصمت اللي كان في أول الملف) بيستناه',
      () async {
    final sw = Stopwatch()..start();
    Duration? playedAt;

    final live = await GeminiTtsService.startFirstSentence(
      preRoll: () async {
        await Future<void>.delayed(const Duration(milliseconds: 800));
      },
      start: () async => playedAt = sw.elapsed,
    );

    expect(live, isTrue);
    expect(playedAt, isNotNull);
    expect(playedAt!.inMilliseconds, greaterThanOrEqualTo(800),
        reason: 'الرد اشتغل والمسار لسه بيتحوّل، فبدايته ضاعت');
  });

  test('راوت واقف: بنكمّل بعد المهلة وبنسجّل إن البوابة هي اللي فتحت',
      () async {
    var timedOut = false;
    var played = false;
    final sw = Stopwatch()..start();

    final live = await GeminiTtsService.startFirstSentence(
      preRoll: () => Completer<void>().future,
      start: () async => played = true,
      timeout: const Duration(milliseconds: 150),
      onTimeout: () => timedOut = true,
    );

    expect(live, isFalse);
    expect(timedOut, isTrue);
    expect(played, isTrue, reason: 'التيرن ما يعلّقش لو الراوت اتزنق');
    expect(sw.elapsed.inMilliseconds, lessThan(1500));
  });
}
