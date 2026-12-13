import 'package:fekra/features/ai_companion/services/chat_intent.dart';
import 'package:fekra/features/ai_companion/services/pending_proposal.dart';
import 'package:flutter_test/flutter_test.dart';

/// نفس جمل المستخدم بالحرف، بالترتيب، من غير أي شبكة:
/// «وعايز اسجل 5000 جنيه» ← «حساب محمود منصور» ← «هو مديوني بيهم».
/// المطلوب: المبلغ يفضل 5000، الاسم يتربط، والاتجاه يطلع على الجهة الصح.
void main() {
  test('الجملة الحقيقية بتوصل لدين على الجهة الصح', () {
    // ١) الجملة الأولى: أمر تسجيل بمبلغ ٥٠٠٠، مش سؤال.
    const first = 'وعايز اسجل 5000 جنيه';
    expect(classifyChatIntent(first), ChatIntent.command);

    // الاقتراح اللي ميرا بتجهزه بعد الجملة دي (المبلغ زي ما اتكتب).
    const proposal = 'مصروف 5000 جنيه';
    expect(amountInProposal(proposal), '5000');

    // ٢) الجملة التانية: اسم حساب، مش مبلغ ومش مصروف جديد.
    const second = 'حساب محمود منصور';
    final attached = attachAccountToProposal(proposal, 'محمود منصور');
    expect(attached, contains('محمود منصور'));
    expect(amountInProposal(attached), '5000', reason: 'المبلغ مايتغيّرش وقت ربط الاسم');

    // ٣) الجملة التالتة: جواب سؤال الاتجاه.
    const third = 'هو مديوني بيهم';
    expect(readDebtDirection(third), DebtDirection.theyOwe);

    final debt = debtProposal(
      theyOwe: readDebtDirection(third) == DebtDirection.theyOwe,
      person: 'محمود منصور',
      amount: amountInProposal(attached),
    );
    expect(debt, 'سلفت محمود منصور 5000 جنيه');
  });

  test('لو الاتجاه العكس، الدين على الجهة التانية', () {
    final direction = readDebtDirection('انا اللي عليه');
    expect(direction, DebtDirection.iOwe);
    final debt = debtProposal(
      theyOwe: direction == DebtDirection.theyOwe,
      person: 'محمود منصور',
      amount: '5000',
    );
    expect(debt, 'استلفت من محمود منصور 5000 جنيه');
  });

  test('سؤال الرصيد مش أمر تسجيل', () {
    expect(classifyChatIntent('بتاعه ايه ال 20 الف جنيه اللي عند محمود منصور'),
        ChatIntent.question);
    expect(classifyChatIntent('حساب محمود منصور كام'), ChatIntent.question);
  });
}
