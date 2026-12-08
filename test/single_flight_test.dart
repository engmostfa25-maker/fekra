import 'dart:async';

import 'package:fekra/features/sync/single_flight.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('نداءين في نفس الوقت: عملية واحدة والاتنين ياخدوا النتيجة الحقيقية', () async {
    final flight = SingleFlight<bool>();
    final gate = Completer<void>();
    var runs = 0;

    Future<bool> body() async {
      runs++;
      await gate.future;
      return true;
    }

    final first = flight.run(body);
    // التاني بييجي والعملية شغالة: بيستنى نفسها مش بيبدأ واحدة تانية.
    final second = flight.run(body);
    expect(flight.isRunning, isTrue);
    expect(identical(first, second), isTrue);

    gate.complete();
    expect(await first, isTrue);
    expect(await second, isTrue);
    expect(runs, 1);
    expect(flight.isRunning, isFalse);
  });

  test('بعد ما تخلص، نداء جديد بيشتغل من جديد', () async {
    final flight = SingleFlight<bool>();
    var runs = 0;
    Future<bool> body() async {
      runs++;
      return runs.isOdd;
    }

    expect(await flight.run(body), isTrue);
    expect(await flight.run(body), isFalse);
    expect(runs, 2);
  });

  test('لو العملية رمت، الحالة بتترجع والنداء اللي بعده بيشتغل', () async {
    final flight = SingleFlight<bool>();
    var runs = 0;
    Future<bool> body() async {
      runs++;
      if (runs == 1) throw StateError('boom');
      return true;
    }

    await expectLater(flight.run(body), throwsStateError);
    expect(flight.isRunning, isFalse);
    expect(await flight.run(body), isTrue);
    expect(runs, 2);
  });
}
