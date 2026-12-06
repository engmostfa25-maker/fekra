/// One place for how times are shown: 12-hour with ص (morning) / م (evening).
library;

int hour12Of(int hour24) {
  final h = hour24 % 12;
  return h == 0 ? 12 : h;
}

String periodOf(int hour24) => hour24 >= 12 ? 'م' : 'ص';

/// "5:30 م"
String fmtTime12(DateTime t) =>
    '${hour12Of(t.hour)}:${t.minute.toString().padLeft(2, '0')} ${periodOf(t.hour)}';

/// "5:00 م" for a bare hour such as work or quiet hours.
String fmtHour12(int hour24) => '${hour12Of(hour24)}:00 ${periodOf(hour24)}';

/// "5 م" without the zero minutes, for tight spaces.
String fmtHourShort12(int hour24) => '${hour12Of(hour24)} ${periodOf(hour24)}';

/// 12-hour parts back to a 24-hour hour. [isPm] true for م.
int hour24From(int hour12, bool isPm) => (hour12 % 12) + (isPm ? 12 : 0);
