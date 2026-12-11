/// بوابات الرد: قواعد المستخدم متتنفذة في الكود، مش مكتوبة في البرومبت وبس.
///
/// كل بوابة بترجع مخالفة واحدة على الأقل لو الرد مش مطابق، والرد بيتصلّح أو
/// بيتبدّل بسطر محدد. الترتيب مهم: G1 (مفيش رقم من غير سطر) الأول.
library;

import 'companion_tools.dart';
import 'money_verdict.dart';

class GateViolation {
  final String gate;
  final String detail;

  const GateViolation(this.gate, this.detail);

  @override
  String toString() => '$gate: $detail';
}

class GateOutcome {
  final String text;
  final List<GateViolation> violations;
  final bool replaced;

  const GateOutcome({
    required this.text,
    required this.violations,
    required this.replaced,
  });

  bool get clean => violations.isEmpty;
}

/// الأرقام العربية الهندية اللي المستخدم ممكن يشوفها في الرد.
const Map<String, String> _arabicDigits = {
  '٠': '0',
  '١': '1',
  '٢': '2',
  '٣': '3',
  '٤': '4',
  '٥': '5',
  '٦': '6',
  '٧': '7',
  '٨': '8',
  '٩': '9',
};

String normalizeDigits(String input) {
  var out = input;
  _arabicDigits.forEach((from, to) => out = out.replaceAll(from, to));
  // ١٠٬٠٠٠ و 10,000
  out = out.replaceAll('٬', '').replaceAll(',', '');
  return out;
}

/// كل الأرقام اللي في نص، من غير فواصل الآلاف.
List<String> numbersIn(String text) {
  final out = <String>[];
  for (final m in RegExp(r'\d+(?:\.\d+)?').allMatches(normalizeDigits(text))) {
    out.add(m.group(0)!);
  }
  return out;
}

/// أرقام مسموحة إضافية: أجزاء التواريخ والأوقات والسنة.
bool _isContextNumber(String n) {
  final v = double.tryParse(n);
  if (v == null) return false;
  if (v == v.roundToDouble()) {
    final i = v.round();
    if (i >= 1900 && i <= 2200) return true; // سنة
    if (i >= 0 && i <= 60) return true; // يوم/شهر/دقيقة/عدد
  }
  return false;
}

const _absencePhrases = [
  'مش مسجلة',
  'مش مسجل',
  'مفيش تفاصيل',
  'مفيش حركات',
  'مفيش سطور',
  'مش موجودة في السجل',
];

const _writeClaims = ['سجلت', 'حفظت', 'ضفت', 'اتسجل', 'تم التسجيل', 'تم الحفظ'];

/// بيطبّق بوابات الرد على [draft] بمعلومات التيرن.
///
/// [results] نتايج الأدوات في التيرن ده. [personName] الشخص اللي السؤال عنه.
/// [otherPeopleNames] أسماء الناس التانية (لازم الرد ما يذكرهمش).
/// [wroteThisTurn] صح بس لو التطبيق نفسه حفظ حاجة بعد موافقة المستخدم.
GateOutcome applyCompanionGates({
  required String draft,
  required List<CompanionToolResult> results,
  String? personName,
  List<String> otherPeopleNames = const [],
  bool wroteThisTurn = false,
  MoneyVerdict? moneyVerdictForTurn,
}) {
  final violations = <GateViolation>[];

  // G5/G6: الفلوس. مفيش تلطيف ومفيش تهويل — الحكم من الأرقام وبأجزائه.
  if (moneyVerdictForTurn != null) {
    final money = _moneyGate(draft, moneyVerdictForTurn);
    if (money != null) return money;
  }
  final allowed = <String>{};
  var rowsSeen = false;
  for (final r in results) {
    allowed.addAll(r.numbers);
    if (r.hasRows) rowsSeen = true;
  }

  // G1: مفيش رقم من غير سطر في النتيجة.
  for (final n in numbersIn(draft)) {
    if (allowed.contains(n)) continue;
    if (_isContextNumber(n)) continue;
    final asDouble = double.tryParse(n);
    final closeEnough = asDouble != null &&
        allowed.any((a) {
          final av = double.tryParse(a);
          return av != null && (av - asDouble).abs() <= 0.5;
        });
    if (closeEnough) continue;
    violations.add(GateViolation('G1', 'رقم مش في السجلات: $n'));
    return GateOutcome(
      text: _noRecordLine(results),
      violations: violations,
      replaced: true,
    );
  }

  // G2: نطاق الشخص.
  if (personName != null && personName.trim().isNotEmpty) {
    final draftNorm = _norm(draft);
    for (final other in otherPeopleNames) {
      if (other.trim().isEmpty) continue;
      if (_norm(other) == _norm(personName)) continue;
      if (draftNorm.contains(_norm(other))) {
        violations.add(GateViolation('G2', 'اتكلم عن $other والسؤال عن $personName'));
        return GateOutcome(
          text: 'السؤال عن $personName. تحب أسألك عن حد تاني؟',
          violations: violations,
          replaced: true,
        );
      }
    }
  }

  // G3: مفيش كتابة من غير موافقة.
  if (!wroteThisTurn) {
    final claim = _writeClaims.firstWhere(
      (c) => _norm(draft).contains(_norm(c)),
      orElse: () => '',
    );
    if (claim.isNotEmpty) {
      violations.add(GateViolation('G3', 'قال إنه حفظ ($claim) ومحفظش'));
      final proposal = results.where((r) => r.data['proposal'] == true).toList();
      final summary = proposal.isEmpty
          ? ''
          : (proposal.first.data['summary']?.toString() ?? '');
      return GateOutcome(
        text: summary.isEmpty
            ? 'لسه محفظتش حاجة. تحب أسجّلها؟'
            : '$summary. أثبتها؟',
        violations: violations,
        replaced: true,
      );
    }
  }

  // G4: مفيش نفي للسجل وهو موجود.
  if (rowsSeen) {
    final absence = _absencePhrases.firstWhere(
      (p) => _norm(draft).contains(_norm(p)),
      orElse: () => '',
    );
    if (absence.isNotEmpty) {
      violations.add(GateViolation('G4', 'نفى السجل ($absence) وفيه سطور'));
      return GateOutcome(
        text: _recordsLine(results),
        violations: violations,
        replaced: true,
      );
    }
  }

  return GateOutcome(text: draft, violations: violations, replaced: false);
}

