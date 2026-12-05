import 'usage_service.dart';

/// Phone usage above this many minutes today counts as "high" (5 hours).
const int kHighUsageMinutes = 300;

/// Adds phone usage and what he actually did today. Returns null when there is
/// no usage to report, so the companion never hears about usage it cannot see.
Map<String, dynamic>? buildUsageContext({
  required UsageSnapshot? usage,
  required int studySessionsDoneToday,
  required int eventsCompletedToday,
  required int expensesLoggedToday,
}) {
  if (usage == null) return null;
  final nothingProductive = studySessionsDoneToday == 0 && eventsCompletedToday == 0;
  return {
    'phone_usage_today_minutes': usage.totalMinutes,
    'phone_usage_today_hours': double.parse((usage.totalMinutes / 60).toStringAsFixed(1)),
    'phone_top_apps_today': [
      for (final a in usage.topApps) {'app': a.name, 'minutes': a.minutes}
    ],
    'study_sessions_done_today': studySessionsDoneToday,
    'events_completed_today': eventsCompletedToday,
    'expenses_logged_today': expensesLoggedToday,
    // True only for high usage with no study session or completed event today.
    'usage_nudge_candidate':
        usage.totalMinutes >= kHighUsageMinutes && nothingProductive,
  };
}
