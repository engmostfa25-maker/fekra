import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:fekra/core/utils/app_clock.dart';
import 'package:fekra/database/app_database.dart';
import 'package:fekra/features/ai_router/services/command_execution_router.dart';

/// وقت ثابت للاختبار: 11 ديسمبر 2026، 3 العصر — نفس التوقيت اللي اتكتبت
/// فيه التوقعات. «الساعة 8:00» من غير ص/م بتتعلّم من الوقت الحالي.
final _fixedNow = DateTime(2026, 12, 11, 15, 0);

void main() {
  late AppDatabase db;
  late CommandExecutionRouter router;

  setUp(() {
    AppClock.freezeAt(_fixedNow);
    db = AppDatabase.forTesting(NativeDatabase.memory());
    router = CommandExecutionRouter(
      supabase: SupabaseClient('https://example.supabase.co', 'anon-key'),
      db: db,
    );
  });

  tearDown(() async {
    AppClock.reset();
    await db.close();
  });

  test('Parses exact user screenshot multi-intent sentence accurately', () {
    const input = '500 جنيه من كريم وعندي ميعاد بكره مع الدكتور الساعه 8:00 دكتور اسنان هو 1000 جنيه جمعيه';
    final res = router.parseOffline(input);

    // 1. Event: Dentist tomorrow at 8:00 PM (20:00)
    expect(res.events.length, 1);
    expect(res.events.first.title, 'موعد دكتور أسنان');
    expect(res.events.first.category, 'appointment');
    final tomorrow = _fixedNow.add(const Duration(days: 1));
    expect(res.events.first.startTime.day, tomorrow.day);
    expect(res.events.first.startTime.hour, 20);
    expect(res.events.first.startTime.minute, 0);

    // 2. Transactions: +500 from Kareem (income) AND -1000 gam3eya (expense)
    expect(res.transactions.length, 2);
    expect(res.transactions[0].type, 'income');
    expect(res.transactions[0].amount, 500);
    expect(res.transactions[0].note, 'من كريم');

    expect(res.transactions[1].type, 'expense');
    expect(res.transactions[1].amount, 1000);
    expect(res.transactions[1].category, 'التزامات وجمعية');
    expect(res.transactions[1].note, 'دفع جمعية');
  });

  test('Parses sample multi-intent Egyptian & Franco sentences', () {
    final res1 = router.parseOffline('عندي درس فيزياء بكرة بعد العصر وعليا 500 لمحمد');
    expect(res1.events.length, 1);
    expect(res1.events.first.title, 'حصة فيزياء');
    expect(res1.debts.length, 1);
    expect(res1.debts.first.personName, 'محمد');
    expect(res1.debts.first.direction, 'borrowed_from_them');
    expect(res1.debts.first.amount, 500);

    final res2 = router.parseOffline('3andi dars el sa3a 5 w 3ali leeh 500 geneh');
    expect(res2.events.length, 1);
    expect(res2.events.first.startTime.hour, 17);
    expect(res2.debts.length, 1);
    expect(res2.debts.first.amount, 500);

    final res3 = router.parseOffline('أحمد رجعلي 300 جنيه بعد الظهر');
    expect(res3.debts.length, 1);
    expect(res3.debts.first.personName, 'أحمد');
    expect(res3.debts.first.direction, 'repayment_received');
    expect(res3.debts.first.amount, 300);

    final res4 = router.parseOffline('مشوار دكتور قبل المغرب بساعة وصرفت 90 مواصلات');
    expect(res4.events.length, 1);
    expect(res4.transactions.length, 1);
    expect(res4.transactions.first.amount, 90);
    expect(res4.transactions.first.category, 'مواصلات');
  });
}