/// كلمات بتلطّف من غير حساب.
const _softeners = [
  'بسيطة',
  'بسيطه',
  'مش مشكلة',
  'مش مشكله',
  'متقلقش',
  'متقلقيش',
  'ولا يهمك',
  'مفيش مشكلة',
  'مفيش مشكله',
  'كلها هتتحل',
  'هتعدي',
];

/// كلمات بتقول إنه في مشكلة.
const _troubleClaims = [
  'مزنوق',
  'مزنوقة',
  'مزنوقه',
  'ناقص',
  'مش هتقدر',
  'مش هينفع',
  'مش لاحق',
  'مفلس',
  'قافل معاك',
];

/// بوابات الفلوس: بترجع null لو الرد مطابق، أو رد بديل فيه الحساب.
GateOutcome? _moneyGate(String draft, MoneyVerdict v) {
  final t = _norm(draft);
  final saysProblem = _troubleClaims.any(t.contains);
  final saysSoft = _softeners.any(t.contains);

  if (v.kind == MoneyVerdictKind.unknown && saysProblem) {
    return GateOutcome(
      text: v.sentence,
      violations: const [
        GateViolation('G6', 'حكم على الفلوس من غير أرقام كفاية'),
      ],
      replaced: true,
    );
  }
  if (v.kind == MoneyVerdictKind.shortfall && saysSoft) {
    return GateOutcome(
      text: v.sentence,
      violations: const [
        GateViolation('G5', 'لطّف الوضع وأرقامه فيها نقص'),
      ],
      replaced: true,
    );
  }
  if ((v.kind == MoneyVerdictKind.ok || v.kind == MoneyVerdictKind.tight) &&
      _troubleClaims.any(t.contains)) {
    // «مش هتقدر» و«ناقص» على أرقام سليمة = تهويل.
    return GateOutcome(
      text: v.sentence,
      violations: const [
        GateViolation('G6', 'هوّل الوضع وأرقامه مش بتقول كده'),
      ],
      replaced: true,
    );
  }
  return null;
}

String _norm(String s) {
  var t = s.trim();
  t = t.replaceAll(RegExp(r'[\u064B-\u0652\u0670\u0640]'), '');
  t = t.replaceAll('أ', 'ا').replaceAll('إ', 'ا').replaceAll('آ', 'ا');
  t = t.replaceAll('ى', 'ي').replaceAll('ة', 'ه');
  return t.toLowerCase();
}

/// سطر بديل لما الرد فيه رقم مش مسجل.
String _noRecordLine(List<CompanionToolResult> results) {
  for (final r in results) {
    final rows = r.data['records'] ?? r.data['rows'];
    if (rows is List && rows.isNotEmpty) {
      final first = rows.first;
      if (first is Map) {
        final amount = first['amount'];
        final date = first['date'];
        if (amount != null && date != null) {
          return 'مش لاقي حركة بالرقم ده. أحدث سطر عندي: $amount بتاريخ $date.';
        }
      }
    }
  }
  return 'مش لاقي حركة مسجلة بالرقم ده في التطبيق.';
}

/// سطر بديل لما الرد ينفي سطور موجودة.
String _recordsLine(List<CompanionToolResult> results) {
  for (final r in results) {
    final rows = r.data['records'] ?? r.data['rows'];
    if (rows is List && rows.isNotEmpty && rows.first is Map) {
      final first = rows.first as Map;
      final amount = first['amount'];
      final date = first['date'];
      if (amount != null && date != null) {
        return 'لأ، فيه سطور مسجلة. أحدثها $amount بتاريخ $date.';
      }
    }
  }
  return 'فيه سطور مسجلة عندي في التطبيق.';
}
