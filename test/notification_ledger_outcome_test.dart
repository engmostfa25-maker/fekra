import 'package:fekra/features/notifications/services/notification_ledger.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final now = DateTime(2026, 12, 9, 12, 0);

  test('تنبيه معاده لسه مجاش يبقى جاي', () {
    expect(
      alertOutcome(
          at: now.add(const Duration(minutes: 5)), stillPending: true, now: now),
      AlertOutcome.upcoming,
    );
  });

  test('عدّى معاده وخرج من الطابور يبقى اتنفّذ', () {
    expect(
      alertOutcome(
          at: now.subtract(const Duration(minutes: 5)),
          stillPending: false,
          now: now),
      AlertOutcome.fired,
    );
  });

  test('عدّى معاده ولسه في الطابور دي المشكلة', () {
    expect(
      alertOutcome(
          at: now.subtract(const Duration(minutes: 5)),
          stillPending: true,
          now: now),
      AlertOutcome.stuck,
    );
  });

  test('اللحظة نفسها بتتحسب عدّت', () {
    expect(
      alertOutcome(at: now, stillPending: false, now: now),
      AlertOutcome.fired,
    );
  });
}
