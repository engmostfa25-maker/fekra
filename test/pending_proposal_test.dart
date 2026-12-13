// العملية المعلّقة ما تضيعش لما يرد باسم الحساب، والاتجاه بيتسأل مش بيتخمّن.
import 'package:drift/native.dart';
import 'package:fekra/database/app_database.dart';
import 'package:fekra/features/ai_companion/services/pending_proposal.dart';
import 'package:fekra/features/ai_router/services/command_execution_router.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

void main() {
  test('الاسم بيتضاف للمعلّق مرة واحدة', () {
    expect(attachAccountToProposal('سجل مصروف 5000 جنيه', 'محمود منصور'),
        'سجل مصروف 5000 جنيه على حساب محمود منصور');
    expect(attachAccountToProposal('سجل مصروف 5000 جنيه على حساب محمود منصور', 'محمود منصور'),
        'سجل مصروف 5000 جنيه على حساب محمود منصور');
    expect(attachAccountToProposal('سجل مصروف 5000 جنيه', '  '), 'سجل مصروف 5000 جنيه');
  });

  test('المبلغ بيتقرا من الاقتراح', () {
    expect(amountInProposal('سجل مصروف 5000 جنيه'), '5000');
    expect(amountInProposal('فهمتها 20000 جنيه مصروف'), '20000');
    expect(amountInProposal('سجل مصروف'), isNull);
  });

  test('الاتجاه: هو مديونك ولا انت اللي عليه', () {
    for (final t in ['هو مديونلي', 'هو اللي عليه', 'ليا عنده', 'مديونلي']) {
      expect(readDebtDirection(t), DebtDirection.theyOwe, reason: t);
    }
    for (final t in ['انا اللي عليه', 'انا مديونله', 'عليا انا', 'هديه']) {
      expect(readDebtDirection(t), DebtDirection.iOwe, reason: t);
    }
    for (final t in ['مش عارف', 'بعدين', '']) {
      expect(readDebtDirection(t), DebtDirection.unclear, reason: t);
    }
  });

  test('اقتراح الدين بيوصل للراوتر كدين على الشخص الصح', () async {
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(db.close);
    final router = CommandExecutionRouter(
        supabase: SupabaseClient('https://example.supabase.co', 'anon-key'), db: db);

    final lent = debtProposal(theyOwe: true, person: 'محمود', amount: '5000');
    final r1 = await router.parseInput(text: lent, localOnly: true);
    expect(r1.debts, isNotEmpty, reason: lent);
    expect(r1.debts.first.amount, 5000);
    expect(r1.debts.first.direction, 'lent_to_them');

    final borrowed = debtProposal(theyOwe: false, person: 'محمود', amount: '5000');
    final r2 = await router.parseInput(text: borrowed, localOnly: true);
    expect(r2.debts, isNotEmpty, reason: borrowed);
    expect(r2.debts.first.direction, 'borrowed_from_them');
  });
}
