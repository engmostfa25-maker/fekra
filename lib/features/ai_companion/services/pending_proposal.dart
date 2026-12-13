/// العملية اللي ميرا جهزتها ولسه مستنية تأكيد.
///
/// لو رد باسم حساب ("حساب محمود منصور")، الاسم بيتربط بالمعلّق بدل ما يتوه،
/// وبنسأل سؤال واحد: الفلوس دي هو مديونك بيها ولا انت اللي عليه؟ الاتجاه مش
/// بنخمّنه، لأنه بيغيّر دفتره.
library;

/// أول مبلغ في نص الاقتراح، زي ما هو مكتوب ("5000").
String? amountInProposal(String proposal) {
  final m = RegExp(r'(\d[\d.,]*)').firstMatch(proposal);
  return m?.group(1);
}

/// بيربط اسم الحساب بالمعلّق لما يكون مجرد مصروف.
String attachAccountToProposal(String proposal, String person) {
  final p = proposal.trim();
  final name = person.trim();
  if (name.isEmpty) return p;
  if (p.contains(name)) return p;
  return '$p على حساب $name';
}

/// اقتراح دين على الجهة الصح: هو مديونك (سلفت) أو انت اللي عليه (استلفت).
/// الصياغة دي هي اللي الراوتر المحلي بيحوّلها لدين على دفتر الشخص.
String debtProposal({
  required bool theyOwe,
  required String person,
  required String? amount,
}) {
  final name = person.trim();
  final sum = (amount == null || amount.trim().isEmpty) ? '' : ' ${amount.trim()} جنيه';
  return theyOwe ? 'سلفت $name$sum' : 'استلفت من $name$sum';
}

/// جوابه على سؤال الاتجاه.
enum DebtDirection { theyOwe, iOwe, unclear }

DebtDirection readDebtDirection(String text) {
  final t = text.trim();
  if (t.isEmpty) return DebtDirection.unclear;
  final theyOwe = RegExp(r'(هو مديونلي|هي مديونالي|مديونلي|هو اللي عليه|هو عليه|ليا عنده|'
          r'عليها ليا|هو مديون|بيقبض|هيديني)')
      .hasMatch(t);
  final iOwe = RegExp(r'(انا اللي عليه|أنا اللي عليه|انا عليه|انا مديون|مديونله|مديون لها|'
          r'عليا انا|هديه|هسدد)')
      .hasMatch(t);
  if (theyOwe && !iOwe) return DebtDirection.theyOwe;
  if (iOwe && !theyOwe) return DebtDirection.iOwe;
  return DebtDirection.unclear;
}
