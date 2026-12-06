import 'package:flutter_test/flutter_test.dart';
import 'package:fekra/features/suggestions/gap_finder.dart';
import 'package:fekra/features/suggestions/gap_suggestion_service.dart';
import 'package:fekra/models/fekra_models.dart';

/// Sunday 6 December 2026. Monday the 7th is a work day in these tests.
final DateTime _monday = DateTime(2026, 12, 7);
final DateTime _sunday = DateTime(2026, 12, 6);

UserProfile _profile({
  List<String> workDays = const ['الإثنين'],
  int start = 9,
  int end = 17,
  String skill = 'Flutter',
  int vacation = 120,
}) =>
    UserProfile(
      fullName: 'مصطفى',
      profession: 'مبرمج',
      monthlySalary: 0,
      salaryDay: 1,
      workDays: workDays,
      workStartHour: start,
      workEndHour: end,
      targetSkill: skill,
      vacationStudyMinutes: vacation,
    );

AppSettings _settings({
  bool quiet = false,
  int quietStart = 23,
  int quietEnd = 7,
}) =>
    AppSettings(
      lastSyncTime: DateTime(2026, 12, 6),
      quietHoursEnabled: quiet,
      quietStartHour: quietStart,
      quietEndHour: quietEnd,
    );

FekraEvent _event(DateTime start, DateTime end, {String id = 'e'}) => FekraEvent(
      id: id,
      title: 'ميعاد',
      type: EventType.personal,
      startTime: start,
      endTime: end,
    );

