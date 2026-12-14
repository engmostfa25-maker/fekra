import 'dart:convert';

/// متابعة الدورة الشهرية: آخر بداية، وطول الدورة، وطول الأيام.
///
/// الحساب محلي بالكامل من تواريخ المستخدمة نفسها: مفيش أي نداء سيرفر ومفيش أي
/// استدعاء موديل. البيانات بتتخزن مع الحالة المتزامنة عشان ترجع بعد التثبيت.
class CycleLog {
  final DateTime lastStart;
  final int cycleLength;
  final int periodLength;

  /// بدايات سابقة، الأحدث الأول.
  final List<DateTime> history;

  const CycleLog({
    required this.lastStart,
    this.cycleLength = 28,
    this.periodLength = 5,
    this.history = const [],
  });

  static DateTime dayOf(DateTime now) => DateTime(now.year, now.month, now.day);

  /// اليوم الحالي من الدورة: يوم البداية = ١.
  int dayOfCycle(DateTime now) => dayOf(now).difference(dayOf(lastStart)).inDays + 1;

  /// أول يوم متوقع للدورة الجاية.
  DateTime nextStart() => dayOf(lastStart).add(Duration(days: cycleLength));

  /// كام يوم باقي للدورة الجاية. صفر أو أقل معناها متوقعة دلوقتي.
  int daysToNext(DateTime now) => nextStart().difference(dayOf(now)).inDays;

  bool onPeriod(DateTime now) {
    final day = dayOfCycle(now);
    return day >= 1 && day <= periodLength;
  }

  /// الأيام المتوقعة للتبويض (تقدير ١٤ يوم قبل الدورة الجاية).
  DateTime ovulationEstimate() => nextStart().subtract(const Duration(days: 14));

  CycleLog copyWith({
    DateTime? lastStart,
    int? cycleLength,
    int? periodLength,
    List<DateTime>? history,
  }) =>
      CycleLog(
        lastStart: lastStart ?? this.lastStart,
        cycleLength: cycleLength ?? this.cycleLength,
        periodLength: periodLength ?? this.periodLength,
        history: history ?? this.history,
      );

  /// بداية جديدة: بتتحفظ في السجل، ومتوسط الطول بيتحدّث من آخر ٣ دورات.
  CycleLog startNew(DateTime now, {int? length}) {
    final start = dayOf(now);
    final updatedHistory = [start, ...history].take(24).toList();
    var avg = cycleLength;
    if (updatedHistory.length >= 2) {
      final gaps = <int>[];
      for (var i = 0; i < updatedHistory.length - 1 && i < 3; i++) {
        final gap = updatedHistory[i].difference(updatedHistory[i + 1]).inDays;
        if (gap >= 15 && gap <= 60) gaps.add(gap);
      }
      if (gaps.isNotEmpty) {
        avg = (gaps.reduce((a, b) => a + b) / gaps.length).round();
      }
    }
    return copyWith(lastStart: start, cycleLength: length ?? avg, history: updatedHistory);
  }

  Map<String, dynamic> toJson() => {
        'lastStart': lastStart.toIso8601String(),
        'cycleLength': cycleLength,
        'periodLength': periodLength,
        'history': history.map((d) => d.toIso8601String()).toList(),
      };

  static CycleLog? fromJson(dynamic raw) {
    if (raw is! Map) return null;
    final start = DateTime.tryParse((raw['lastStart'] ?? '').toString());
    if (start == null) return null;
    return CycleLog(
      lastStart: start,
      cycleLength: (raw['cycleLength'] as num?)?.toInt() ?? 28,
      periodLength: (raw['periodLength'] as num?)?.toInt() ?? 5,
      history: (raw['history'] as List?)
              ?.map((e) => DateTime.tryParse(e.toString()))
              .whereType<DateTime>()
              .toList() ??
          const [],
    );
  }

  String toStorage() => jsonEncode(toJson());
}
