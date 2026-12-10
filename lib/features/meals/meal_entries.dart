// الأكل كنسخ بتتولد لكل يوم، مش مواعيد بتتحفظ.
//
// الخطة بتتولد من اللي التطبيق عارفه (meal_time_planner)، والاستثناءات بس هي
// اللي بتتحفظ: تعديل وقت الوجبة في كل الأيام (mealCustomMinutes)، أو تعديل
// يوم واحد بعينه (mealDayOverrides).
import '../../models/fekra_models.dart';
import '../agenda/agenda_expander.dart' show dayKey;
import 'meal_time_planner.dart';

/// مفتاح استثناء وجبة في يوم: «lunch|2026-12-15»
String mealOverrideKey(String slotKey, DateTime day) =>
    '$slotKey|${dayKey(day)}';

/// ميعاد الوجبة النهائي في اليوم ده بعد الاستثناءات.
int _minuteFor(MealSlot slot, AppSettings settings, DateTime day) {
  final perDay = settings.mealDayOverrides[mealOverrideKey(slot.key, day)];
  if (perDay != null) return perDay;
  return settings.mealCustomMinutes[slot.key] ?? slot.startMinute;
}

/// وجبات اليوم [day] كمواعيد بتتولد وقت العرض.
List<FekraEvent> mealEntriesFor({
  required UserProfile profile,
  required AppSettings settings,
  required List<FekraTransaction> transactions,
  required DateTime day,
  DateTime? now,
}) {
  if (!settings.mealsEnabled) return const [];
  final plan = planMealTimes(
    profile: profile,
    settings: settings,
    transactions: transactions,
    day: day,
    now: now ?? DateTime.now(),
  );
  final base = DateTime(day.year, day.month, day.day);
  final out = <FekraEvent>[];
  for (final slot in plan.slots) {
    final minute = _minuteFor(slot, settings, day);
    final start = DateTime(base.year, base.month, base.day, (minute ~/ 60) % 24, minute % 60);
    out.add(FekraEvent(
      id: 'meal-${slot.key}-${dayKey(day)}',
      title: slot.name,
      type: EventType.personal,
      source: EventSource.meal,
      startTime: start,
      endTime: start.add(const Duration(minutes: 30)),
    ));
  }
  return out;
}

/// وجبات كل يوم في المدى، عشان الشهر والتايم لاين يشوفوا نفس الحقيقة.
List<FekraEvent> mealEntriesBetween({
  required UserProfile profile,
  required AppSettings settings,
  required List<FekraTransaction> transactions,
  required DateTime from,
  required DateTime to,
  DateTime? now,
}) {
  if (!settings.mealsEnabled) return const [];
  final out = <FekraEvent>[];
  var day = DateTime(from.year, from.month, from.day);
  final last = DateTime(to.year, to.month, to.day);
  while (!day.isAfter(last)) {
    out.addAll(mealEntriesFor(
      profile: profile,
      settings: settings,
      transactions: transactions,
      day: day,
      now: now,
    ));
    day = DateTime(day.year, day.month, day.day + 1);
  }
  return out;
}

/// الوجبة اللي جات في آخر [withinMinutes] ولسه ما اتعلمتش خلصت.
FekraEvent? dueMealFrom(List<FekraEvent> entries, DateTime now,
    {int withinMinutes = 90}) {
  FekraEvent? due;
  for (final e in entries) {
    if (e.source != EventSource.meal || e.isCompleted) continue;
    final since = now.difference(e.startTime).inMinutes;
    if (since < 0 || since > withinMinutes) continue;
    if (due == null || e.startTime.isAfter(due.startTime)) due = e;
  }
  return due;
}

/// رقم سلسلة الوجبة الواحدة (مش سلسلة محفوظة: بتتولد، لكن الاستثناءات
/// بتشاور عليها بالرقم ده).
String mealSeriesId(String slotKey) => 'meal-$slotKey';

/// استثناء محفوظ لوجبة [slotKey] في اليوم [day]، لو موجود.
FekraEvent? mealExceptionOn(
    List<FekraEvent> events, String slotKey, DateTime day) {
  for (final e in events) {
    if (e.seriesId != mealSeriesId(slotKey)) continue;
    final at = e.occurrenceDate;
    if (at == null) continue;
    if (at.year == day.year && at.month == day.month && at.day == day.day) {
      return e;
    }
  }
  return null;
}

/// رقم صف الاستثناء لنسخة في يوم: exc-<seriesId>-<yyyy-mm-dd>
String exceptionRowId(String seriesId, DateTime day) =>
    'exc-$seriesId-${dayKey(day)}';