void main() {
  test('work hours block the day, so the first free stretch starts after work', () {
    final ctx = GapSuggestionService.contextFor(
      day: _monday,
      events: const [],
      profile: _profile(),
      settings: _settings(),
    );
    final gaps = ctx.freeGaps();
    expect(gaps.length, 1);
    expect(gaps.first.start, DateTime(2026, 12, 7, 17));
    expect(gaps.first.end, DateTime(2026, 12, 7, 23));
  });

  test('work hours only block on work days', () {
    final ctx = GapSuggestionService.contextFor(
      day: _sunday,
      events: const [],
      profile: _profile(),
      settings: _settings(),
    );
    expect(ctx.freeGaps().first.start, DateTime(2026, 12, 6, 9));
  });

  test('an appointment splits the free stretch and never overlaps it', () {
    final ctx = GapSuggestionService.contextFor(
      day: _monday,
      events: [_event(DateTime(2026, 12, 7, 18), DateTime(2026, 12, 7, 19))],
      profile: _profile(),
      settings: _settings(),
    );
    final gaps = ctx.freeGaps();
    expect(gaps.map((g) => g.start.hour), [17, 19]);
    final best = pickBestGap(gaps)!;
    expect(best.start, DateTime(2026, 12, 7, 17));
    expect(best.length, const Duration(hours: 1));
    expect(isSpanFree(DateTime(2026, 12, 7, 18), DateTime(2026, 12, 7, 19), ctx.blocked), false);
  });

  test('quiet hours that cross midnight block the evening and the early morning', () {
    final ctx = GapSuggestionService.contextFor(
      day: _sunday,
      events: const [],
      profile: _profile(workDays: const []),
      settings: _settings(quiet: true, quietStart: 22, quietEnd: 7),
    );
    final gaps = ctx.freeGaps();
    expect(gaps.length, 1);
    expect(gaps.first.start, DateTime(2026, 12, 6, 9));
    expect(gaps.first.end, DateTime(2026, 12, 6, 22));
  });

  test('a prayer keeps the next 20 minutes free of sessions', () {
    final prayer = DateTime(2026, 12, 6, 17, 10);
    final ctx = GapSuggestionService.contextFor(
      day: _sunday,
      events: const [],
      profile: _profile(workDays: const []),
      settings: _settings(),
      prayerTimes: [prayer],
    );
    expect(
      isSpanFree(DateTime(2026, 12, 6, 17), DateTime(2026, 12, 6, 17, 30), ctx.blocked),
      false,
    );
    expect(
      isSpanFree(DateTime(2026, 12, 6, 17, 30), DateTime(2026, 12, 6, 18, 30), ctx.blocked),
      true,
    );
  });

  test('a day with no room is not a suggestion', () {
    final busy = [
      _event(DateTime(2026, 12, 7, 9), DateTime(2026, 12, 7, 23), id: 'a'),
    ];
    final gap = GapSuggestionService.bestGapFor(
      day: _monday,
      events: busy,
      profile: _profile(),
      settings: _settings(),
    );
    expect(gap, isNull);
  });

  test('a short leftover gap is dropped instead of being offered', () {
    final gaps = findFreeGaps(
      day: _sunday,
      blocked: [
        BlockedSpan(DateTime(2026, 12, 6, 9), DateTime(2026, 12, 6, 11)),
        BlockedSpan(DateTime(2026, 12, 6, 11, 15), DateTime(2026, 12, 6, 23)),
      ],
    );
    expect(gaps, isEmpty);
  });

  test('the session fits the gap and is rounded to a quarter of an hour', () {
    final wide = FreeGap(DateTime(2026, 12, 6, 17), DateTime(2026, 12, 6, 20));
    expect(sessionLengthFor(wide), const Duration(minutes: 60));

    final narrow = FreeGap(DateTime(2026, 12, 6, 17), DateTime(2026, 12, 6, 17, 47));
    expect(sessionLengthFor(narrow), const Duration(minutes: 45));

    final exact = FreeGap(DateTime(2026, 12, 6, 17), DateTime(2026, 12, 6, 17, 30));
    expect(sessionLengthFor(exact), const Duration(minutes: 30));
  });

  test('pickBestGap takes the first gap with room for the session', () {
    final gaps = [
      FreeGap(DateTime(2026, 12, 6, 9), DateTime(2026, 12, 6, 9, 30)),
      FreeGap(DateTime(2026, 12, 6, 17), DateTime(2026, 12, 6, 18)),
      FreeGap(DateTime(2026, 12, 6, 19), DateTime(2026, 12, 6, 23)),
    ];
    expect(pickBestGap(gaps)!.start.hour, 17);
  });

  test('the evening alert is about the next day and never in the past', () {
    expect(GapSuggestionService.nextFireAt(DateTime(2026, 12, 6, 19), 20),
        DateTime(2026, 12, 6, 20));
    expect(GapSuggestionService.nextFireAt(DateTime(2026, 12, 6, 20), 20),
        DateTime(2026, 12, 7, 20));
    expect(GapSuggestionService.nextFireAt(DateTime(2026, 12, 6, 21, 30), 20),
        DateTime(2026, 12, 7, 20));
    expect(GapSuggestionService.dayFor(DateTime(2026, 12, 6, 20)),
        DateTime(2026, 12, 7));
  });

  test('the next day off skips the work days', () {
    final p = _profile(workDays: const [
      'السبت',
      'الأحد',
      'الإثنين',
      'الثلاثاء',
      'الأربعاء',
      'الخميس',
    ]);
    expect(GapSuggestionService.nextDayOff(p, DateTime(2026, 12, 6)), DateTime(2026, 12, 11));
    final always = _profile(workDays: const [
      'السبت',
      'الأحد',
      'الإثنين',
      'الثلاثاء',
      'الأربعاء',
      'الخميس',
      'الجمعة',
    ]);
    expect(GapSuggestionService.nextDayOff(always, DateTime(2026, 12, 6)), isNull);
  });

  test('the alert names the day and the stretch, and the session has a name', () {
    final gap = FreeGap(DateTime(2026, 12, 7, 17), DateTime(2026, 12, 7, 19));
    final body = GapSuggestionService.bodyFor(_monday, gap, const Duration(minutes: 60));
    expect(body, contains('بكرة الإثنين'));
    expect(body, contains('5:00 م'));
    expect(body, contains('7:00 م'));
    expect(body, contains('ساعة'));
    expect(GapSuggestionService.sessionTitleFor(_profile()), 'قناص الفراغات: Flutter');
    expect(GapSuggestionService.sessionTitleFor(_profile(skill: '  ')), 'جلسة تطوير مهارة');
  });

  test('a slot that is still busy is refused when the alert is tapped', () {
    final settings = _settings();
    final profile = _profile();
    final events = [_event(DateTime(2026, 12, 7, 17), DateTime(2026, 12, 7, 18))];
    expect(
      GapSuggestionService.isSlotFree(
        start: DateTime(2026, 12, 7, 17),
        end: DateTime(2026, 12, 7, 18),
        events: events,
        profile: profile,
        settings: settings,
      ),
      false,
    );
    expect(
      GapSuggestionService.isSlotFree(
        start: DateTime(2026, 12, 7, 18),
        end: DateTime(2026, 12, 7, 19),
        events: events,
        profile: profile,
        settings: settings,
      ),
      true,
    );
  });
}
