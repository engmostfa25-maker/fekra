import 'package:flutter_test/flutter_test.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import 'package:fekra/core/utils/iso_time.dart';
import 'package:fekra/features/ai_router/models/parsed_command_models.dart';

void main() {
  setUpAll(tzdata.initializeTimeZones);

  test('12:05 +02:00 is 12:05 on a Cairo phone, and the instant never shifts', () {
    final v = parseIsoLocal('2026-12-09T12:05:00+02:00')!;
    expect(v.isUtc, isFalse);
    expect(v.isAtSameMomentAs(DateTime.utc(2026, 12, 9, 10, 5)), isTrue);
    final cairo = tz.TZDateTime.from(v, tz.getLocation('Africa/Cairo'));
    expect(cairo.hour, 12);
    expect(cairo.minute, 5);
    final london = tz.TZDateTime.from(v, tz.getLocation('Europe/London'));
    expect(london.hour, 10);
    expect(london.isAtSameMomentAs(v), isTrue);
  });

  test('naive local strings are left exactly as written', () {
    final v = parseIsoLocal('2026-12-09T12:05:00')!;
    expect(v.isUtc, isFalse);
    expect(v.hour, 12);
    expect(v.minute, 5);
  });

  test('Z strings keep the instant', () {
    final v = parseIsoLocal('2026-12-09T10:05:00Z')!;
    expect(v.isUtc, isFalse);
    expect(v.isAtSameMomentAs(DateTime.utc(2026, 12, 9, 10, 5)), isTrue);
  });

  test('AI payload: the sheet shows 12:05, not 10:05', () {
    final item = ParsedEventItem.fromJson({
      'title': 'موعد دكتور أسنان',
      'category': 'appointment',
      'start_time': '2026-12-09T12:05:00+02:00',
      'duration_minutes': 60,
    });
    expect(item.startTime.isUtc, isFalse);
    final cairo = tz.TZDateTime.from(item.startTime, tz.getLocation('Africa/Cairo'));
    expect(cairo.hour, 12);
    expect(cairo.minute, 5);
  });

  test('transaction and debt dates get the same treatment', () {
    final tx = ParsedTransactionItem.fromJson(
        {'amount': 50, 'transaction_date': '2026-12-09T12:05:00+02:00'});
    final cairoTx = tz.TZDateTime.from(tx.transactionDate, tz.getLocation('Africa/Cairo'));
    expect(cairoTx.hour, 12);
    expect(cairoTx.minute, 5);

    final debt = ParsedDebtItem.fromJson(
        {'amount': 100, 'due_date': '2026-12-09T12:05:00+02:00'});
    final cairoDue = tz.TZDateTime.from(debt.dueDate!, tz.getLocation('Africa/Cairo'));
    expect(cairoDue.hour, 12);
    expect(cairoDue.minute, 5);
  });
}
