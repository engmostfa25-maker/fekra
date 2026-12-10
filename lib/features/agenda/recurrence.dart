// قاعدة التكرار: مصدر واحد للحقيقة بدل نسخ المواعيد.
//
// الميعاد المتكرر بيتحفظ مرة واحدة، وبعدها بيتولّد لكل يوم بيحين فيه.
// مفيش نسخ بتتحفظ في القاعدة، عشان تعديل واحد يبان في كل الشاشات.
//
// القاعدة نص قصير جوه الميعاد نفسه (مش جدول جديد):
//   DAILY                كل يوم
//   WEEKLY:1,3,5         أيام الأسبوع (1 = الاثنين زي DateTime.weekday)
//   MONTHLY:15           يوم 15 من كل شهر
// وممكن يتضاف في الآخر `;UNTIL=2027-01-31` لآخر يوم في السلسلة.
//
// كل الدوال هنا بتحسب على مستوى اليوم (سنة/شهر/يوم) من غير ساعات، عشان
// التوقيت الصيفي وتحويلات الساعة ما يزحّفوش اليوم نفسه.
library;

enum RecurrenceKind { none, daily, weekly, monthly }

class Recurrence {
  final RecurrenceKind kind;

  /// أيام الأسبوع للسلسلة الأسبوعية (1 = الاثنين .. 7 = الأحد).
  final Set<int> weekdays;

  /// يوم الشهر للسلسلة الشهرية (1..31).
  final int? dayOfMonth;

  /// آخر يوم مسموح فيه السلسلة، شامل.
  final DateTime? until;

  const Recurrence({
    required this.kind,
    this.weekdays = const {},
    this.dayOfMonth,
    this.until,
  });

  static const Recurrence none = Recurrence(kind: RecurrenceKind.none);

  static Recurrence daily({DateTime? until}) =>
      Recurrence(kind: RecurrenceKind.daily, until: until);

  static Recurrence weekly(Set<int> days, {DateTime? until}) =>
      Recurrence(kind: RecurrenceKind.weekly, weekdays: days, until: until);

  static Recurrence monthly(int day, {DateTime? until}) => Recurrence(
      kind: RecurrenceKind.monthly, dayOfMonth: day.clamp(1, 31), until: until);

  bool get repeats => kind != RecurrenceKind.none;

  /// القاعدة زي ما بتتحفظ. فاضي لو مفيش تكرار.
  String toRule() {
    final core = switch (kind) {
      RecurrenceKind.none => '',
      RecurrenceKind.daily => 'DAILY',
      RecurrenceKind.weekly =>
        'WEEKLY:${(weekdays.toList()..sort()).join(',')}',
      RecurrenceKind.monthly => 'MONTHLY:$dayOfMonth',
    };
    if (core.isEmpty) return '';
    final u = until;
    if (u == null) return core;
    final y = u.year.toString().padLeft(4, '0');
    final m = u.month.toString().padLeft(2, '0');
    final d = u.day.toString().padLeft(2, '0');
    return '$core;UNTIL=$y-$m-$d';
  }

  /// بترجع [none] لأي نص مش مفهوم، عشان الميعاد يفضل ميعاد عادي مش سلسلة غلط.
  static Recurrence parse(String? rule) {
    final raw = (rule ?? '').trim();
    if (raw.isEmpty) return none;
    final parts = raw.split(';');
    final head = parts.first.trim().toUpperCase();
    DateTime? until;
    for (final p in parts.skip(1)) {
      final kv = p.split('=');
      if (kv.length == 2 && kv[0].trim().toUpperCase() == 'UNTIL') {
        final parsed = DateTime.tryParse(kv[1].trim());
        if (parsed != null) {
          until = DateTime(parsed.year, parsed.month, parsed.day);
        }
      }
    }
    if (head == 'DAILY') {
      return Recurrence(kind: RecurrenceKind.daily, until: until);
    }
    if (head.startsWith('WEEKLY')) {
      final tail = head.contains(':') ? head.substring(head.indexOf(':') + 1) : '';
      final days = <int>{};
      for (final chunk in tail.split(',')) {
        final n = int.tryParse(chunk.trim());
        if (n != null && n >= 1 && n <= 7) days.add(n);
      }
      if (days.isEmpty) return none;
      return Recurrence(kind: RecurrenceKind.weekly, weekdays: days, until: until);
    }
    if (head.startsWith('MONTHLY')) {
      final tail = head.contains(':') ? head.substring(head.indexOf(':') + 1) : '';
      final n = int.tryParse(tail.trim());
      if (n == null || n < 1 || n > 31) return none;
      return Recurrence(kind: RecurrenceKind.monthly, dayOfMonth: n, until: until);
    }
    return none;
  }

  /// وصف بالعربي للعرض: «كل يوم»، «كل اثنين وأربع»، «يوم 15 من كل شهر».
  String get label {
    switch (kind) {
      case RecurrenceKind.none:
        return '';
      case RecurrenceKind.daily:
        return 'كل يوم';
      case RecurrenceKind.weekly:
        final names = weekdays.toList()..sort();
        final words = names.map(_weekdayName).join(' و');
        return 'كل $words';
      case RecurrenceKind.monthly:
        return 'يوم $dayOfMonth من كل شهر';
    }
  }

  static String _weekdayName(int n) => switch (n) {
        1 => 'اثنين',
        2 => 'ثلاثاء',
        3 => 'أربع',
        4 => 'خميس',
        5 => 'جمعة',
        6 => 'سبت',
        7 => 'أحد',
        _ => '',
      };

  /// اليوم ده فيه نسخة من السلسلة اللي بدأت [seriesStart]؟
  bool occursOn(DateTime seriesStart, DateTime day) {
    if (!repeats) return false;
    final start = DateTime(seriesStart.year, seriesStart.month, seriesStart.day);
    final d = DateTime(day.year, day.month, day.day);
    if (d.isBefore(start)) return false;
    final u = until;
    if (u != null && d.isAfter(u)) return false;
    switch (kind) {
      case RecurrenceKind.none:
        return false;
      case RecurrenceKind.daily:
        return true;
      case RecurrenceKind.weekly:
        return weekdays.contains(d.weekday);
      case RecurrenceKind.monthly:
        final wanted = dayOfMonth ?? start.day;
        final lastDay = DateTime(d.year, d.month + 1, 0).day;
        // 31 في شهر 30 يوم بيتحول لآخر يوم فيه، مش يتشال.
        return d.day == (wanted > lastDay ? lastDay : wanted);
    }
  }
}

/// يوم 31 في شهر أقصر بيتحول لآخر يوم فيه.
int clampedDayOfMonth(DateTime day, int wanted) {
  final lastDay = DateTime(day.year, day.month + 1, 0).day;
  return wanted > lastDay ? lastDay : wanted;
}
