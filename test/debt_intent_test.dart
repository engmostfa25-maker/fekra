import 'package:drift/native.dart';
import 'package:fekra/database/app_database.dart';
import 'package:fekra/features/ai_router/services/command_execution_router.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

void main() {
  late AppDatabase db;
  late CommandExecutionRouter router;
  setUp(() {
    db = AppDatabase.forTesting(NativeDatabase.memory());
    router = CommandExecutionRouter(
        supabase: SupabaseClient('https://example.supabase.co', 'anon-key'), db: db);
  });
  tearDown(() async => db.close());

  Future<void> asksDirection(String text, String name) async {
    final r = await router.parseInput(text: text, localOnly: true);
    // مفيش أي حاجة بتتحفظ: لا دين بصفر، ولا مصروف، ولا موعد.
    expect(r.debts, isEmpty, reason: text);
    expect(r.transactions, isEmpty, reason: text);
    expect(r.events, isEmpty, reason: text);
    expect(r.hasReply, isTrue, reason: text);
    expect(r.replyMessage, contains(name), reason: text);
  }

  test('«في حاجة عندي محمود منصور» بيسأل الاتجاه مش بيعمل جهة اتصال', () async {
    await asksDirection('لا اقصد ان في حاجه عندي محمود منصور', 'محمود منصور');
    final r = await router.parseInput(
        text: 'لا اقصد ان في حاجه عندي محمود منصور', localOnly: true);
    expect(r.replyMessage, contains('ولا أنت اللي عليه'));
  });

  test('«في حاجة بيني وبين» بيسأل الاتجاه', () async {
    await asksDirection('في حاجة بيني وبين محمود منصور', 'محمود منصور');
  });

  test('«سلفته» من غير مبلغ بيقول إنه عليه فلوس ويطلب المبلغ', () async {
    final r = await router.parseInput(text: 'سلفته محمود', localOnly: true);
    expect(r.debts, isEmpty);
    expect(r.hasReply, isTrue);
    expect(r.replyMessage, contains('عليه فلوس لك'));
  });

  test('«استلفت مني» من غير مبلغ بيسأل الاتجاه', () async {
    final r = await router.parseInput(text: 'استلفت مني كريم', localOnly: true);
    expect(r.debts, isEmpty);
    expect(r.hasReply, isTrue);
  });

  test('وجود المبلغ بيسيب المسار القديم شغال زي ما هو', () async {
    final r = await router.parseInput(text: 'سلفت كريم 500 جنيه', localOnly: true);
    expect(r.debts.single.personName, contains('كريم'));
    expect(r.debts.single.amount, 500);
    expect(r.debts.single.direction, 'lent_to_them');
  });

  test('موعد عادي مش بيتأثر بالقاعدة الجديدة', () async {
    final r = await router.parseInput(
        text: 'عندي موعد دكتور بكرة الساعة 10', localOnly: true);
    expect(r.events.length, 1);
    expect(r.hasReply, isFalse);
  });
}
