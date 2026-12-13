import '../models/parsed_command_models.dart';

/// تصريح تأكيد: بيتولد بس من زرار التأكيد في شاشة المراجعة، وبيتستهلك مرة واحدة.
class ConfirmationToken {
  final String id;
  final String fingerprint;
  const ConfirmationToken._(this.id, this.fingerprint);
}

/// بوابة التأكيد.
///
/// المشكلة اللي البوابة دي بتسدّها: المساعد كان بيجهّز أمر، والتطبيق يفتح شاشة
/// المراجعة مليانة كلام من عند المساعد، وأي دوسة "حفظ" بتحفظ اللي المساعد
/// اخترعه. دلوقتي الحفظ نفسه بيرفض أي أمر مااتأكدش صريح، حتى لو حد نادى
/// دالة الحفظ من مكان تاني في الكود.
class ConfirmationGate {
  static final Map<String, String> _issued = <String, String>{};
  static int _counter = 0;

  /// بتتنادى من زرار التأكيد بس، على الأمر النهائي اللي المستخدم شافه.
  static ConfirmationToken issue(ParsedCommandResponse response) {
    _counter++;
    final id = '${DateTime.now().microsecondsSinceEpoch}-$_counter';
    final fingerprint = _fingerprintOf(response);
    _issued[id] = fingerprint;
    return ConfirmationToken._(id, fingerprint);
  }

  /// بترفض لو التصريح مش موجود (اتستهلك أو مااتعملش)، أو لو الأمر اتغيّر
  /// بعد التأكيد.
  static void consume(ConfirmationToken token, ParsedCommandResponse response) {
    final expected = _issued[token.id];
    if (expected == null) {
      throw StateError('الحفظ مرفوض: مفيش تأكيد صريح من المستخدم للأمر ده.');
    }
    if (expected != _fingerprintOf(response)) {
      throw StateError('الحفظ مرفوض: الأمر اتغيّر بعد التأكيد، لازم يتأكد تاني.');
    }
    _issued.remove(token.id);
  }

  /// تصريح مزيّف للتستات بس: بيتأكد إن الحفظ بيرفض أي تصريح مش صادر من التأكيد.
  static ConfirmationToken forgedForTest() => const ConfirmationToken._('forged', 'forged');

  /// للحفظ في التستات بس.
  static void resetForTest() => _issued.clear();

  static String _fingerprintOf(ParsedCommandResponse response) {
    final parts = <String>[
      for (final e in response.events) 'e:${e.title}:${e.startTime.toIso8601String()}',
      for (final t in response.transactions) 't:${t.type}:${t.amount}:${t.note}',
      for (final d in response.debts) 'd:${d.personName}:${d.amount}:${d.direction}',
      for (final c in response.commitments) 'c:${c.title}:${c.monthlyAmount}:${c.totalMonths}',
      for (final p in response.projects) 'p:${p.title}:${p.totalAmount}:${p.client}',
    ];
    return parts.join('|');
  }
}
