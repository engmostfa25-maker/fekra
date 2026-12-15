// الأربع أفكار المحلية: العادات، توقع آخر الشهر، مراجعة أسبوعية، استغلال
// الوقت الفاضي. كل الحساب هنا محلي بالكامل: مفيش أي نداء سيرفر ولا موديل.
import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../../models/fekra_models.dart';

/// يوم من غير ساعة، عشان المقارنة تبقى على اليوم نفسه.
DateTime dayOnly(DateTime d) => DateTime(d.year, d.month, d.day);

// ---------------------------------------------------------------- العادات

class Habit {
  Habit({required this.id, required this.title, Set<DateTime>? done})
      : done = done ?? <DateTime>{};

  final String id;
  final String title;

  /// الأيام اللي اتعملت فيها العادة (يوم من غير ساعة).
  final Set<DateTime> done;

  bool doneOn(DateTime day) => done.contains(dayOnly(day));

  /// عدد الأيام المتتابعة اللي انتهت بالنهاردة أو إمبارح.
  int get streak => streakOn(DateTime.now());

  int streakOn(DateTime now) {
    final today = dayOnly(now);
    var cursor = today;
    // لو النهاردة لسه ما اتعملتش، السلسلة بتتحسب من إمبارح.
    if (!done.contains(cursor)) {
      cursor = cursor.subtract(const Duration(days: 1));
      if (!done.contains(cursor)) return 0;
    }
    var count = 0;
    while (done.contains(cursor)) {
      count++;
      cursor = cursor.subtract(const Duration(days: 1));
    }
    return count;
  }

  /// نسبة الالتزام في آخر [days] يوم (0..1).
  double rate({int days = 7, DateTime? now}) {
    final today = dayOnly(now ?? DateTime.now());
    var hits = 0;
    for (var i = 0; i < days; i++) {
      if (done.contains(today.subtract(Duration(days: i)))) hits++;
    }
    return hits / days;
  }

  Habit toggled(DateTime day) {
    final d = dayOnly(day);
    final next = Set<DateTime>.from(done);
    if (!next.remove(d)) next.add(d);
    return Habit(id: id, title: title, done: next);
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'done': done.map((d) => d.toIso8601String().substring(0, 10)).toList(),
      };

  static Habit fromJson(Map<String, dynamic> m) => Habit(
        id: m['id'] as String,
        title: m['title'] as String,
        done: ((m['done'] as List?) ?? const [])
            .map((s) => dayOnly(DateTime.parse(s as String)))
            .toSet(),
      );
}

/// عادات محفوظة على الجهاز بس (SharedPreferences)، مش في الحالة المتزامنة.
class HabitStore {
  static const key = 'fekra_habits_v1';

  static Future<List<Habit>> load() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(key);
    if (raw == null || raw.isEmpty) return const [];
    try {
      final list = jsonDecode(raw) as List;
      return list
          .map((e) => Habit.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList();
    } catch (_) {
      return const [];
    }
  }

  static Future<void> save(List<Habit> habits) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
        key, jsonEncode(habits.map((h) => h.toJson()).toList()));
  }
}

// ---------------------------------------------------- توقع آخر الشهر

class MonthForecast {
  const MonthForecast({
    required this.spentSoFar,
    required this.incomeSoFar,
    required this.dailyAverage,
    required this.projectedSpend,
    required this.projectedEnd,
    required this.daysLeft,
    required this.daysInMonth,
  });

  final double spentSoFar;
  final double incomeSoFar;
  final double dailyAverage;
  final double projectedSpend;
  final double projectedEnd;
  final int daysLeft;
  final int daysInMonth;

  bool get willEndShort => projectedEnd < 0;
}

/// توقع بسيط وصادق: بنمشي بمعدل الصرف اليومي الحالي على باقي الشهر.
/// مفيش أي تخمين لدخل جاي إلا لو المستخدم بعته في [expectedIncome].
MonthForecast forecastMonth({
  required double availableNow,
  required List<FekraTransaction> transactions,
  required DateTime now,
  double expectedIncome = 0,
}) {
  final month = DateTime(now.year, now.month);
  final daysInMonth = DateTime(now.year, now.month + 1, 0).day;
  var spent = 0.0;
  var income = 0.0;
  for (final t in transactions) {
    if (t.date.year != month.year || t.date.month != month.month) continue;
    if (t.type == TransactionType.expense) spent += t.amount;
    if (t.type == TransactionType.income) income += t.amount;
  }
  final elapsed = now.day;
  final daily = elapsed == 0 ? 0.0 : spent / elapsed;
  final daysLeft = daysInMonth - now.day;
  final projectedEnd = availableNow - daily * daysLeft + expectedIncome;
  return MonthForecast(
    spentSoFar: spent,
    incomeSoFar: income,
    dailyAverage: daily,
    projectedSpend: daily * daysInMonth,
    projectedEnd: projectedEnd,
    daysLeft: daysLeft,
    daysInMonth: daysInMonth,
  );
}

