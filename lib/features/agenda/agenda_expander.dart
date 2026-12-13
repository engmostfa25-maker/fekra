// توسيع السلاسل: المصدر الواحد اللي كل الشاشات بتسأل منه عن يوم.
//
// الميعاد المتكرر محفوظ مرة واحدة، وهنا بيتولّد لكل يوم بيحين فيه. الاستثناءات
// (نسخة اتأجلت، اتشالت، أو اتعلّمت خلصت) صفوف منفصلة بترجع بدل النسخة الأصلية
// في اليوم بتاعها بس.
//
// الدوال هنا pure: مفيش قاعدة بيانات ولا Flutter، عشان تتختبر لوحدها.
import '../../models/fekra_models.dart';
import 'recurrence.dart';

String twoDigits(int n) => n.toString().padLeft(2, '0');

/// مفتاح اليوم: 2026-12-15
String dayKey(DateTime d) => '${d.year}-${twoDigits(d.month)}-${twoDigits(d.day)}';

/// رقم نسخة سلسلة في يوم: <seriesId>@2026-12-15
String occurrenceId(String seriesId, DateTime day) =>
    '$seriesId@${dayKey(day)}';

/// لو [id] رقم نسخة، بترجع (seriesId, day). غير كده null.
({String seriesId, DateTime day})? parseOccurrenceId(String id) {
  final at = id.lastIndexOf('@');
  if (at <= 0) return null;
  final seriesId = id.substring(0, at);
  final day = DateTime.tryParse(id.substring(at + 1));
  if (day == null) return null;
  return (seriesId: seriesId, day: DateTime(day.year, day.month, day.day));
}

bool sameDay(DateTime a, DateTime b) =>
    a.year == b.year && a.month == b.month && a.day == b.day;

/// كل حاجة محفوظة بتحصل في اليوم [day]: المواعيد العادية + نسخ السلاسل +
/// الاستثناءات (اللي بتستبدل نسخة اليوم بتاعها).
List<FekraEvent> expandStoredForDay(List<FekraEvent> events, DateTime day) {
  final out = <FekraEvent>[];
  final series = <FekraEvent>[];
  final exceptionsBySeries = <String, List<FekraEvent>>{};
  for (final e in events) {
    if (e.isException) {
      (exceptionsBySeries[e.seriesId!] ??= <FekraEvent>[]).add(e);
    } else if (e.isSeries) {
      series.add(e);
    } else if (sameDay(e.startTime, day)) {
      out.add(e);
    }
  }

  for (final s in series) {
    final rule = Recurrence.parse(s.recurrenceRule);
    if (!rule.occursOn(s.startTime, day)) continue;

    FekraEvent? exception;
    for (final x in exceptionsBySeries[s.id] ?? const <FekraEvent>[]) {
      final at = x.occurrenceDate;
      if (at != null && sameDay(at, day)) {
        exception = x;
        break;
      }
    }
    if (exception != null) {
      if (!exception.isSkipped) out.add(exception);
      continue;
    }

    // نسخة عادية: نفس السلسلة، بس في يومها، وبرقم بيخصها.
    final base = DateTime(day.year, day.month, day.day);
    final startOfDay = s.startTime;
    final start = DateTime(base.year, base.month, base.day, startOfDay.hour,
        startOfDay.minute, startOfDay.second);
    final duration = s.endTime.difference(s.startTime);
    out.add(FekraEvent(
      id: occurrenceId(s.id, day),
      title: s.title,
      type: s.type,
      source: s.source,
      startTime: start,
      endTime: start.add(duration.isNegative ? const Duration(hours: 1) : duration),
      linkedAmount: s.linkedAmount,
      linkedTxType: s.linkedTxType,
      isCompleted: s.isCompleted,
    ));
  }

  out.sort((a, b) => a.startTime.compareTo(b.startTime));
  return out;
}

/// نسخ كل السلاسل بين يومين (شاملين)، لكل يوم على حدة.
List<FekraEvent> expandStoredBetween(
    List<FekraEvent> events, DateTime from, DateTime to) {
  final out = <FekraEvent>[];
  var day = DateTime(from.year, from.month, from.day);
  final last = DateTime(to.year, to.month, to.day);
  while (!day.isAfter(last)) {
    out.addAll(expandStoredForDay(events, day));
    day = DateTime(day.year, day.month, day.day + 1);
  }
  out.sort((a, b) => a.startTime.compareTo(b.startTime));
  return out;
}

/// نتيجة ترحيل وجبات اليوم اللي كانت بتتحفظ كمواعيد حقيقية.
class MealMigrationResult {
  /// مواعيد وجبات اتشالت لأنها مجرد نسخة زي ما الخطة بتطلعها.
  final int droppedUntouched;

  /// مواعيد وجبات المستخدم عدّلها، فاتحولت لاستثناء محفوظ.
  final Map<String, int> keptAsOverrides;

  const MealMigrationResult({
    required this.droppedUntouched,
    required this.keptAsOverrides,
  });

  int get keptCount => keptAsOverrides.length;

  @override
  String toString() =>
      'MealMigrationResult(droppedUntouched: $droppedUntouched, kept: $keptCount)';
}
