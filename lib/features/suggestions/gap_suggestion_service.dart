/// Turns the user's day into a suggestion: "tomorrow is free from 5 to 7, want
/// a session there?".
///
/// The rules live in [gap_finder]; this file feeds them from the app's own
/// state (work hours and work days, appointments, quiet hours, prayer times)
/// and words the notification.
library;

import '../../core/utils/time_format.dart';
import '../../models/fekra_models.dart';
import '../muslim/models/muslim_settings_model.dart';
import '../muslim/services/prayer_time_service.dart';
import 'gap_finder.dart';

/// Everything that makes a stretch of a day busy.
class GapDayContext {
  final DateTime day;
  final List<BlockedSpan> blocked;
  const GapDayContext({required this.day, required this.blocked});

  List<FreeGap> freeGaps({Duration minLength = kMinGapLength}) =>
      findFreeGaps(day: day, blocked: blocked, minLength: minLength);
}

class GapSuggestionService {
  /// A prayer takes a while: nothing is offered until this long after the adhan.
  static const int prayerBufferMinutes = 20;

  /// The evening alert, one a day, unless the user changed it.
  static const int defaultFireHour = 20;

  /// Everything the day is busy with: appointments, work hours on work days,
  /// quiet hours and the five prayers (when Muslim mode is on).
  static GapDayContext contextFor({
    required DateTime day,
    required List<FekraEvent> events,
    required UserProfile profile,
    required AppSettings settings,
    List<DateTime> prayerTimes = const [],
  }) {
    final blocked = <BlockedSpan>[];

    for (final e in events) {
      if (e.endTime.isAfter(e.startTime)) {
        blocked.add(BlockedSpan(e.startTime, e.endTime));
      }
    }

    final weekday = day.weekday;
    final isWorkDay = profile.workDays
        .map(weekdayFromArabicName)
        .whereType<int>()
        .contains(weekday);
    if (isWorkDay && profile.workEndHour > profile.workStartHour) {
      blocked.add(BlockedSpan(
        DateTime(day.year, day.month, day.day, profile.workStartHour),
        DateTime(day.year, day.month, day.day, profile.workEndHour),
      ));
    }

    if (settings.quietHoursEnabled && settings.quietStartHour != settings.quietEndHour) {
      final start = DateTime(day.year, day.month, day.day, settings.quietStartHour);
      if (settings.quietStartHour > settings.quietEndHour) {
        // Quiet hours cross midnight: the early part belongs to this day too.
        blocked.add(BlockedSpan(
          DateTime(day.year, day.month, day.day),
          DateTime(day.year, day.month, day.day, settings.quietEndHour),
        ));
        blocked.add(BlockedSpan(
          start,
          DateTime(day.year, day.month, day.day, settings.quietEndHour)
              .add(const Duration(days: 1)),
        ));
      } else {
        blocked.add(BlockedSpan(
          start,
          DateTime(day.year, day.month, day.day, settings.quietEndHour),
        ));
      }
    }

    for (final p in prayerTimes) {
      blocked.add(BlockedSpan(p, p.add(const Duration(minutes: prayerBufferMinutes))));
    }

    return GapDayContext(day: day, blocked: blocked);
  }

  /// The five prayers of [day], or nothing when Muslim mode is off or nobody
  /// confirmed where the user is.
  static List<DateTime> prayerTimesFor(DateTime day, MuslimSettings? muslim) {
    if (muslim == null || !muslim.isEnabled) return const [];
    try {
      final times = PrayerTimeService.calculateForDate(day, muslim);
      return times.mandatoryPrayers.map((p) => p.time).toList();
    } catch (_) {
      return const [];
    }
  }

  /// The best free stretch of [day], or null when the day has no room.
  static FreeGap? bestGapFor({
    required DateTime day,
    required List<FekraEvent> events,
    required UserProfile profile,
    required AppSettings settings,
    List<DateTime> prayerTimes = const [],
  }) {
    final ctx = contextFor(
      day: day,
      events: events,
      profile: profile,
      settings: settings,
      prayerTimes: prayerTimes,
    );
    return pickBestGap(ctx.freeGaps());
  }

  /// The next day off, starting tomorrow: a day that is not one of the
  /// profile's work days. Null when every day in [withinDays] is a work day.
  static DateTime? nextDayOff(UserProfile profile, DateTime from, {int withinDays = 14}) {
    final workWeekdays = profile.workDays
        .map(weekdayFromArabicName)
        .whereType<int>()
        .toSet();
    final start = DateTime(from.year, from.month, from.day).add(const Duration(days: 1));
    for (var i = 0; i < withinDays; i++) {
      final day = start.add(Duration(days: i));
      if (!workWeekdays.contains(day.weekday)) return day;
    }
    return null;
  }

  /// The next time the evening alert should fire.
  static DateTime nextFireAt(DateTime now, int hour) {
    final h = hour.clamp(0, 23);
    var t = DateTime(now.year, now.month, now.day, h);
    if (!t.isAfter(now)) t = t.add(const Duration(days: 1));
    return t;
  }

  /// The day an alert firing at [fireAt] is about: the day after.
  static DateTime dayFor(DateTime fireAt) =>
      DateTime(fireAt.year, fireAt.month, fireAt.day).add(const Duration(days: 1));

  /// What an accepted suggestion puts in the agenda.
  static String sessionTitleFor(UserProfile profile) {
    final skill = profile.targetSkill.trim();
    return skill.isEmpty ? 'جلسة تطوير مهارة' : 'قناص الفراغات: $skill';
  }

  static String lengthWord(Duration d) {
    if (d.inMinutes == 60) return 'ساعة';
    if (d.inMinutes == 90) return 'ساعة ونص';
    if (d.inMinutes == 30) return 'نص ساعة';
    return '${d.inMinutes} دقيقة';
  }

  /// "بكرة السبت فاضي من 5:00 م لـ 7:00 م. تحب أحطلك جلسة ساعة؟"
  static String bodyFor(DateTime day, FreeGap gap, Duration session) {
    final weekday = arabicWeekdayName(day.weekday);
    final dayWord = weekday.isEmpty ? 'بكرة' : 'بكرة $weekday';
    return '$dayWord فاضي من ${fmtTime12(gap.start)} لـ ${fmtTime12(gap.end)}. '
        'تحب أحطلك جلسة ${lengthWord(session)}؟';
  }

  /// True when [start]..[end] is still free on [day] for the current state.
  static bool isSlotFree({
    required DateTime start,
    required DateTime end,
    required List<FekraEvent> events,
    required UserProfile profile,
    required AppSettings settings,
    List<DateTime> prayerTimes = const [],
  }) {
    final ctx = contextFor(
      day: start,
      events: events,
      profile: profile,
      settings: settings,
      prayerTimes: prayerTimes,
    );
    if (end.isAfter(DateTime(start.year, start.month, start.day, kGapSearchToHour))) {
      return false;
    }
    return isSpanFree(start, end, ctx.blocked);
  }
}
