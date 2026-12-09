// #12 (اختيار ب): «دفعت تمن التليفون 12000 بالتقسيط على 12 شهر» يبقى التزام
// 1000 في الشهر، ومصروف النهاردة هو القسط مش الإجمالي، والباقي التزام عليه.
// ولو مقلش على كام شهر بنسأل بدل ما نفترض 12.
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
        supabase: SupabaseClient('https://example.supabase.co', 'anon-key'),
        db: db);
  });
  tearDown(() async => db.close());

  test('12000 على 12 شهر = قسط 1000، مصروف النهاردة 1000، والباقي 11000',
      () async {
    final r = await router.parseInput(
        text: 'دفعت تمن التليفون 12000 بالتقسيط على 12 شهر', localOnly: true);
    expect(r.commitments.length, 1);
    final c = r.commitments.first;
    expect(c.type, 'installment');
    expect(c.totalAmount, 12000);
    expect(c.totalMonths, 12);
    expect(c.monthlyAmount, 1000);
    expect(c.needsMonths, isFalse);
    expect(c.monthlyAmount * (c.totalMonths - 1), 11000);
    expect(r.transactions.length, 1);
    expect(r.transactions.first.amount, 1000);
    expect(r.transactions.first.type, 'expense');
  });

  test('من غير عدد شهور بيسأل ومبيحفظش حاجة', () async {
    final r = await router.parseInput(
        text: 'دفعت تمن التليفون 12000 بالتقسيط', localOnly: true);
    expect(r.commitments.length, 1);
    final c = r.commitments.first;
    expect(c.needsMonths, isTrue);
    expect(c.totalAmount, 12000);
    expect(c.totalMonths, 0);
    expect(r.transactions, isEmpty,
        reason: 'مفيش مصروف قبل ما نعرف على كام شهر');
  });

  test('مبلغ مش بيتقسم بالتساوي: المجموع بيفضل مظبوط', () async {
    final r = await router.parseInput(
        text: 'دفعت تمن اللابتوب 10000 بالتقسيط على 3 شهور', localOnly: true);
    final c = r.commitments.first;
    expect(c.monthlyAmount, closeTo(3333.33, 0.001));
    final last = c.totalAmount - c.monthlyAmount * (c.totalMonths - 1);
    expect(last, closeTo(3333.34, 0.001));
    expect(c.monthlyAmount * (c.totalMonths - 1) + last, closeTo(10000, 0.001));
  });

  test('«دفعت قسط التليفون 1000» بيفضل مصروف عادي مش التزام', () async {
    final r =
        await router.parseInput(text: 'دفعت قسط التليفون 1000', localOnly: true);
    expect(r.commitments, isEmpty);
    expect(r.transactions.length, 1);
    expect(r.transactions.first.amount, 1000);
  });
}
