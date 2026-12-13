import '../../../models/fekra_models.dart';

/// One line of a person's ledger: a transaction and the balance right after
/// it, so the page can show a running number instead of a mystery total.
class PersonLedgerEntry {
  final FekraTransaction transaction;
  final double runningBalance;

  const PersonLedgerEntry({required this.transaction, required this.runningBalance});
}

/// The whole picture for one person.
class PersonLedger {
  final PersonAccount person;
  final List<PersonLedgerEntry> entries;
  final List<FekraTransaction> unclassified;

  const PersonLedger({
    required this.person,
    required this.entries,
    required this.unclassified,
  });

  /// الرصيد الحالي = رصيد أحدث عملية. القايمة نفسها مرتبة من الأحدث للأقدم
  /// (entries.first هي أحدث سطر)، فآخر سطر هو أقدم سطر ومش هو الرصيد.
  double get closingBalance =>
      entries.isEmpty ? person.openingBalance : entries.first.runningBalance;

  bool get owesYou => closingBalance > 0.005;
  bool get youOwe => closingBalance < -0.005;
  bool get isSettled => !owesYou && !youOwe;
}

/// Egyptian speech names a person in different spellings; compare them after
/// stripping what people type inconsistently.
String normalizePersonName(String raw) {
  var s = raw.trim().toLowerCase();
  if (s.isEmpty) return '';
  // Diacritics and tatweel.
  s = s.replaceAll(RegExp(r'[\u064B-\u0652\u0640]'), '');
  // Alef, ya and ta marbuta variants.
  s = s.replaceAll(RegExp(r'[أإآ]'), 'ا');
  s = s.replaceAll('ى', 'ي');
  s = s.replaceAll('ة', 'ه');
  s = s.replaceAll('ؤ', 'و');
  s = s.replaceAll('ئ', 'ي');
  // Honorifics people type in front of a name. "محمد" is NOT one of them:
  // it is the most common first name in Egypt, and stripping it made
  // "محمد سيد" and "سيد" the same person, so a debt for one landed on the
  // other's balance.
  for (final prefix in ['م ', 'م. ', 'المهندس ', 'مهندس ', 'الاستاذ ', 'أستاذ ', 'استاذ ']) {
    if (s.startsWith(prefix)) {
      final rest = s.substring(prefix.length).trim();
      if (rest.isNotEmpty) s = rest;
    }
  }
  s = s.replaceAll(RegExp(r'[^\w\u0621-\u064A ]'), ' ');
  s = s.replaceAll(RegExp(r'\s+'), ' ').trim();
  return s;
}

/// True when two names are the same person for matching purposes: equal after
/// normalization, or one is a leading part of the other (مصطفى / مصطفى محمد).
bool samePersonName(String a, String b) {
  final na = normalizePersonName(a);
  final nb = normalizePersonName(b);
  if (na.isEmpty || nb.isEmpty) return false;
  if (na == nb) return true;
  return na.startsWith('$nb ') || nb.startsWith('$na ');
}

/// The signed effect of a debt row on the balance, from the owner's side.
/// Positive = the other person owes you.
double debtDelta(String? direction, double amount) {
  switch (direction) {
    case 'lent_to_them': // سلفته / أخد مني
      return amount;
    case 'borrowed_from_them': // استلفت منه / أخدت منه
      return -amount;
    case 'repayment_received': // سدد لي / رجّع لي
      return -amount;
    case 'repayment_paid': // سددت له / رجّعت له
      return amount;
    case 'unknown':
    default:
      return 0;
  }
}

/// Reads the direction out of an Egyptian Arabic clause. Returns null when the
/// wording does not settle it, so the caller can ask instead of guessing.
String? directionFromArabic(String clause) {
  final c = clause
      .replaceAll(RegExp(r'[\u064B-\u0652\u0640]'), '')
      .replaceAll(RegExp(r'[أإآ]'), 'ا')
      .replaceAll('ى', 'ي')
      .replaceAll('ة', 'ه');

  bool has(List<String> words) => words.any(c.contains);

  // Repayments first: they read like "سدد لي" / "سددت له".
  if (has(['سدد لي', 'سددلي', 'رجع لي', 'رجّع لي', 'دفع لي', 'دفعلي', 'رد لي'])) {
    return 'repayment_received';
  }
  if (has(['سددت له', 'سددتله', 'رجعت له', 'رجّعت له', 'دفعت له', 'دفعتله', 'رديت له'])) {
    return 'repayment_paid';
  }
  // "أخد مني" / "خد مني": he took from me, so he owes me.
  if (has(['اخد مني', 'اخد منى', 'خد مني', 'خد منى', 'سلفني', 'سلفنى', 'قرضني'])) {
    return 'lent_to_them';
  }
  // "أخدت منه" / "خدت منه": I took from him, so I owe him.
  if (has(['اخدت منه', 'اخدت منو', 'خدت منه', 'خدت منو', 'استلفت من', 'استلمت من', 'خدت من'])) {
    return 'borrowed_from_them';
  }
  // Bare verbs with an explicit recipient still settle it.
  if (has(['سلفته', 'سلفت ل', 'اديته', 'اديت له', 'اديتله', 'قرضته'])) {
    return 'lent_to_them';
  }
  if (has(['استلفت', 'خدت من'])) return 'borrowed_from_them';
  return null;
}

