import '../../core/utils/time_format.dart';
import 'models/parsed_command_models.dart';

String _money(double v, String currency) {
  final s = v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toStringAsFixed(2);
  final c = currency.toUpperCase() == 'EGP' ? 'ج.م' : currency.toUpperCase();
  return '$s $c';
}

String _hm(DateTime d) => fmtTime12(d);

/// A short, concrete Arabic line describing what was actually saved,
/// for example "تم حفظ: مصروف 250 ج.م (غداء) • موعد: دكتور 4:00 م".
String buildSaveSummary(ParsedCommandResponse r) {
  final parts = <String>[];
  for (final t in r.transactions) {
    final kind = t.type == 'income' ? 'دخل' : 'مصروف';
    final note = t.note.trim().isNotEmpty ? t.note.trim() : t.category;
    parts.add('$kind ${_money(t.amount, t.currency)}${note.isEmpty ? '' : ' ($note)'}');
  }
  for (final d in r.debts) {
    final dir = switch (d.direction) {
      'lent_to_them' => 'سلفت ${d.personName}',
      'borrowed_from_them' => 'استلفت من ${d.personName}',
      'repayment_received' => 'استلمت من ${d.personName}',
      'repayment_paid' => 'سددت لـ ${d.personName}',
      _ => d.personName,
    };
    parts.add('$dir ${d.amount == d.amount.roundToDouble() ? d.amount.toStringAsFixed(0) : d.amount.toStringAsFixed(2)}');
  }
  for (final pr in r.projects) {
    parts.add('مشروع ${pr.title}');
  }
  for (final c in r.commitments) {
    parts.add('${c.title} ${c.monthlyAmount.toStringAsFixed(0)} شهرياً × ${c.totalMonths} شهور');
  }
  for (final e in r.events) {
    parts.add('${e.title} ${_hm(e.startTime)}');
  }
  if (r.skillPlanRequest != null) parts.add('خطة مهارة');
  final note = r.mergeNote;
  if (note != null && note.trim().isNotEmpty) parts.add(note.trim());
  final note = r.mergeNote;
  if (note != null && note.trim().isNotEmpty) parts.add(note.trim());
  if (parts.isEmpty) return 'تم الحفظ';
  if (parts.length > 3) {
    return 'تم حفظ ${parts.length} عمليات: ${parts.take(3).join(' • ')} …';
  }
  return 'تم حفظ: ${parts.join(' • ')}';
}
