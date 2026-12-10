import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../models/fekra_models.dart';
import '../../core/utils/time_format.dart';

/// كيف يشوف المستخدم نفس البيانات: قائمة، كالندر، كانبان، تايم لاين.
enum AgendaViewMode { list, calendar, kanban, timeline }

const Map<AgendaViewMode, String> agendaViewLabels = {
  AgendaViewMode.list: 'قايمة',
  AgendaViewMode.calendar: 'كالندر',
  AgendaViewMode.kanban: 'كانبان',
  AgendaViewMode.timeline: 'تايم لاين',
};

/// الشكل المحفوظ في الإعدادات بيرجع لنوعه، ولو مش معروف بيرجع null
/// عشان الشاشة تفضل على اللي اتبعتلها.
AgendaViewMode? agendaModeFromName(String? name) {
  for (final m in AgendaViewMode.values) {
    if (m.name == (name ?? '')) return m;
  }
  return null;
}

const Map<AgendaViewMode, String> agendaViewHints = {
  AgendaViewMode.list: '',
  AgendaViewMode.calendar: 'دوس على أي يوم تشوف مواعيده، وأي حاجة تضيفها بتظهر في باقي الأشكال.',
  AgendaViewMode.kanban: 'اسحب أي كارت لعمود تاني، وده بيغيّر ميعاده على طول.',
  AgendaViewMode.timeline: 'الخط الأزرق = دلوقتي. اسحب الجدول جنب لو الأسبوع زحمه.',
};

Color agendaEventColor(EventType type) {
  switch (type) {
    case EventType.work:
      return const Color(0xFF5856D6);
    case EventType.personal:
      return const Color(0xFF007AFF);
    case EventType.skill:
      return const Color(0xFFFF9500);
    case EventType.finance:
      return const Color(0xFFFF3B30);
    case EventType.medical:
      return const Color(0xFF30B0C7);
    case EventType.leisure:
      return const Color(0xFF34C759);
  }
}

IconData agendaEventIcon(EventType type) {
  switch (type) {
    case EventType.work:
      return Icons.work_outline;
    case EventType.personal:
      return Icons.person_outline;
    case EventType.skill:
      return Icons.school_outlined;
    case EventType.finance:
      return Icons.payments_outlined;
    case EventType.medical:
      return Icons.local_hospital_outlined;
    case EventType.leisure:
      return Icons.sports_soccer_outlined;
  }
}

/// اسم النوع اللي بيتعرض: الثابت ليه اسمه (شغل/صلاة) وإلا نوع الميعاد.
String agendaEntryLabel(FekraEvent e) => switch (e.source) {
      EventSource.workHours => 'وقت الشغل',
      EventSource.prayer => 'صلاة',
      EventSource.meal => 'أكل',
      EventSource.user => agendaTypeLabel(e.type),
    };

String agendaTypeLabel(EventType type) {
  switch (type) {
    case EventType.work:
      return 'عمل';
    case EventType.personal:
      return 'شخصي';
    case EventType.skill:
      return 'مهارة';
    case EventType.finance:
      return 'مالي';
    case EventType.medical:
      return 'صحة';
    case EventType.leisure:
      return 'رفاهية';
  }
}

DateTime agendaDayOf(DateTime d) => DateTime(d.year, d.month, d.day);

bool agendaSameDay(DateTime a, DateTime b) =>
    a.year == b.year && a.month == b.month && a.day == b.day;

String agendaTwo(int v) => v.toString().padLeft(2, '0');

String agendaTimeText(DateTime t) => fmtTime12(t);

/// النطاق بكلمات عربي: «من 10:00 ص لـ 11:30 ص».
/// الشرطة كانت بتتقرأ مقلوبة في سياق RTL («11:30 - 10:00»)، فالكلمات هي اللي
/// بتثبت الترتيب في كل الشاشات (قايمة، كانبان، تايم لاين).
String agendaTimeRange(FekraEvent e) =>
    'من ${agendaTimeText(e.startTime)} لـ ${agendaTimeText(e.endTime)}';

String agendaCountLabel(int count) {
  if (count == 0) return '';
  if (count == 1) return 'ميعاد واحد';
  if (count == 2) return 'ميعادين';
  if (count <= 10) return '$count مواعيد';
  return '$count ميعاد';
}

/// رقم عمود الأسبوع المصري (السبت أول يوم): 0 = السبت … 6 = الجمعة.
int agendaWeekColumn(DateTime d) => (d.weekday + 1) % 7;

