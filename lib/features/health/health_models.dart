import 'dart:convert';

/// المية والوزن. بيانات صحية، فبتفضل على الجهاز ومابتترفعش للسحابة.

/// سجل شرب المية النهاردة: مفتاح اليوم -> مللي.
class WaterLog {
  /// هدف المية = ٣٥ مل لكل كيلو من وزن المستخدم، وده اللي مكتوب على الشاشة
  /// صريح. لو مفيش وزن مسجل بنستخدم ٢ لتر كبداية معلنة.
  static const int mlPerKg = 35;
  static const int defaultMl = 2000;

  final Map<String, int> byDay;

  const WaterLog({this.byDay = const {}});

  static String dayKey(DateTime now) {
    final m = now.month.toString().padLeft(2, '0');
    final d = now.day.toString().padLeft(2, '0');
    return '${now.year}-$m-$d';
  }

  int today(DateTime now) => byDay[dayKey(now)] ?? 0;

  static int goalFor(double? weightKg) {
    if (weightKg == null || weightKg <= 0) return defaultMl;
    final goal = (weightKg * mlPerKg).round();
    return goal.clamp(1000, 5000);
  }

  WaterLog add(DateTime now, int ml) {
    final key = dayKey(now);
    final next = Map<String, int>.from(byDay)..[key] = (today(now) + ml).clamp(0, 20000);
    return WaterLog(byDay: _prune(next, now));
  }

  WaterLog undo(DateTime now) => add(now, -250);

  Map<String, int> _prune(Map<String, int> source, DateTime now) {
    final keep = {dayKey(now), dayKey(now.subtract(const Duration(days: 1)))};
    final out = <String, int>{};
    source.forEach((k, v) {
      if (keep.contains(k)) out[k] = v;
    });
    return out;
  }

  Map<String, dynamic> toJson() => {'byDay': byDay};

  static WaterLog fromJson(dynamic raw) {
    if (raw is! Map) return const WaterLog();
    final map = <String, int>{};
    final inner = raw['byDay'];
    if (inner is Map) {
      inner.forEach((k, v) {
        if (v is num) map[k.toString()] = v.toInt();
      });
    }
    return WaterLog(byDay: map);
  }
}

class WeightEntry {
  final DateTime date;
  final double kg;

  const WeightEntry({required this.date, required this.kg});

  Map<String, dynamic> toJson() => {'date': date.toIso8601String(), 'kg': kg};

  static WeightEntry? fromJson(dynamic raw) {
    if (raw is! Map) return null;
    final date = DateTime.tryParse((raw['date'] ?? '').toString());
    final kg = (raw['kg'] as num?)?.toDouble();
    if (date == null || kg == null || kg <= 0) return null;
    return WeightEntry(date: date, kg: kg);
  }
}

/// سجل الوزن، الأحدث الأول.
class WeightLog {
  final List<WeightEntry> entries;

  const WeightLog({this.entries = const []});

  double? get latest => entries.isEmpty ? null : entries.first.kg;

  /// الفرق عن القراءة اللي قبلها (سالب = نزل).
  double? get change {
    if (entries.length < 2) return null;
    return entries.first.kg - entries[1].kg;
  }

  WeightLog add(DateTime now, double kg) {
    final day = DateTime(now.year, now.month, now.day);
    final rest = entries.where((e) =>
        !(e.date.year == day.year && e.date.month == day.month && e.date.day == day.day));
    final next = [WeightEntry(date: day, kg: kg), ...rest]
      ..sort((a, b) => b.date.compareTo(a.date));
    return WeightLog(entries: next.take(120).toList());
  }

  Map<String, dynamic> toJson() => {'entries': entries.map((e) => e.toJson()).toList()};

  static WeightLog fromJson(dynamic raw) {
    if (raw is! Map) return const WeightLog();
    final list = raw['entries'];
    if (list is! List) return const WeightLog();
    final entries = list.map(WeightEntry.fromJson).whereType<WeightEntry>().toList()
      ..sort((a, b) => b.date.compareTo(a.date));
    return WeightLog(entries: entries);
  }

  String toStorage() => jsonEncode(toJson());
}
