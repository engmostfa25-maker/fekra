/// أدوات ميرا: البيانات اللي المساعد بيطلبها بنفسه بدل ما تتبعتله كلها مرة واحدة.
///
/// كل أداة بتشتغل على الجهاز جوه [FekraState] وبترجع سطور حقيقية (تاريخ، مبلغ،
/// اتجاه). الأرقام اللي بترجع هي الأرقام الوحيدة اللي مسموح للمساعد يقولها —
/// البوابة في companion_gates.dart هي اللي بتتأكد من ده.
library;

import '../../../models/fekra_models.dart';
import '../../../models/kids_models.dart';
import '../../../providers/fekra_provider.dart';
import '../../people/person_ledger.dart';

/// نتيجة أداة واحدة. [numbers] كل الأرقام اللي ظهرت في النتيجة (بصيغتها
/// الخام) و[names] أسماء الناس اللي النتيجة بتخصهم.
class CompanionToolResult {
  final String name;
  final Map<String, dynamic> data;

  const CompanionToolResult({
    required this.name,
    required this.data,
  });

  /// كل الأرقام اللي ظهرت في النتيجة، من أول المستوى لآخر واحد.
  Set<String> get numbers => _collectNumbers(data);

  bool get hasRows {
    final rows = data['records'] ?? data['rows'] ?? data['movements'];
    return rows is List && rows.isNotEmpty;
  }
}

Set<String> _collectNumbers(Object? value) {
  final out = <String>{};
  void walk(Object? v) {
    if (v == null) return;
    if (v is num) {
      out.add(_plainNumber(v));
    } else if (v is String) {
      for (final m in RegExp(r'\d+(?:[.,]\d+)?').allMatches(v)) {
        out.add(m.group(0)!.replaceAll(',', ''));
      }
    } else if (v is Iterable) {
      for (final item in v) {
        walk(item);
      }
    } else if (v is Map) {
      for (final item in v.values) {
        walk(item);
      }
    }
  }

  walk(value);
  return out;
}

String _plainNumber(num v) {
  if (v == v.roundToDouble()) return v.round().toString();
  return v.toString();
}

