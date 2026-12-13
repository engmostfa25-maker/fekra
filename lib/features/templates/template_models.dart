/// قوالب العناصر: القالب بيحفظ شكل العملية اللي المستخدم بيكتبها كل مرة،
/// عشان يرجعها بدوسة واحدة بدل ما يكتبها من الأول.
///
/// التخزين جوه snapshot الحساب في `user_state` زي إعدادات المسلم،
/// من غير جدول جديد ومن غير migration، وبيشتغل أوفلاين مع باقي الحالة.
library;

import '../../models/fekra_models.dart';

/// الأنواع اللي القوالب بتشتغل عليها دلوقتي: عملية (مصروف/دخل) أو ميعاد.
enum TemplateKind { transaction, event }

String templateKindKey(TemplateKind kind) =>
    kind == TemplateKind.event ? 'event' : 'transaction';

TemplateKind templateKindFromKey(String? key) =>
    key == 'event' ? TemplateKind.event : TemplateKind.transaction;

/// قالب واحد: اسم المستخدم كتبه + القيم اللي بتتحط في الفورم.
/// `values` بتستخدم نفس أسماء الحقول اللي الشيت بيقراها، فمفيش تحويل في النص.
class ItemTemplate {
  final String id;
  final TemplateKind kind;
  final String name;
  final Map<String, dynamic> values;
  final DateTime createdAt;

  const ItemTemplate({
    required this.id,
    required this.kind,
    required this.name,
    required this.values,
    required this.createdAt,
  });

  ItemTemplate copyWith({String? name, Map<String, dynamic>? values}) =>
      ItemTemplate(
        id: id,
        kind: kind,
        name: name ?? this.name,
        values: values ?? this.values,
        createdAt: createdAt,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'kind': templateKindKey(kind),
        'name': name,
        'values': values,
        'createdAt': createdAt.toIso8601String(),
      };

  /// بيرجع null لو السطر ناقص، عشان سطر بايظ ما يوقعش الحساب كله.
  static ItemTemplate? fromJson(Map<String, dynamic> map) {
    final id = map['id'] as String?;
    final name = map['name'] as String?;
    if (id == null || id.isEmpty || name == null || name.trim().isEmpty) {
      return null;
    }
    return ItemTemplate(
      id: id,
      kind: templateKindFromKey(map['kind'] as String?),
      name: name,
      values: map['values'] is Map
          ? Map<String, dynamic>.from(map['values'] as Map)
          : <String, dynamic>{},
      createdAt:
          DateTime.tryParse(map['createdAt'] as String? ?? '') ?? DateTime.now(),
    );
  }

  static List<ItemTemplate> listFromJson(dynamic raw) {
    if (raw is! List) return const [];
    final out = <ItemTemplate>[];
    for (final row in raw) {
      if (row is Map) {
        final t = ItemTemplate.fromJson(Map<String, dynamic>.from(row));
        if (t != null) out.add(t);
      }
    }
    return out;
  }
}

/// مفاتيح القيم لقالب العملية.
class TxTemplateValues {
  static const type = 'type'; // 'expense' | 'income'
  static const amount = 'amount'; // num
  static const description = 'description'; // String
  static const category = 'category'; // String
}

/// مفاتيح القيم لقالب الميعاد.
class EventTemplateValues {
  static const title = 'title'; // String
  static const eventType = 'eventType'; // EventType.name
  static const hour = 'hour'; // int (24h)
  static const minute = 'minute'; // int
  static const linkedAmount = 'linkedAmount'; // num?
}

/// رقم القالب بيتحول لنص الحقل زي ما المستخدم كتبه (من غير ٠.٠ زايدة).
String templateAmountText(dynamic value) {
  if (value is num) {
    return value == value.roundToDouble()
        ? value.toInt().toString()
        : value.toString();
  }
  return value?.toString() ?? '';
}

/// نوع الميعاد المحفوظ في القالب بيرجع لنوعه، ولو مش معروف بيرجع "شخصي".
EventType eventTypeFromName(String? name) => EventType.values.firstWhere(
      (e) => e.name == (name ?? ''),
      orElse: () => EventType.personal,
    );
