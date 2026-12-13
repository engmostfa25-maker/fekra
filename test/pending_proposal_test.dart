// العملية المعلّقة ما تضيعش لما يرد باسم الحساب، والاسم بيوصل للشيت.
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

  test('الشيت بتقرا النص المربوط وتحفظه على حساب الشخص', () async {
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(db.close);
    final router = CommandExecutionRouter(
        supabase: SupabaseClient('https://example.supabase.co', 'anon-key'), db: db);
    final merged = attachAccountToProposal('سجل مصروف 5000 جنيه', 'محمود منصور');
    final r = await router.parseInput(text: merged, localOnly: true);
    expect(r.transactions, isNotEmpty, reason: merged);
    final t = r.transactions.first;
    expect(t.amount, 5000);
    // الاسم محفوظ في العملية، مش ضايع. الربط بدفتر الشخص (مدين/دائن) لسه
    // محتاج اتجاه، ومش بنخمّنه.
    expect(t.note, contains('محمود منصور'));
  });
}
