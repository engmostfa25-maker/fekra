import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:fekra/database/app_database.dart';
import 'package:fekra/features/ai_router/services/command_execution_router.dart';

void main() {
  test('date probe', () {
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    final router = CommandExecutionRouter(
        supabase: SupabaseClient('https://example.supabase.co', 'anon-key'), db: db);
    final now = DateTime.now();
    // ignore: avoid_print
    print('NOW ${now.year}-${now.month}-${now.day}');
    const cases = [
      'عندي ميعاد بكرة الساعة 5',
      'عندي ميعاد بعد بكرة الساعة 5',
      'عندي ميعاد بعد أسبوع الساعة 5',
      'عندي ميعاد الأسبوع اللي جاي الساعة 5',
      'عندي ميعاد بعد شهر الساعة 5',
      'عندي ميعاد الشهر الجاي الساعة 5',
      'عندي ميعاد آخر الشهر الساعة 5',
      'عندي ميعاد أول الشهر الجاي الساعة 5',
      'عندي ميعاد يوم 15 الشهر الجاي الساعة 5',
      'عندي ميعاد يوم 5 الشهر الجاي الساعة 5',
      'عندي ميعاد الخميس اللي جاي الساعة 5',
      'عندي ميعاد يوم 18/12 الساعة 5',
      'فكرني أدفع الكهربا بكرة',
      'فكرني أدفع الكهربا الشهر الجاي',
      'صرفت 200 النهاردة على الفطار وصرفت 200 بكرة على الغدا',
    ];
    for (final t in cases) {
      final r = router.parseOffline(t);
      final ev = r.events.map((e) => '${e.startTime.year}-${e.startTime.month}-${e.startTime.day} ${e.startTime.hour}:${e.startTime.minute} ${e.title}').join(' | ');
      final tx = r.transactions.map((x) => '${x.type} ${x.amount} ${x.transactionDate.year}-${x.transactionDate.month}-${x.transactionDate.day}').join(' | ');
      // ignore: avoid_print
      print('IN: $t\n  EV: $ev\n  TX: $tx');
    }
  });
}
