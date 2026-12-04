import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:fekra/database/app_database.dart';
import 'package:fekra/features/ai_router/services/command_execution_router.dart';

void main() {
  late AppDatabase db;
  late CommandExecutionRouter router;
  setUp(() {
    db = AppDatabase.forTesting(NativeDatabase.memory());
    router = CommandExecutionRouter(
        supabase: SupabaseClient('https://example.supabase.co', 'anon-key'), db: db);
  });
  tearDown(() async => db.close());

  test('localOnly parses commands without the server', () async {
    final a = await router.parseInput(text: 'عندي موعد دكتور بكرة الساعة 10', localOnly: true);
    expect(a.events.length, 1);
    final b = await router.parseInput(text: 'سجل مصروف 15 جنيه قهوة', localOnly: true);
    expect(b.transactions.single.amount, 15);
    final c = await router.parseInput(text: 'سجل جمعية 50000 جنيه 10 شهور', localOnly: true);
    expect(c.transactions, isEmpty);
    expect(c.commitments.single.monthlyAmount, 50000);
    expect(c.commitments.single.totalMonths, 10);
    final d = await router.parseInput(text: 'جمعية 5000 جنيه لمدة 12 شهر يوم 5', localOnly: true);
    expect(d.commitments.single.monthlyAmount, 5000);
    expect(d.commitments.single.totalMonths, 12);
    expect(d.commitments.single.dueDay, 5);
    final e = await router.parseInput(text: 'دفعت جمعية 1000 جنيه', localOnly: true);
    expect(e.commitments, isEmpty);
    expect(e.transactions.single.amount, 1000);
  });

  test('freelance project parsing', () async {
    final a = await router.parseInput(
        text: 'أخدت مشروع تصميم لوجو من العميل أحمد واستلمت 2000 جنيه وهسلم بعد 3 أيام', localOnly: true);
    print('P: ${a.projects.map((p) => '${p.client}|${p.title}|${p.receivedAmount}|${p.totalAmount}|${p.dueDate}').toList()} tx=${a.transactions.length} ev=${a.events.length}');
    expect(a.projects.single.client, 'أحمد');
    expect(a.projects.single.receivedAmount, 2000);
    expect(a.transactions.single.type, 'income');
    expect(a.events.length, 2);
    final b = await router.parseInput(
        text: 'اتفقت على مشروع موقع مع عميل سامي بـ 8000 جنيه واستلمت 3000 مقدم وهسلمه بعد أسبوعين', localOnly: true);
    print('P2: ${b.projects.map((p) => '${p.client}|${p.title}|${p.receivedAmount}|${p.totalAmount}').toList()}');
    expect(b.projects.single.totalAmount, 8000);
    expect(b.projects.single.receivedAmount, 3000);
    final c = await router.parseInput(text: 'سجل مصروف 50 جنيه قهوة', localOnly: true);
    expect(c.projects, isEmpty);
  });
}
