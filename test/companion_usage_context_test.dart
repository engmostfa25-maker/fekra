import 'package:flutter_test/flutter_test.dart';
import 'package:fekra/features/ai_companion/services/companion_usage_context.dart';
import 'package:fekra/features/ai_companion/services/usage_service.dart';

void main() {
  const tenHours = UsageSnapshot(totalMinutes: 600, topApps: [(name: 'Instagram', minutes: 180), (name: 'YouTube', minutes: 140)]);

  test('no usage means no block at all', () {
    expect(buildUsageContext(usage: null, studySessionsDoneToday: 0, eventsCompletedToday: 0, expensesLoggedToday: 0), isNull);
  });

  test('ten hours and nothing done is a nudge candidate', () {
    final c = buildUsageContext(usage: tenHours, studySessionsDoneToday: 0, eventsCompletedToday: 0, expensesLoggedToday: 2)!;
    expect(c['phone_usage_today_hours'], 10.0);
    expect(c['usage_nudge_candidate'], true);
    expect((c['phone_top_apps_today'] as List).first['app'], 'Instagram');
  });

  test('a study session today cancels the nudge', () {
    final c = buildUsageContext(usage: tenHours, studySessionsDoneToday: 1, eventsCompletedToday: 0, expensesLoggedToday: 0)!;
    expect(c['usage_nudge_candidate'], false);
  });

  test('normal usage is not a candidate; threshold is 5 hours', () {
    final normal = buildUsageContext(usage: const UsageSnapshot(totalMinutes: 299, topApps: []), studySessionsDoneToday: 0, eventsCompletedToday: 0, expensesLoggedToday: 0)!;
    expect(normal['usage_nudge_candidate'], false);
    final edge = buildUsageContext(usage: const UsageSnapshot(totalMinutes: 300, topApps: []), studySessionsDoneToday: 0, eventsCompletedToday: 0, expensesLoggedToday: 0)!;
    expect(edge['usage_nudge_candidate'], true);
  });

  test('parseUsage handles missing and malformed data', () {
    expect(UsageService.parseUsage(null), isNull);
    expect(UsageService.parseUsage({'x': 1}), isNull);
    final u = UsageService.parseUsage({'totalMinutes': 95, 'topApps': [{'name': 'A', 'minutes': 40}]})!;
    expect(u.totalMinutes, 95);
    expect(u.topApps.single.name, 'A');
  });
}