// ---------------------------------------------------- مراجعة أسبوعية

class WeeklyReview {
  const WeeklyReview({
    required this.spent,
    required this.income,
    required this.topCategory,
    required this.topCategoryAmount,
    required this.lastWeekSpent,
    required this.completedEvents,
    required this.missedEvents,
  });

  final double spent;
  final double income;
  final String? topCategory;
  final double topCategoryAmount;
  final double lastWeekSpent;
  final int completedEvents;
  final int missedEvents;

  /// نسبة التغيير عن الأسبوع اللي فات. سالب = صرفت أقل.
  double? get changePct {
    if (lastWeekSpent <= 0) return null;
    return (spent - lastWeekSpent) / lastWeekSpent;
  }
}

WeeklyReview weeklyReview({
  required List<FekraTransaction> transactions,
  required List<FekraEvent> events,
  required DateTime now,
}) {
  final today = dayOnly(now);
  final weekStart = today.subtract(const Duration(days: 6));
  final prevStart = weekStart.subtract(const Duration(days: 7));
  var spent = 0.0, income = 0.0, prevSpent = 0.0;
  final byCategory = <String, double>{};
  for (final t in transactions) {
    final d = dayOnly(t.date);
    if (!d.isBefore(weekStart) && !d.isAfter(today)) {
      if (t.type == TransactionType.expense) {
        spent += t.amount;
        byCategory.update(t.category, (v) => v + t.amount,
            ifAbsent: () => t.amount);
      } else if (t.type == TransactionType.income) {
        income += t.amount;
      }
    } else if (!d.isBefore(prevStart) && d.isBefore(weekStart)) {
      if (t.type == TransactionType.expense) prevSpent += t.amount;
    }
  }
  String? topCategory;
  var topAmount = 0.0;
  byCategory.forEach((k, v) {
    if (v > topAmount) {
      topAmount = v;
      topCategory = k;
    }
  });
  var done = 0, missed = 0;
  for (final e in events) {
    final d = dayOnly(e.startTime);
    if (d.isBefore(weekStart) || d.isAfter(today)) continue;
    if (e.isCompleted) {
      done++;
    } else if (d.isBefore(today)) {
      missed++;
    }
  }
  return WeeklyReview(
    spent: spent,
    income: income,
    topCategory: topCategory,
    topCategoryAmount: topAmount,
    lastWeekSpent: prevSpent,
    completedEvents: done,
    missedEvents: missed,
  );
}

// ------------------------------------------------ استغلال الوقت الفاضي

class IdleSlot {
  const IdleSlot({required this.start, required this.end});
  final DateTime start;
  final DateTime end;
  int get minutes => end.difference(start).inMinutes;
}

/// الفراغات في يوم واحد بين المواعيد، من [from] لـ [to].
List<IdleSlot> idleSlots({
  required List<FekraEvent> events,
  required DateTime day,
  required DateTime from,
  required DateTime to,
  int minMinutes = 45,
}) {
  final d = dayOnly(day);
  final busy = events
      .where((e) => dayOnly(e.startTime) == d && e.endTime.isAfter(from) && e.startTime.isBefore(to))
      .map((e) => (
            e.startTime.isBefore(from) ? from : e.startTime,
            e.endTime.isAfter(to) ? to : e.endTime
          ))
      .toList()
    ..sort((a, b) => a.$1.compareTo(b.$1));
  final slots = <IdleSlot>[];
  var cursor = from;
  for (final b in busy) {
    if (b.$1.isAfter(cursor)) {
      final gap = b.$1.difference(cursor).inMinutes;
      if (gap >= minMinutes) slots.add(IdleSlot(start: cursor, end: b.$1));
    }
    if (b.$2.isAfter(cursor)) cursor = b.$2;
  }
  if (to.isAfter(cursor) && to.difference(cursor).inMinutes >= minMinutes) {
    slots.add(IdleSlot(start: cursor, end: to));
  }
  return slots;
}
