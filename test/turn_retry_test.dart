// مسار التايم آوت: ما نعيدش الطلب لو ممكن يكون وصل واتحسب.
import 'dart:async';

import 'package:fekra/features/ai_companion/services/turn_retry.dart';
import 'package:flutter_test/flutter_test.dart';

class _FunctionException implements Exception {}

class _SocketFailure implements Exception {}

void main() {
  test('التايم آوت ما يتعادش تلقائيًا', () {
    expect(shouldRetryTurn(TimeoutException('turn timed out')), isFalse);
  });

  test('أي رد جاي من الفنكشن ما يتعادش تلقائيًا', () {
    expect(shouldRetryTurn(_FunctionException()), isFalse);
  });

  test('فشل الاتصال قبل ما الطلب يوصل بيتعاد مرة واحدة', () {
    expect(shouldRetryTurn(_SocketFailure()), isTrue);
  });

  test('رسالة التايم آوت اللي جاية من مكتبة تانية لسه بتتلقط', () {
    expect(shouldRetryTurn(TimeoutException('x')), isFalse);
  });
}