/// بدايات الكلام اللي بيوصف الوضع اللي حصلت فيه العملية، مش العملية نفسها.
/// محافظة بقصد: كلمة زي "مع" ما دخلتش لأنها بتيجي مع اسم الشخص كتير
/// ("سلفت أحمد")، فمش عايزين نقطع الجملة غلط.
const List<String> _situationOpeners = [
  'قاعدين',
  'قاعدين مع',
  'واعدين',
  'واقفين',
  'ونحن',
  'واحنا',
  'وإحنا',
  'قدام',
  'جنب',
  'في الشغل',
  'في البيت',
  'في القهوه',
  'في القهوة',
  'في الكافيه',
  'في السوبر ماركت',
  'في الجامعه',
  'في الجامعة',
  'في المدرسه',
  'في المدرسة',
  'في الطريق',
  'في المواصلات',
  'في السوق',
  'في المطعم',
];

/// نفس الحروف بشكل ثابت الطول، عشان نقلب بيه ونعرف مكان القطع في الأصل.
String _normalizeSameLength(String s) => s
    .replaceAll('أ', 'ا')
    .replaceAll('إ', 'ا')
    .replaceAll('آ', 'ا')
    .replaceAll('ة', 'ه')
    .replaceAll('ى', 'ي');

/// يقسم جملة اتقالت بالصوت لوصف العملية وعلامة الموقف.
///
/// القاعدة: العلامة بتبدأ عند أول بداية وضع واضحة ("قاعدين"، "قدام"، "في
/// الشغل"…)، واللي قبلها هو الوصف. لو مفيش بداية واضحة، العلامة بتفضل فاضية
/// والوصف زي ما هو — مفيش اختراع كلام مش متقال.
({String note, String? mark}) splitSpokenSituation(String spoken) {
  final text = spoken.replaceAll(RegExp(r'\s+'), ' ').trim();
  if (text.isEmpty) return (note: text, mark: null);
  final flat = _normalizeSameLength(text);
  int? cut;
  for (final opener in _situationOpeners) {
    final i = flat.indexOf(' ${_normalizeSameLength(opener)}');
    if (i > 0 && (cut == null || i < cut)) cut = i;
  }
  if (cut == null) return (note: text, mark: null);
  final note = text.substring(0, cut).trim();
  final mark = text.substring(cut).trim();
  if (note.isEmpty || mark.length < 4) return (note: text, mark: null);
  return (note: note, mark: mark);
}

/// Builds the running ledger for one person from their transactions.
PersonLedger buildPersonLedger({
  required PersonAccount person,
  required List<FekraTransaction> transactions,
}) {
  final mine = <FekraTransaction>[];
  for (final t in transactions) {
    final byId = t.personId != null && t.personId == person.id;
    final byName = t.personId == null && t.personName != null && samePersonName(t.personName!, person.name);
    if (byId || byName) mine.add(t);
  }
  mine.sort((a, b) => a.date.compareTo(b.date));

  var running = person.openingBalance;
  final entries = <PersonLedgerEntry>[];
  final unclassified = <FekraTransaction>[];
  for (final t in mine) {
    if (t.debtDirection == 'unknown' || (t.debtDirection == null && t.personName != null)) {
      unclassified.add(t);
      continue;
    }
    running += debtDelta(t.debtDirection, t.amount);
    entries.add(PersonLedgerEntry(transaction: t, runningBalance: running));
  }
  // Newest first for display.
  final shown = entries.reversed.toList();
  return PersonLedger(
    person: person,
    entries: shown,
    unclassified: unclassified.reversed.toList(),
  );
}
