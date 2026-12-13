import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:fekra/database/app_database.dart';
import 'package:fekra/features/ai_router/services/command_execution_router.dart';

void main() {
  test('m03 probe', () {
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    final router = CommandExecutionRouter(
        supabase: SupabaseClient('https://example.supabase.co', 'anon-key'), db: db);
    const full = 'النهاردة لأ بكرة، ميعاد الحجز بتاع القاعة، الساعة 5 العصر، وبعدها بـ200 لأ خلّيها 300 جنيه عربون، ومش عارف لسه هروح ولا لأ';
    final words = full.split('، ');
    for (var i = 1; i <= words.length; i++) {
      final t = words.take(i).join('، ');
      final r = router.parseOffline(t);
      final ev = r.events.map((e) => '${e.startTime.hour}:${e.startTime.minute} ${e.title}').join(' | ');
      final tx = r.transactions.map((x) => '${x.type} ${x.amount}').join(' | ');
      // ignore: avoid_print
      print('STEP $i: $t\n  EV: $ev\n  TX: $tx');
    }
  });
}
