/// Finding the free stretches of a day.
///
/// Pure logic on purpose: no Flutter, no database, so the rules that decide
/// whether a stretch of time is really free can be tested on their own.
library;

/// A stretch of the day a new session must not touch: an appointment, work
/// hours, quiet hours or a prayer.
class BlockedSpan {
  final DateTime start;
  final DateTime end;
  const BlockedSpan(this.start, this.end);

  @override
  String toString() => 'BlockedSpan(${start.toIso8601String()}..${end.toIso8601String()})';
}

/// A stretch of the day with nothing booked in it.
class FreeGap {
  final DateTime start;
  final DateTime end;
  const FreeGap(this.start, this.end);

  Duration get length => end.difference(start);

  @override
  String toString() => 'FreeGap(${start.toIso8601String()}..${end.toIso8601String()})';
}

/// The part of the day a suggestion may use. Nights are not offered.
const int kGapSearchFromHour = 9;
const int kGapSearchToHour = 23;

/// Shorter than this and there is no room for anything worth suggesting.
const Duration kMinGapLength = Duration(minutes: 30);

/// How long a session wants to be when the gap has room for it.
const Duration kPreferredSessionLength = Duration(minutes: 60);

/// The app stores work days by their Arabic name.
const Map<String, int> kArabicWeekdayToNumber = {
  'الإثنين': DateTime.monday,
  'الاثنين': DateTime.monday,
  'الثلاثاء': DateTime.tuesday,
  'الأربعاء': DateTime.wednesday,
  'الاربعاء': DateTime.wednesday,
  'الخميس': DateTime.thursday,
  'الجمعة': DateTime.friday,
  'السبت': DateTime.saturday,
  'الأحد': DateTime.sunday,
  'الاحد': DateTime.sunday,
};

const Map<int, String> _numberToArabicWeekday = {
  DateTime.monday: 'الإثنين',
  DateTime.tuesday: 'الثلاثاء',
  DateTime.wednesday: 'الأربعاء',
  DateTime.thursday: 'الخميس',
  DateTime.friday: 'الجمعة',
  DateTime.saturday: 'السبت',
  DateTime.sunday: 'الأحد',
};

int? weekdayFromArabicName(String name) => kArabicWeekdayToNumber[name.trim()];

String arabicWeekdayName(int weekday) => _numberToArabicWeekday[weekday] ?? '';

/// The free stretches of [day] between [fromHour] and [toHour], after removing
/// every blocked span. Gaps shorter than [minLength] are dropped: a gap with no
/// room for what is being placed is not a suggestion.
List<FreeGap> findFreeGaps({
  required DateTime day,
  required List<BlockedSpan> blocked,
  int fromHour = kGapSearchFromHour,
  int toHour = kGapSearchToHour,
  Duration minLength = kMinGapLength,
}) {
  final windowStart = DateTime(day.year, day.month, day.day, fromHour);
  final windowEnd = DateTime(day.year, day.month, day.day, toHour);
  if (!windowEnd.isAfter(windowStart)) return const [];

  final spans = <BlockedSpan>[];
  for (final b in blocked) {
    if (!b.end.isAfter(b.start)) continue;
    final s = b.start.isBefore(windowStart) ? windowStart : b.start;
    final e = b.end.isAfter(windowEnd) ? windowEnd : b.end;
    if (e.isAfter(s)) spans.add(BlockedSpan(s, e));
  }
  spans.sort((a, b) => a.start.compareTo(b.start));

  final gaps = <FreeGap>[];
  var cursor = windowStart;
  for (final b in spans) {
    if (b.start.isAfter(cursor)) gaps.add(FreeGap(cursor, b.start));
    if (b.end.isAfter(cursor)) cursor = b.end;
  }
  if (windowEnd.isAfter(cursor)) gaps.add(FreeGap(cursor, windowEnd));

  return gaps.where((g) => g.length >= minLength).toList();
}

/// The first gap with room for [preferred]; failing that the first gap with
/// room for [minimum]. Never returns a gap that cannot hold the session.
FreeGap? pickBestGap(
  List<FreeGap> gaps, {
  Duration preferred = kPreferredSessionLength,
  Duration minimum = kMinGapLength,
}) {
  for (final g in gaps) {
    if (g.length >= preferred) return g;
  }
  for (final g in gaps) {
    if (g.length >= minimum) return g;
  }
  return null;
}

/// The session that fits inside [gap]: [preferred] when there is room,
/// otherwise the whole gap rounded down to a quarter of an hour, so a 47 minute
/// gap gives a 45 minute session and never a session that runs past the gap.
Duration sessionLengthFor(
  FreeGap gap, {
  Duration preferred = kPreferredSessionLength,
  Duration minimum = kMinGapLength,
}) {
  if (gap.length >= preferred) return preferred;
  final quartered = Duration(minutes: (gap.length.inMinutes ~/ 15) * 15);
  return quartered >= minimum ? quartered : gap.length;
}

/// True when [start]..[end] touches none of [blocked].
bool isSpanFree(DateTime start, DateTime end, List<BlockedSpan> blocked) {
  if (!end.isAfter(start)) return false;
  for (final b in blocked) {
    if (start.isBefore(b.end) && end.isAfter(b.start)) return false;
  }
  return true;
}
