import 'dart:convert';

import '../../core/arabic_text.dart';

/// أذكار الصباح والمساء: النص وعدده، وتقدّم المستخدم النهاردة.
///
/// النص متخزّن مع التطبيق من حصن المسلم (hisnmuslim.com) زي ما هو، من غير أي
/// تعديل. الحساب محلي: صفر سنت، مفيش أي نداء سيرفر ولا استدعاء موديل.
class AzkarItem {
  final int id;
  final String text;
  final int repeat;

  const AzkarItem({required this.id, required this.text, required this.repeat});
}

/// تقدّم اليوم: مفتاح «اليوم|رقم الذكر» -> العدد اللي اتقال.
class AzkarProgress {
  final Map<String, int> counts;
  final bool morningReminder;
  final bool eveningReminder;
  final int morningHour;
  final int morningMinute;
  final int eveningHour;
  final int eveningMinute;

  const AzkarProgress({
    this.counts = const {},
    this.morningReminder = true,
    this.eveningReminder = true,
    this.morningHour = 6,
    this.morningMinute = 30,
    this.eveningHour = 18,
    this.eveningMinute = 0,
  });

  static String dayKey(DateTime now) {
    final m = now.month.toString().padLeft(2, '0');
    final d = now.day.toString().padLeft(2, '0');
    return '${now.year}-$m-$d';
  }

  static String keyOf(DateTime now, int id) => '${dayKey(now)}|$id';

  int countOf(DateTime now, AzkarItem item) => counts[keyOf(now, item.id)] ?? 0;

  bool done(DateTime now, AzkarItem item) => countOf(now, item) >= item.repeat;

  int doneCount(DateTime now, List<AzkarItem> items) =>
      items.where((i) => done(now, i)).length;

  /// بيزوّد العدد واحد وبيقف عند المطلوب.
  AzkarProgress increment(DateTime now, AzkarItem item) {
    final key = keyOf(now, item.id);
    final current = counts[key] ?? 0;
    if (current >= item.repeat) return this;
    final next = Map<String, int>.from(counts)..[key] = current + 1;
    return copyWith(counts: _prune(next, now));
  }

  /// بيصفّر عدّاد اليوم كله (مفتاح اليوم من [dayKey] مش من نص التاريخ الكامل).
  AzkarProgress resetToday(DateTime now) {
    final today = dayKey(now);
    final next = Map<String, int>.from(counts)
      ..removeWhere((k, _) => k.startsWith('$today|'));
    return copyWith(counts: next);
  }

  /// بيسيب آخر يومين بس عشان الملف مايكبرش.
  Map<String, int> _prune(Map<String, int> source, DateTime now) {
    final keep = {dayKey(now), dayKey(now.subtract(const Duration(days: 1)))};
    final out = <String, int>{};
    source.forEach((k, v) {
      final day = k.split('|').first;
      if (keep.contains(day)) out[k] = v;
    });
    return out;
  }

  AzkarProgress copyWith({
    Map<String, int>? counts,
    bool? morningReminder,
    bool? eveningReminder,
    int? morningHour,
    int? morningMinute,
    int? eveningHour,
    int? eveningMinute,
  }) =>
      AzkarProgress(
        counts: counts ?? this.counts,
        morningReminder: morningReminder ?? this.morningReminder,
        eveningReminder: eveningReminder ?? this.eveningReminder,
        morningHour: morningHour ?? this.morningHour,
        morningMinute: morningMinute ?? this.morningMinute,
        eveningHour: eveningHour ?? this.eveningHour,
        eveningMinute: eveningMinute ?? this.eveningMinute,
      );

  Map<String, dynamic> toJson() => {
        'counts': counts,
        'morningReminder': morningReminder,
        'eveningReminder': eveningReminder,
        'morningHour': morningHour,
        'morningMinute': morningMinute,
        'eveningHour': eveningHour,
        'eveningMinute': eveningMinute,
      };

  static AzkarProgress fromJson(dynamic raw) {
    if (raw is! Map) return const AzkarProgress();
    final json = Map<String, dynamic>.from(raw);
    final counts = <String, int>{};
    final rawCounts = json['counts'];
    if (rawCounts is Map) {
      rawCounts.forEach((k, v) {
        if (v is num) counts[k.toString()] = v.toInt();
      });
    }
    return AzkarProgress(
      counts: counts,
      morningReminder: json['morningReminder'] as bool? ?? true,
      eveningReminder: json['eveningReminder'] as bool? ?? true,
      morningHour: (json['morningHour'] as num?)?.toInt() ?? 6,
      morningMinute: (json['morningMinute'] as num?)?.toInt() ?? 30,
      eveningHour: (json['eveningHour'] as num?)?.toInt() ?? 18,
      eveningMinute: (json['eveningMinute'] as num?)?.toInt() ?? 0,
    );
  }
}

/// بيقرا الأذكار من الأصل المخزّن مع التطبيق.
class AzkarLibrary {
  static const String assetPath = 'assets/azkar/morning_evening.json';
  static List<AzkarItem>? _cached;

  static List<AzkarItem> get cached => _cached ?? const [];

  static Future<List<AzkarItem>> load(dynamic rootBundleLoader) async {
    final cachedItems = _cached;
    if (cachedItems != null) return cachedItems;
    final raw = await rootBundleLoader(assetPath) as String;
    final map = jsonDecode(raw) as Map<String, dynamic>;
    final items = (map['items'] as List)
        .map((e) => AzkarItem(
              id: ((e as Map)['id'] as num).toInt(),
              text: cleanAzkarText(e['text'].toString()),
              repeat: (e['repeat'] as num?)?.toInt() ?? 1,
            ))
        .toList();
    _cached = items;
    return items;
  }
}