const List<String> agendaWeekdayShort = ['سبت', 'أحد', 'اثن', 'ثلا', 'أرب', 'خمي', 'جمع'];

String agendaShortWeekday(DateTime d) => agendaWeekdayShort[agendaWeekColumn(d)];

String agendaMonthLabel(DateTime d) => DateFormat('MMMM yyyy', 'ar').format(d);

String agendaFullDayLabel(DateTime d) => DateFormat('EEEE d MMMM', 'ar').format(d);

String agendaDayMonthLabel(DateTime d) => DateFormat('d MMMM', 'ar').format(d);

String agendaRangeLabel(DateTime start, int days) {
  final end = start.add(Duration(days: days - 1));
  if (start.month == end.month) {
    return 'من ${DateFormat('d', 'ar').format(start)} لـ ${DateFormat('d MMMM', 'ar').format(end)}';
  }
  return 'من ${agendaDayMonthLabel(start)} لـ ${agendaDayMonthLabel(end)}';
}

String agendaRelativeDayLabel(DateTime day, DateTime now) {
  final diff = agendaDayOf(day).difference(agendaDayOf(now)).inDays;
  if (diff == 0) return 'النهاردة';
  if (diff == 1) return 'بكرة';
  if (diff == -1) return 'امبارح';
  return agendaFullDayLabel(day);
}

/// أعمدة الكانبان: نفس المواعيد والمهام، بس متقسّمة حسب حالتها الزمنية.
enum AgendaBucket { overdue, today, tomorrow, later, done }

const List<AgendaBucket> agendaBucketOrder = [
  AgendaBucket.overdue,
  AgendaBucket.today,
  AgendaBucket.tomorrow,
  AgendaBucket.later,
  AgendaBucket.done,
];

String agendaBucketLabel(AgendaBucket bucket) {
  switch (bucket) {
    case AgendaBucket.overdue:
      return 'متأخر';
    case AgendaBucket.today:
      return 'النهاردة';
    case AgendaBucket.tomorrow:
      return 'بكرة';
    case AgendaBucket.later:
      return 'بعدين';
    case AgendaBucket.done:
      return 'خلص';
  }
}

Color agendaBucketColor(AgendaBucket bucket) {
  switch (bucket) {
    case AgendaBucket.overdue:
      return const Color(0xFFFF3B30);
    case AgendaBucket.today:
      return const Color(0xFF007AFF);
    case AgendaBucket.tomorrow:
      return const Color(0xFF5856D6);
    case AgendaBucket.later:
      return const Color(0xFF8E8E93);
    case AgendaBucket.done:
      return const Color(0xFF34C759);
  }
}

AgendaBucket agendaBucketOf(FekraEvent e, DateTime now) {
  if (e.isCompleted) return AgendaBucket.done;
  final diff = agendaDayOf(e.startTime).difference(agendaDayOf(now)).inDays;
  if (diff < 0) return AgendaBucket.overdue;
  if (diff == 0) return AgendaBucket.today;
  if (diff == 1) return AgendaBucket.tomorrow;
  return AgendaBucket.later;
}

/// التاريخ اللي بيتحط للميعاد لما الكارت يتسحب لعمود معيّن.
DateTime? agendaTargetDateForBucket(AgendaBucket bucket, DateTime now) {
  final today = agendaDayOf(now);
  switch (bucket) {
    case AgendaBucket.overdue:
      return today.subtract(const Duration(days: 1));
    case AgendaBucket.today:
      return today;
    case AgendaBucket.tomorrow:
      return today.add(const Duration(days: 1));
    case AgendaBucket.later:
      return today.add(const Duration(days: 7));
    case AgendaBucket.done:
      return null; // العمود ده بيغيّر الحالة مش التاريخ
  }
}

List<FekraEvent> agendaEventsForDay(List<FekraEvent> events, DateTime day) {
  final list = events.where((e) => agendaSameDay(e.startTime, day)).toList()
    ..sort((a, b) => a.startTime.compareTo(b.startTime));
  return list;
}

List<FekraEvent> agendaEventsInWindow(List<FekraEvent> events, DateTime start, int days) {
  final from = agendaDayOf(start);
  final to = from.add(Duration(days: days));
  return events
      .where((e) => !e.endTime.isBefore(from) && e.startTime.isBefore(to))
      .toList()
    ..sort((a, b) => a.startTime.compareTo(b.startTime));
}

int agendaMinutesOfDay(DateTime t) => t.hour * 60 + t.minute;
