/// الصيام: الأيام اللي صامها، والقضاء اللي عليه.
///
/// الاثنين والخميس بيتحسبوا من التاريخ الميلادي (يوم الأسبوع)، وده مضبوط.
/// الأيام البيض ورمضان بيتحسبوا من [HijriDate] (تحويل حسابي تقريبي،
/// والمستخدم بيظبط فرق اليوم بنفسه).
class FastingLog {
  /// أيام صامها، بصيغة yyyy-mm-dd.
  final List<String> fastedDays;

  /// أيام قضاء لسه عليه.
  final int qadaLeft;

  /// فرق الأيام اللي المستخدم بيظبطه على التقويم الهجري الحسابي (‎-2..+2).
  final int hijriOffset;

  const FastingLog(
      {this.fastedDays = const [], this.qadaLeft = 0, this.hijriOffset = 0});

  static String dayKey(DateTime at) {
    final m = at.month.toString().padLeft(2, '0');
    final d = at.day.toString().padLeft(2, '0');
    return '${at.year}-$m-$d';
  }

  bool fastedOn(DateTime at) => fastedDays.contains(dayKey(at));

  /// الاثنين = 1، الخميس = 4 في DateTime.weekday.
  static bool sunnaDay(DateTime at) => at.weekday == DateTime.monday || at.weekday == DateTime.thursday;

  String weekdayName(DateTime at) {
    const names = [
      'الاثنين',
      'الثلاثاء',
      'الأربعاء',
      'الخميس',
      'الجمعة',
      'السبت',
      'الأحد',
    ];
    return names[at.weekday - 1];
  }

  FastingLog toggleToday(DateTime at) {
    final key = dayKey(at);
    if (fastedDays.contains(key)) {
      return copyWith(fastedDays: fastedDays.where((d) => d != key).toList());
    }
    return copyWith(fastedDays: [...fastedDays, key].take(400).toList());
  }

  FastingLog fastQada(DateTime at) {
    if (qadaLeft <= 0) return this;
    final next = toggleToday(at);
    return next.copyWith(qadaLeft: qadaLeft - 1);
  }

  /// أيام متتالية صامها، بتتوقف عند أول يوم ناقص.
  int streak(DateTime at) {
    var count = 0;
    var day = DateTime(at.year, at.month, at.day);
    while (fastedDays.contains(dayKey(day)) && count < 400) {
      count++;
      day = day.subtract(const Duration(days: 1));
    }
    return count;
  }

  FastingLog copyWith({List<String>? fastedDays, int? qadaLeft, int? hijriOffset}) =>
      FastingLog(
        fastedDays: fastedDays ?? this.fastedDays,
        qadaLeft: qadaLeft ?? this.qadaLeft,
        hijriOffset: (hijriOffset ?? this.hijriOffset).clamp(-2, 2),
      );

  Map<String, dynamic> toJson() =>
      {'fastedDays': fastedDays, 'qadaLeft': qadaLeft, 'hijriOffset': hijriOffset};

  static FastingLog fromJson(dynamic raw) {
    if (raw is! Map) return const FastingLog();
    return FastingLog(
      fastedDays:
          (raw['fastedDays'] as List?)?.map((e) => e.toString()).toList() ?? const [],
      qadaLeft: (raw['qadaLeft'] as num?)?.toInt() ?? 0,
      hijriOffset: ((raw['hijriOffset'] as num?)?.toInt() ?? 0).clamp(-2, 2),
    );
  }
}
