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
}
