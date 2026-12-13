// ترحيل وجبات اليوم اللي كانت بتتحفظ كمواعيد حقيقية.
//
// قبل كده: كل يوم أول ما التطبيق يفتح كان بيكتب ٤ مواعيد أكل حقيقية لليوم
// ده بس. دلوقتي الوجبات بتتولد وقت العرض، فالمواعيد القديمة دي نسخ مكررة.
//
// القاعدة: أي وجبة قديمة وقتها زي ما الخطة بتطلعه بالظبط = نسخة، بتتشال.
// أي وجبة وقتها مختلف (هو عدّلها أو أجّلها) = استثناء بيتحفظ لليوم بتاعها بس.
// كده مفيش حاجة هو عملها بتضيع.
import '../../models/fekra_models.dart';
import 'meal_entries.dart';

class MealMigrationReport {
  final int droppedUntouched;
  final int keptAsException;
  const MealMigrationReport(this.droppedUntouched, this.keptAsException);
}

/// بيرجع (المواعيد بعد الترحيل، الاستثناءات الجديدة، تقرير بالأرقام).
({List<FekraEvent> events, Map<String, int> overrides, MealMigrationReport report})
    migrateStoredMeals({
  required List<FekraEvent> events,
  required UserProfile profile,
  required AppSettings settings,
  required List<FekraTransaction> transactions,
}) {
  final kept = <FekraEvent>[];
  final overrides = <String, int>{};
  var dropped = 0;
  var keptCount = 0;

  for (final e in events) {
    if (e.source != EventSource.user || !e.id.startsWith('meal-')) {
      kept.add(e);
      continue;
    }
    final parts = e.id.split('-');
    // meal-<slot>-<yyyy>-<mm>-<dd>
    if (parts.length < 5) {
      kept.add(e);
      continue;
    }
    final slot = parts[1];
    final day = DateTime.tryParse('${parts[2]}-${parts[3]}-${parts[4]}');
    if (day == null) {
      kept.add(e);
      continue;
    }
    // الخطة بتتأثر بلحظة الحساب (موجز الصبح، تنبيه الليل)، فبنجرّب أكتر من
    // لحظة معقولة. أي وقت بيطابق واحدة منهم معناه إنه مجرد نسخة من الخطة.
    final candidates = <int>{
      if (settings.mealCustomMinutes[slot] != null)
        settings.mealCustomMinutes[slot]!,
      for (final probe in [
        e.startTime,
        DateTime(day.year, day.month, day.day, 9),
        DateTime(day.year, day.month, day.day, 12),
      ])
        ...mealEntriesFor(
          profile: profile,
          settings: settings,
          transactions: transactions,
          day: day,
          now: probe,
        )
            .where((d) => d.id == e.id)
            .map((d) => d.startTime.hour * 60 + d.startTime.minute),
    };
    final storedMinute = e.startTime.hour * 60 + e.startTime.minute;
    if (candidates.contains(storedMinute) && !e.isCompleted) {
      dropped++;
      continue;
    }
    // اتعدّل أو اتعلّم خلص: بيتحفظ كاستثناء لليوم ده.
    overrides[mealOverrideKey(slot, day)] =
        e.startTime.hour * 60 + e.startTime.minute;
    keptCount++;
  }

  final report = MealMigrationReport(dropped, keptCount);
  lastMealMigrationReport = report;
  return (events: kept, overrides: overrides, report: report);
}

/// آخر ترحيل حصل: بيتقرأ في الاختبارات عشان نتأكد من الأرقام (كام اتشال
/// وكام اتحفظ كاستثناء) من غير ما نطبع حاجة للمستخدم.
MealMigrationReport? lastMealMigrationReport;
