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
    final c = await router.parseInput(text: 'سجل جمعية 50000 جنيه', localOnly: true);
    print('gameya: ${c.transactions.map((t) => '${t.type} ${t.amount} ${t.category} ${t.note}').toList()} events=${c.events.length}');
    expect(c.transactions.single.amount, 50000);
  });
}
