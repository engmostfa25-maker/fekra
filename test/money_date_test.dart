import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:fekra/core/utils/relative_day.dart';
import 'package:fekra/database/app_database.dart';
import 'package:fekra/features/ai_router/models/parsed_command_models.dart';
import 'package:fekra/features/ai_router/services/command_execution_router.dart';

void main() {
  final now = DateTime(2026, 12, 9, 9, 30);

  group('يوم الفلوس من كلام المستخدم', () {
    test('امبارح و أمس يبقوا يوم امبارح بالتاريخ', () {
      expect(resolveRelativeDay('صرفت 200 امبارح', now: now),
          DateTime(2026, 12, 8, 9, 30));
      expect(resolveRelativeDay('دفعت 300 أمس', now: now),
          DateTime(2026, 12, 8, 9, 30));
    });

    test('أول أمس يبقى قبل امبارح بيوم', () {
      expect(resolveRelativeDay('صرفت 100 أول أمس', now: now),
          DateTime(2026, 12, 7, 9, 30));
    });

    test('النهاردة وبكرة زي ما هما', () {
      expect(resolveRelativeDay('صرفت 50 النهاردة', now: now),
          DateTime(2026, 12, 9, 9, 30));
      expect(resolveRelativeDay('هصرف 50 بكرة', now: now),
          DateTime(2026, 12, 10, 9, 30));
    });

    test('مفيش يوم في الكلام يعني مفيش تاريخ نحسبه', () {
      expect(resolveRelativeDay('صرفت 200 قهوة', now: now), isNull);
    });

    test('يومين مختلفين في نفس الجملة مش بنخمّن واحد منهم', () {
      expect(resolveRelativeDay('صرفت 200 امبارح و50 النهاردة', now: now), isNull);
    });

    test('الشهر اللي فات يوم مش واضح ولازم نسأل', () {
      expect(hasUnresolvedDayExpression('صرفت 200 الشهر اللي فات'), isTrue);
      expect(hasUnresolvedDayExpression('صرفت 200 امبارح'), isFalse);
      expect(hasUnresolvedDayExpression('صرفت 200 قهوة'), isFalse);
    });
  });

  group('رد الموديل: مفيش تاريخ بالسكوت', () {
    test('الموديل رجّع النهاردة والكلام قال امبارح: الكلام يكسب', () {
      final r = ParsedCommandResponse.fromJson({
        'transcribed_text': 'صرفت 200 امبارح',
        'transactions': [
          {
            'type': 'expense',
            'amount': 200,
            'category': 'طعام',
            'note': 'قهوة',
            'transaction_date': '2026-12-09T10:00:00+02:00',
          }
        ],
      }, now: now);
      final tx = r.transactions.single;
      expect(tx.transactionDate.year, 2026);
      expect(tx.transactionDate.month, 12);
      expect(tx.transactionDate.day, 8);
      expect(tx.dateNeedsConfirm, isFalse);
    });

    test('مفيش transaction_date في الرد: بنسأل مش بنحسب النهاردة', () {
      final r = ParsedCommandResponse.fromJson({
        'transcribed_text': 'صرفت 200 قهوة',
        'transactions': [
          {'type': 'expense', 'amount': 200, 'category': 'طعام', 'note': 'قهوة'}
        ],
      }, now: now);
      expect(r.transactions.single.dateNeedsConfirm, isTrue);
    });

    test('يوم مش واضح في الكلام بيسيب علامة السؤال', () {
      final r = ParsedCommandResponse.fromJson({
        'transcribed_text': 'صرفت 200 الشهر اللي فات',
        'transactions': [
          {
            'type': 'expense',
            'amount': 200,
            'category': 'طعام',
            'note': 'قهوة',
            'transaction_date': '2026-12-09T10:00:00+02:00',
          }
        ],
      }, now: now);
      expect(r.transactions.single.dateNeedsConfirm, isTrue);
    });

    test('مفيش مبلغ في الرد: بنسأل مش بنحفظ صفر', () {
      final r = ParsedCommandResponse.fromJson({
        'transcribed_text': 'صرفت قهوة امبارح',
        'transactions': [
          {'type': 'expense', 'category': 'طعام', 'note': 'قهوة'}
        ],
      }, now: now);
      expect(r.transactions.single.amountNeedsConfirm, isTrue);
    });

    test('مبلغ صفر جا من الموديل برضه مش مبلغ', () {
      final r = ParsedCommandResponse.fromJson({
        'transcribed_text': 'صرفت قهوة امبارح',
        'transactions': [
          {'type': 'expense', 'amount': 0, 'category': 'طعام', 'note': 'قهوة'}
        ],
      }, now: now);
      expect(r.transactions.single.amountNeedsConfirm, isTrue);
    });

    test('مبلغ جا صح مش محتاج سؤال', () {
      final r = ParsedCommandResponse.fromJson({
        'transcribed_text': 'صرفت 200 قهوة امبارح',
        'transactions': [
          {'type': 'expense', 'amount': 200, 'category': 'طعام', 'note': 'قهوة'}
        ],
      }, now: now);
      expect(r.transactions.single.amountNeedsConfirm, isFalse);
      expect(r.transactions.single.amount, 200);
    });

    test('علامة السؤال بتفضل معاها لو اتحفظت واتقرت تاني', () {
      final tx = ParsedTransactionItem(
        type: 'expense',
        amount: 200,
        category: 'طعام',
        note: 'قهوة',
        dateNeedsConfirm: true,
      );
      final back = ParsedTransactionItem.fromJson(tx.toJson(), now: now);
      expect(back.dateNeedsConfirm, isTrue);
    });

    test('علامة المبلغ الناقص بتفضل معاها في الرحلة', () {
      final tx = ParsedTransactionItem(
        type: 'expense',
        amount: 0,
        category: 'طعام',
        note: 'قهوة',
        amountNeedsConfirm: true,
      );
      final back = ParsedTransactionItem.fromJson(tx.toJson(), now: now);
      expect(back.amountNeedsConfirm, isTrue);
    });
  });

  group('مسار الذكاء: مفيش وقت بالسكوت', () {
    test('حدث من غير start_time لازم يتأكد في شاشة المراجعة', () {
      final e = ParsedEventItem.fromJson({'title': 'ميعاد دكتور'});
      expect(e.timeNeedsConfirm, isTrue);
    });

    test('حدث فيه start_time مش محتاج تأكيد', () {
      final e = ParsedEventItem.fromJson({
        'title': 'ميعاد دكتور',
        'start_time': '2026-12-09T17:00:00+02:00',
      });
      expect(e.timeNeedsConfirm, isFalse);
      expect(e.startTime.hour, 17);
    });
  });

  group('المسار المحلي بيطبّق اليوم على الفلوس', () {
    late AppDatabase db;
    late CommandExecutionRouter router;
    setUp(() {
      db = AppDatabase.forTesting(NativeDatabase.memory());
      router = CommandExecutionRouter(
          supabase: SupabaseClient('https://example.supabase.co', 'anon-key'), db: db);
    });
    tearDown(() async => db.close());

    test('«صرفت ٢٠٠ امبارح» بيتسجل يوم امبارح', () async {
      final r = await router.parseInput(text: 'صرفت 200 جنيه قهوة امبارح', localOnly: true);
      final tx = r.transactions.single;
      final yesterday = DateTime.now().subtract(const Duration(days: 1));
      expect(tx.transactionDate.year, yesterday.year);
      expect(tx.transactionDate.month, yesterday.month);
      expect(tx.transactionDate.day, yesterday.day);
      expect(tx.dateNeedsConfirm, isFalse);
    });

    test('«صرفت ٢٠٠ الشهر اللي فات» بيسأل عن التاريخ', () async {
      final r = await router.parseInput(text: 'صرفت 200 جنيه قهوة الشهر اللي فات', localOnly: true);
      expect(r.transactions.single.dateNeedsConfirm, isTrue);
    });
  });
}
