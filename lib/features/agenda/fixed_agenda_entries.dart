import '../../models/fekra_models.dart';
import '../muslim/models/muslim_settings_model.dart';
import 'work_hours.dart';

/// الحاجات الثابتة اللي بتتعرض في الأجندة جنب مواعيد المستخدم:
/// وقت الشغل والصلوات الخمس.
///
/// مش بتتحفظ في قاعدة البيانات ومش بتبقى مواعيد حقيقية: بتتولد للعرض بس،
/// وعشان كده أي تعديل أو حذف عليها مرفوض من الأصل (isFixed).

/// وقت الشغل ليوم واحد، لو اليوم ده من أيام شغله.
FekraEvent? workHoursEntryFor(DateTime day, UserProfile profile) {
  final window = workHoursOn(day, profile);
  if (window == null) return null;
  return FekraEvent(
    id: 'work-hours-${day.year}-${day.month}-${day.day}',
    title: 'وقت الشغل',
    type: EventType.work,
    source: EventSource.workHours,
    startTime: window.start,
    endTime: window.end,
  );
}

/// وقت الشغل لكل الأيام الظاهرة في الشهر، عشان يبان في خلايا الكالندر.
List<FekraEvent> workHoursEntriesForDays(Iterable<DateTime> days, UserProfile profile) {
  final out = <FekraEvent>[];
  for (final d in days) {
    final e = workHoursEntryFor(d, profile);
    if (e != null) out.add(e);
  }
  return out;
}

/// الصلوات الخمس كمواعيد ثابتة. [times] بتيجي من حسبت اليوم نفسه، فلو
/// اليوم مش متاح عندنا منعملش حاجة بدل ما نخترع وقت.
List<FekraEvent> prayerEntriesFor({
  required DateTime day,
  required DailyPrayerTimes? times,
  required MuslimSettings muslimSettings,
}) {
  if (times == null) return const [];
  if (!muslimSettings.isEnabled || !muslimSettings.showPrayersOnTimeline) {
    return const [];
  }
  final out = <FekraEvent>[];
  for (final p in times.mandatoryPrayers) {
    out.add(FekraEvent(
      id: 'prayer-${p.key}-${day.year}-${day.month}-${day.day}',
      title: 'صلاة ${p.arabicName}',
      type: EventType.personal,
      source: EventSource.prayer,
      startTime: p.time,
      endTime: p.time.add(const Duration(minutes: 20)),
    ));
  }
  return out;
}
