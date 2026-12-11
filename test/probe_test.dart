import 'package:fekra/features/ai_companion/services/offline_layer0.dart';
import 'package:fekra/features/ai_router/services/command_execution_router.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:drift/native.dart';
import 'package:fekra/database/app_database.dart';

void main() {
  test('probe', () async {
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    final client = SupabaseClient('https://example.supabase.co', 'anon-key',
        authOptions: const AuthClientOptions(autoRefreshToken: false));
    final router = CommandExecutionRouter(supabase: client, db: db);
    for (final t in ['فكرني بيهم بكرة الساعة 9', 'ذكرني بحاجة بكرة الساعة 7']) {
      final hit = offlineLayer0(t, <String, dynamic>{'first_name': 'م'})!;
      final r = await router.parseInput(text: hit.actionText, localOnly: true);
      // ignore: avoid_print
      print('$t -> actionText="${hit.actionText}" events=${r.events.map((e) => e.title).toList()} txs=${r.transactions.length} hasItems=${r.hasAnyItems}');
    }
  });
}
