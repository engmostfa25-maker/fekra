/// تعريف العادة ويوم اتعملت فيه، كسجلين منفصلين بيتزامنوا مع الحساب.
///
/// اليوم سجل لوحده بمفتاح `habitId|yyyy-mm-dd` عشان الدمج بين الأجهزة يبقى
/// اتحاد: اليوم اللي اتعمل على أي جهاز يفضل موجود، واليوم اللي بيتشال بيبقى
/// tombstone زي أي سجل تاني.
class HabitDef {
  const HabitDef({required this.id, required this.title});

  final String id;
  final String title;

  Map<String, dynamic> toJson() => {'id': id, 'title': title};

  static HabitDef fromJson(Map<String, dynamic> json) =>
      HabitDef(id: json['id'].toString(), title: json['title']?.toString() ?? '');

  static List<HabitDef> listFromJson(dynamic raw) {
    if (raw is! List) return const [];
    return raw
        .whereType<Map>()
        .map((m) => HabitDef.fromJson(Map<String, dynamic>.from(m)))
        .where((h) => h.id.isNotEmpty && h.title.trim().isNotEmpty)
        .toList();
  }
}

class HabitDay {
  const HabitDay({required this.habitId, required this.day});

  final String habitId;

  /// اليوم من غير ساعة.
  final DateTime day;

  static String idFor(String habitId, DateTime day) =>
      '$habitId|${day.toIso8601String().substring(0, 10)}';

  String get id => idFor(habitId, day);

  Map<String, dynamic> toJson() => {
        'id': id,
        'habitId': habitId,
        'day': day.toIso8601String().substring(0, 10),
      };

  static HabitDay fromJson(Map<String, dynamic> json) => HabitDay(
        habitId: json['habitId']?.toString() ?? '',
        day: DateTime.parse(json['day'].toString()),
      );

  static List<HabitDay> listFromJson(dynamic raw) {
    if (raw is! List) return const [];
    final out = <HabitDay>[];
    for (final m in raw.whereType<Map>()) {
      try {
        final d = HabitDay.fromJson(Map<String, dynamic>.from(m));
        if (d.habitId.isNotEmpty) out.add(d);
      } catch (_) {}
    }
    return out;
  }
}
