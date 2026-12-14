/// التقويم الهجري بالتحويل الحسابي (الطريقة الجدولية).
///
/// الطريقة دي بتطلع نفس بدايات رمضان المعروفة: ١ رمضان ١٤٤٥ = ١١ مارس ٢٠٢٤،
/// و١ رمضان ١٤٤٦ = ١ مارس ٢٠٢٥، و١ رمضان ١٤٤٧ = ١٨ فبراير ٢٠٢٦. لكنها
/// تقريبية: ممكن تفرق يوم عن رؤية الهلال أو عن تقويم أم القرى الرسمي، عشان
/// كده شاشة الصيام فيها فرق يوم المستخدم بيظبطه بنفسه.
class HijriDate {
  final int year;
  final int month;
  final int day;

  const HijriDate(this.year, this.month, this.day);

  static const List<String> monthNames = [
    'محرم',
    'صفر',
    'ربيع الأول',
    'ربيع الآخر',
    'جمادى الأولى',
    'جمادى الآخرة',
    'رجب',
    'شعبان',
    'رمضان',
    'شوال',
    'ذو القعدة',
    'ذو الحجة',
  ];

  String get monthName => monthNames[(month - 1).clamp(0, 11)];

  /// مثال: 4 رجب 1448
  String get label => '$day $monthName $year';

  /// الأيام البيض: ١٣ و١٤ و١٥ من الشهر الهجري.
  bool get isWhiteDay => day == 13 || day == 14 || day == 15;

  bool get isRamadan => month == 9;

  static HijriDate fromGregorian(DateTime date, {int offsetDays = 0}) =>
      _fromJulian(_toJulian(date) + offsetDays);

  static int _toJulian(DateTime d) {
    var y = d.year;
    var m = d.month;
    if (m < 3) {
      y -= 1;
      m += 12;
    }
    final a = y ~/ 100;
    final b = 2 - a + a ~/ 4;
    return (365.25 * (y + 4716)).floor() +
        (30.6001 * (m + 1)).floor() +
        d.day +
        b -
        1524;
  }

  static HijriDate _fromJulian(int jd) {
    final l = jd - 1948440 + 10632;
    final n = (l - 1) ~/ 10631;
    final l2 = l - 10631 * n + 354;
    final j = ((10985 - l2) ~/ 5316) * ((50 * l2) ~/ 17719) +
        ((l2 ~/ 5670) * ((43 * l2) ~/ 15238));
    final l3 = l2 -
        (((30 - j) ~/ 15) * ((17719 * j) ~/ 50)) -
        ((j ~/ 16) * ((15238 * j) ~/ 43)) +
        29;
    final m = (24 * l3) ~/ 709;
    final d = l3 - (709 * m) ~/ 24;
    final y = 30 * n + j - 30;
    return HijriDate(y, m, d);
  }

  /// التاريخ الهجري بعد [days] يوم من [from].
  static HijriDate after(DateTime from, int days, {int offsetDays = 0}) =>
      fromGregorian(DateTime(from.year, from.month, from.day + days),
          offsetDays: offsetDays);

  /// كام يوم من [from] لحد يوم [day] في أي شهر هجري (بيستخدم للأيام البيض).
  static int daysUntilDay(DateTime from, int day, {int offsetDays = 0}) {
    for (var i = 0; i <= 60; i++) {
      if (after(from, i, offsetDays: offsetDays).day == day) return i;
    }
    return -1;
  }

  /// كام يوم من [from] لحد ١ رمضان الجاي.
  static int daysUntilRamadan(DateTime from, {int offsetDays = 0}) {
    for (var i = 1; i <= 400; i++) {
      final h = after(from, i, offsetDays: offsetDays);
      if (h.month == 9 && h.day == 1) return i;
    }
    return -1;
  }
}
