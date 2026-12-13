// حكم الفلوس بيتحسب من الأرقام اللي عندنا، مش من كلام المستخدم عن نفسه.
//
// القاعدة اللي اتفقنا عليها: ميرا ما تهوّلش وما تلطّفش. لو أرقامه فيها نقص،
// بتقول النقص بأجزائه (الدخل، الالتزامات، الجمعية، اللي فاضل). ولو أرقامه
// سليمة وهو بيقول إنه مزنوق، بتقول إن الأرقام مش بتقول كده، وبتعرض الأرقام.
// ولو الأرقام ناقصة، بتقول الناقص إيه بدل ما تخمّن في أي اتجاه.
library;

enum MoneyVerdictKind {
  /// الالتزامات أكبر من الدخل، أو الرصيد بالسالب.
  shortfall,

  /// مفيش نقص، بس مفيش فسحة: اللي فاضل بعد الالتزامات صغير.
  tight,

  /// الأرقام سليمة.
  ok,

  /// مفيش أرقام كفاية للحكم.
  unknown,
}

class MoneyVerdict {
  const MoneyVerdict({
    required this.kind,
    required this.parts,
    this.surplus,
    this.missing = const [],
  });

  final MoneyVerdictKind kind;

  /// أجزاء الحساب بالنص، بالترتيب اللي اتحسب بيه.
  final List<String> parts;

  /// اللي فاضل بعد الالتزامات. سالب يعني نقص.
  final double? surplus;

  /// اللي ناقص عشان نقدر نحكم.
  final List<String> missing;

  bool get isProblem =>
      kind == MoneyVerdictKind.shortfall || kind == MoneyVerdictKind.tight;

  /// جملة واحدة فيها الحكم وأجزاؤه. من غير "بسيطة" ولا "مش مشكلة".
  String get sentence {
    switch (kind) {
      case MoneyVerdictKind.unknown:
        return 'مش هقدر أحكم على وضعك من غير ${missing.join(' و')}.';
      case MoneyVerdictKind.shortfall:
        return 'أرقامك بتقول إن فيه نقص: ${parts.join('، ')}.';
      case MoneyVerdictKind.tight:
        return 'مفيش نقص، بس مفيش فسحة: ${parts.join('، ')}.';
      case MoneyVerdictKind.ok:
        return 'الأرقام مش بتقول إنك مزنوق: ${parts.join('، ')}.';
    }
  }
}

double? _num(Map<String, dynamic> ctx, String key) {
  final v = ctx[key];
  if (v is num) return v.toDouble();
  return double.tryParse('${v ?? ''}');
}

String _money(double v, String currency) {
  final s = v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toStringAsFixed(2);
  final c = currency.toUpperCase() == 'EGP' ? 'ج.م' : currency.toUpperCase();
  return '$s $c';
}

/// بيحسب الحكم من بيانات الحساب. مفيش تخمين: أي رقم ناقص بيوقف الحكم.
MoneyVerdict moneyVerdict(Map<String, dynamic> ctx) {
  final currency = (ctx['currency'] ?? 'EGP').toString();
  final salary = _num(ctx, 'monthly_salary');
  final commitments = _num(ctx, 'monthly_commitments_total');
  final balance = _num(ctx, 'available_balance');
  final spent = _num(ctx, 'spent_this_month');
  final income = _num(ctx, 'income_this_month');

  final missing = <String>[
    if (salary == null || salary <= 0) 'الدخل الشهري',
    if (commitments == null) 'الالتزامات الشهرية',
    if (balance == null) 'الرصيد المتاح',
  ];
  if (missing.isNotEmpty) {
    return MoneyVerdict(
      kind: MoneyVerdictKind.unknown,
      parts: const [],
      missing: missing,
    );
  }

  final surplus = salary! - commitments!;
  final parts = <String>[
    'دخلك ${_money(salary, currency)}',
    'التزاماتك ${_money(commitments, currency)}',
    if (spent != null) 'صرفت الشهر ده ${_money(spent, currency)}',
    if (income != null && income > 0) 'دخل زيادة ${_money(income, currency)}',
    'فاضل معاك ${_money(balance!, currency)}',
  ];

  // نقص: الالتزامات لوحدها أكبر من الدخل، أو الرصيد بالسالب.
  if (surplus < 0 || balance < 0) {
    return MoneyVerdict(
      kind: MoneyVerdictKind.shortfall,
      surplus: surplus,
      parts: [
        ...parts,
        if (surplus < 0)
          'يعني ناقص ${_money(-surplus, currency)} قبل ما تصرف حاجة',
      ],
    );
  }

  // سليم بس مفيش فسحة: اللي فاضل بعد الالتزامات أقل من عُشر الدخل.
  if (surplus <= salary * 0.1) {
    return MoneyVerdict(
      kind: MoneyVerdictKind.tight,
      surplus: surplus,
      parts: [...parts, 'فاضل بعد الالتزامات ${_money(surplus, currency)}'],
    );
  }

  return MoneyVerdict(kind: MoneyVerdictKind.ok, surplus: surplus, parts: parts);
}
