/// عنصر بتاريخ: فاتورة أو ورقة رسمية أو مناسبة. الحساب محلي بالكامل.

enum DatedKind { bill, document, occasion }

class DatedItem {
  final String id;
  final String title;
  final DatedKind kind;

  /// تاريخ الاستحقاق أو الانتهاء أو المناسبة (يوم، من غير ساعة).
  final DateTime date;

  /// المبلغ للفواتير، والهدية للمناسبات. اختياري.
  final double? amount;

  /// الفاتورة بتتكرر كل شهر.
  final bool monthly;

  /// خلصت/اتدفعت/اتعملت.
  final bool done;

  final String note;

  const DatedItem({
    required this.id,
    required this.title,
    required this.kind,
    required this.date,
    this.amount,
    this.monthly = false,
    this.done = false,
    this.note = '',
  });

  static DateTime dayOf(DateTime at) => DateTime(at.year, at.month, at.day);

  /// الأيام الباقية: النهاردة صفر، وبكرة واحد، واللي فات سالب.
  int daysLeft(DateTime now) => dayOf(date).difference(dayOf(now)).inDays;

  bool overdue(DateTime now) => !done && daysLeft(now) < 0;

  DatedItem copyWith({
    String? title,
    DateTime? date,
    double? amount,
    bool? monthly,
    bool? done,
    String? note,
  }) =>
      DatedItem(
        id: id,
        title: title ?? this.title,
        kind: kind,
        date: date ?? this.date,
        amount: amount ?? this.amount,
        monthly: monthly ?? this.monthly,
        done: done ?? this.done,
        note: note ?? this.note,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'kind': kind.name,
        'date': date.toIso8601String(),
        'amount': amount,
        'monthly': monthly,
        'done': done,
        'note': note,
      };

  static DatedItem? fromJson(dynamic raw) {
    if (raw is! Map) return null;
    final date = DateTime.tryParse((raw['date'] ?? '').toString());
    final title = (raw['title'] ?? '').toString();
    if (date == null || title.trim().isEmpty) return null;
    final kindName = (raw['kind'] ?? '').toString();
    final kind = DatedKind.values.firstWhere(
      (k) => k.name == kindName,
      orElse: () => DatedKind.bill,
    );
    return DatedItem(
      id: (raw['id'] ?? '').toString(),
      title: title,
      kind: kind,
      date: date,
      amount: (raw['amount'] as num?)?.toDouble(),
      monthly: raw['monthly'] as bool? ?? false,
      done: raw['done'] as bool? ?? false,
      note: (raw['note'] ?? '').toString(),
    );
  }
}

class DatedBook {
  final List<DatedItem> items;

  const DatedBook({this.items = const []});

  List<DatedItem> of(DatedKind kind, DateTime now) {
    final list = items.where((i) => i.kind == kind).toList()
      ..sort((a, b) => a.date.compareTo(b.date));
    return list;
  }

  /// اللي مستحق خلال [days] يوم (أو فات).
  List<DatedItem> dueSoon(DatedKind kind, DateTime now, {int days = 7}) =>
      of(kind, now).where((i) => !i.done && i.daysLeft(now) <= days).toList();

  DatedBook add(DatedItem item) => DatedBook(items: [...items, item]);

  DatedBook replace(DatedItem item) =>
      DatedBook(items: items.map((i) => i.id == item.id ? item : i).toList());

  DatedBook remove(String id) => DatedBook(items: items.where((i) => i.id != id).toList());

  Map<String, dynamic> toJson() => {'items': items.map((i) => i.toJson()).toList()};

  static DatedBook fromJson(dynamic raw) {
    if (raw is! Map) return const DatedBook();
    final list = raw['items'];
    if (list is! List) return const DatedBook();
    return DatedBook(items: list.map(DatedItem.fromJson).whereType<DatedItem>().toList());
  }
}