String _day(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

/// أسماء الأدوات ووصفها. دي اللي بتتبعت للموديل عشان يعرف يطلب إيه.
const List<Map<String, String>> companionToolCatalogue = [
  {
    'name': 'get_person_ledger',
    'args': 'person (نص الاسم), from?, to?',
    'returns': 'سطور الشخص: تاريخ، مبلغ، اتجاه، ملاحظة، والرصيد بعد كل سطر',
  },
  {
    'name': 'get_transactions',
    'args': 'from, to, type?, category?, person?, limit?',
    'returns': 'الحركات في الفترة: تاريخ، مبلغ، نوع، تصنيف، ملاحظة',
  },
  {
    'name': 'get_debts_summary',
    'args': '—',
    'returns': 'إجمالي اللي ليه عند الناس وإجمالي اللي عليه، محسوبين من السطور',
  },
  {
    'name': 'get_events',
    'args': 'from, to',
    'returns': 'المواعيد في الفترة بعد فتح المتكرر: تاريخ، بداية، نهاية، عنوان',
  },
  {
    'name': 'get_work_hours',
    'args': '—',
    'returns': 'أيام الشغل، بداية ونهاية الشغل، يوم القبض',
  },
  {
    'name': 'get_goals',
    'args': '—',
    'returns': 'الأهداف: الاسم، المحوّش، الهدف، النسبة',
  },
  {
    'name': 'get_commitments',
    'args': '—',
    'returns': 'الالتزامات: الاسم، الشهري، الشهور الفاضلة، يوم الاستحقاق',
  },
  {
    'name': 'get_projects',
    'args': '—',
    'returns': 'شغل الحر: العميل، الإجمالي، المستلم، المتبقي، التسليم',
  },
  {
    'name': 'get_kids_lessons',
    'args': '—',
    'returns': 'دروس الأولاد: الولد، الدرس، المبلغ، اليوم، نوع الدفع',
  },
  {
    'name': 'propose_transaction',
    'args': 'type, amount, category?, note?, person?, date?',
    'returns': 'اقتراح حركة بس — مفيش حفظ. الحفظ بيحصل لما المستخدم يوافق',
  },
  {
    'name': 'propose_event',
    'args': 'title, start, end?, recurrence?',
    'returns': 'اقتراح ميعاد بس — مفيش حفظ',
  },
];

/// الأدوات اللي بتكتب. لازم تفضل فاضية: مفيش أداة بتكتب في التطبيق، كل
/// التسجيل بيعدي على شاشة الموافقة.
const Set<String> companionWritingTools = {};

/// بينفّذ أداة واحدة. بيرجع null لو الأداة مش معروفة.
CompanionToolResult? executeCompanionTool(
  FekraState state,
  String name,
  Map<String, dynamic> args, {
  required DateTime now,
}) {
  switch (name) {
    case 'get_person_ledger':
      return _personLedger(state, args);
    case 'get_transactions':
      return _transactions(state, args, now: now);
    case 'get_debts_summary':
      return _debtsSummary(state);
    case 'get_events':
      return _events(state, args, now: now);
    case 'get_work_hours':
      return _workHours(state);
    case 'get_goals':
      return _goals(state);
    case 'get_commitments':
      return _commitments(state);
    case 'get_projects':
      return _projects(state);
    case 'get_kids_lessons':
      return _kidsLessons(state);
    case 'propose_transaction':
      return _proposeTransaction(args, now: now);
    case 'propose_event':
      return _proposeEvent(args);
    default:
      return null;
  }
}

String _norm(String s) {
  var t = s.trim();
  t = t.replaceAll(RegExp(r'[\u064B-\u0652\u0670\u0640]'), '');
  t = t.replaceAll('أ', 'ا').replaceAll('إ', 'ا').replaceAll('آ', 'ا');
  t = t.replaceAll('ى', 'ي').replaceAll('ة', 'ه');
  return t.toLowerCase();
}

PersonAccount? _findPerson(FekraState state, String? query) {
  if (query == null || query.trim().isEmpty) return null;
  final q = _norm(query);
  for (final p in state.people) {
    if (_norm(p.name) == q) return p;
  }
  for (final p in state.people) {
    if (_norm(p.name).contains(q) || q.contains(_norm(p.name))) return p;
  }
  return null;
}

CompanionToolResult _personLedger(FekraState state, Map<String, dynamic> args) {
  final person = _findPerson(state, args['person']?.toString());
  if (person == null) {
    return CompanionToolResult(
      name: 'get_person_ledger',
      data: {
        'found': false,
        'query': args['person']?.toString() ?? '',
        'people_count': state.people.length,
      },
    );
  }
  final from = DateTime.tryParse(args['from']?.toString() ?? '');
  final to = DateTime.tryParse(args['to']?.toString() ?? '');
  final ledger = buildPersonLedger(
    person: person,
    transactions: state.transactions.where((t) {
      if (from != null && t.date.isBefore(from)) return false;
      if (to != null && t.date.isAfter(to.add(const Duration(days: 1)))) {
        return false;
      }
      return true;
    }).toList(),
  );
  final records = <Map<String, dynamic>>[];
  for (final e in ledger.entries) {
    final t = e.transaction;
    records.add({
      'date': _day(t.date),
      'amount': t.amount.round(),
      'direction': t.debtDirection ?? 'unknown',
      'note': t.description.trim(),
      'balance_after': e.runningBalance.round(),
    });
  }
  for (final t in ledger.unclassified) {
    records.add({
      'date': _day(t.date),
      'amount': t.amount.round(),
      'direction': 'unknown',
      'note': t.description.trim(),
    });
  }
  records.sort((a, b) => (b['date'] as String).compareTo(a['date'] as String));
  return CompanionToolResult(
    name: 'get_person_ledger',
    data: {
      'found': true,
      'name': person.name,
      'net_balance': person.netBalance.round(),
      'records': records,
      'records_count': records.length,
      'records_total': records.fold<num>(0, (a, r) => a + (r['amount'] as num)).round(),
      if (records.isNotEmpty) 'first_recorded_date': records.last['date'],
      if (records.isNotEmpty) 'last_recorded_date': records.first['date'],
      'unclassified_count': ledger.unclassified.length,
    },
  );
}

CompanionToolResult _transactions(
  FekraState state,
  Map<String, dynamic> args, {
  required DateTime now,
}) {
  final from = DateTime.tryParse(args['from']?.toString() ?? '') ??
      DateTime(now.year, now.month, 1);
  final to = DateTime.tryParse(args['to']?.toString() ?? '') ?? now;
  final typeArg = args['type']?.toString();
  final category = args['category']?.toString();
  final person = _findPerson(state, args['person']?.toString());
  final limit = (args['limit'] as num?)?.toInt() ?? 50;
  final rows = <Map<String, dynamic>>[];
  for (final t in state.transactions) {
    if (t.date.isBefore(from)) continue;
    if (t.date.isAfter(to.add(const Duration(days: 1)))) continue;
    if (typeArg == 'expense' && t.type != TransactionType.expense) continue;
    if (typeArg == 'income' && t.type != TransactionType.income) continue;
    if (category != null &&
        category.trim().isNotEmpty &&
        !_norm(t.category).contains(_norm(category))) {
      continue;
    }
    if (person != null &&
        _norm(t.personName ?? '') != _norm(person.name) &&
        t.personId != person.id) {
      continue;
    }
    rows.add({
      'date': _day(t.date),
      'amount': t.amount.round(),
      'type': t.type.name,
      'category': t.category,
      'note': t.description.trim(),
      if ((t.personName ?? '').trim().isNotEmpty) 'person': t.personName,
    });
  }
  rows.sort((a, b) => (b['date'] as String).compareTo(a['date'] as String));
  final shown = rows.take(limit).toList();
  return CompanionToolResult(
    name: 'get_transactions',
    data: {
      'from': _day(from),
      'to': _day(to),
      'rows': shown,
      'count': shown.length,
      'total': shown.fold<num>(0, (a, r) => a + (r['amount'] as num)).round(),
    },
  );
}

CompanionToolResult _debtsSummary(FekraState state) {
  final rows = <Map<String, dynamic>>[];
  var owedToUser = 0.0;
  var userOwes = 0.0;
  for (final p in state.people) {
    final balance = p.netBalance.roundToDouble();
    if (balance > 0) owedToUser += balance;
    if (balance < 0) userOwes += -balance;
    if (balance != 0) {
      rows.add({
        'name': p.name,
        'net_balance': balance.round(),
        'they_owe_user': balance > 0 ? balance.round() : 0,
        'user_owes_them': balance < 0 ? (-balance).round() : 0,
      });
    }
  }
  return CompanionToolResult(
    name: 'get_debts_summary',
    data: {
      'owed_to_user_total': owedToUser.round(),
      'user_owes_total': userOwes.round(),
      'net_total': (owedToUser - userOwes).round(),
      'people_count': rows.length,
      'rows': rows,
    },
  );
}

CompanionToolResult _events(
  FekraState state,
  Map<String, dynamic> args, {
  required DateTime now,
}) {
  final from = DateTime.tryParse(args['from']?.toString() ?? '') ?? now;
  final to = DateTime.tryParse(args['to']?.toString() ?? '') ??
      now.add(const Duration(days: 7));
  final rows = <Map<String, dynamic>>[];
  for (final e in state.eventsBetween(from, to)) {
    rows.add({
      'date': _day(e.startTime),
      'start': e.startTime.hour * 60 + e.startTime.minute,
      'end': e.endTime.hour * 60 + e.endTime.minute,
      'title': e.title,
      'type': e.type.name,
    });
  }
  return CompanionToolResult(
    name: 'get_events',
    data: {
      'from': _day(from),
      'to': _day(to),
      'rows': rows,
      'count': rows.length,
    },
  );
}

CompanionToolResult _workHours(FekraState state) {
  final p = state.profile;
  return CompanionToolResult(
    name: 'get_work_hours',
    data: {
      'days': p.workDays,
      'start_hour': p.workStartHour,
      'end_hour': p.workEndHour,
      'salary_day': p.salaryDay,
    },
  );
}

CompanionToolResult _goals(FekraState state) {
  final rows = <Map<String, dynamic>>[];
  var total = 0.0;
  for (final g in state.goals) {
    total += g.savedAmount;
    rows.add({
      'name': g.title,
      'saved': g.savedAmount.round(),
      'target': g.targetAmount.round(),
      'progress_pct': g.targetAmount <= 0
          ? 0
          : ((g.savedAmount / g.targetAmount) * 100).round(),
    });
  }
  return CompanionToolResult(
    name: 'get_goals',
    data: {'rows': rows, 'count': rows.length, 'total_saved': total.round()},
  );
}

CompanionToolResult _commitments(FekraState state) {
  final rows = <Map<String, dynamic>>[];
  var monthly = 0.0;
  for (final c in state.commitments) {
    monthly += c.monthlyAmount;
    rows.add({
      'name': c.title,
      'monthly': c.monthlyAmount.round(),
      'months_left': c.remainingMonths,
      'due_day': c.dueDay,
    });
  }
  return CompanionToolResult(
    name: 'get_commitments',
    data: {
      'rows': rows,
      'count': rows.length,
      'monthly_total': monthly.round(),
    },
  );
}

CompanionToolResult _projects(FekraState state) {
  final rows = <Map<String, dynamic>>[];
  var remaining = 0.0;
  for (final p in state.projects) {
    final left = p.totalAmount - p.receivedAmount;
    remaining += left;
    rows.add({
      'client': p.client,
      'title': p.title,
      'total': p.totalAmount.round(),
      'received': p.receivedAmount.round(),
      'remaining': left.round(),
      'due': _day(p.dueDate),
    });
  }
  return CompanionToolResult(
    name: 'get_projects',
    data: {
      'rows': rows,
      'count': rows.length,
      'total_remaining': remaining.round(),
    },
  );
}

CompanionToolResult _kidsLessons(FekraState state) {
  final kids = {for (final k in state.kids) k.id: k.name};
  final rows = <Map<String, dynamic>>[];
  var monthly = 0.0;
  for (final l in state.kidLessons) {
    if (l.isMonthly) monthly += l.amount;
    rows.add({
      'kid': kids[l.kidId] ?? '',
      'lesson': l.subject,
      'amount': l.amount.round(),
      'day': l.day,
      'billing': l.billing,
    });
  }
  return CompanionToolResult(
    name: 'get_kids_lessons',
    data: {
      'rows': rows,
      'count': rows.length,
      'monthly_total': monthly.round(),
    },
  );
}

CompanionToolResult _proposeTransaction(
  Map<String, dynamic> args, {
  required DateTime now,
}) {
  final amount = (args['amount'] as num?)?.round() ?? 0;
  final type = args['type']?.toString() ?? 'expense';
  final note = args['note']?.toString().trim() ?? '';
  final person = args['person']?.toString().trim() ?? '';
  final date = DateTime.tryParse(args['date']?.toString() ?? '') ?? now;
  final label = type == 'income' ? 'دخل' : 'مصروف';
  final summary = '$label ${amount.toString()} جنيه'
      '${note.isEmpty ? '' : ' - $note'}'
      '${person.isEmpty ? '' : ' - $person'}'
      ' (${_day(date)})';
  return CompanionToolResult(
    name: 'propose_transaction',
    data: {
      'proposal': true,
      'saved': false,
      'type': type,
      'amount': amount,
      'note': note,
      'person': person,
      'date': _day(date),
      'summary': summary,
    },
  );
}

CompanionToolResult _proposeEvent(Map<String, dynamic> args) {
  final title = args['title']?.toString().trim() ?? '';
  final start = DateTime.tryParse(args['start']?.toString() ?? '');
  final recurrence = args['recurrence']?.toString().trim() ?? '';
  return CompanionToolResult(
    name: 'propose_event',
    data: {
      'proposal': true,
      'saved': false,
      'title': title,
      if (start != null) 'date': _day(start),
      if (start != null) 'start': start.hour * 60 + start.minute,
      if (recurrence.isNotEmpty) 'recurrence': recurrence,
      'summary': 'ميعاد $title'
          '${start == null ? '' : ' (${_day(start)})'}'
          '${recurrence.isEmpty ? '' : ' - $recurrence'}',
    },
  );
}

/// شكل الحالة المصغّر اللي بيتبعت مع كل تيرن بدل الداتا كلها.
Map<String, dynamic> buildToolIndex(FekraState state, DateTime now) => {
      'first_name': state.profile.fullName.trim().split(' ').first,
      'currency': state.profile.currency,
      'people_count': state.people.length,
      'transactions_count': state.transactions.length,
      'events_count': state.events.length,
      'goals_count': state.goals.length,
      'commitments_count': state.commitments.length,
      'projects_count': state.projects.length,
      'kids_count': state.kids.length,
      'today': _day(now),
    };

/// للاختبارات: هل الأداة دي بتكتب؟
bool toolWrites(String name) => companionWritingTools.contains(name);

/// مسمّى الولد في درس، للاختبارات والتقارير.
String kidNameOf(FekraState state, KidLesson lesson) =>
    state.kids.where((k) => k.id == lesson.kidId).map((k) => k.name).firstOrNull ??
    '';
