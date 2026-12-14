import '../../../models/fekra_models.dart';

/// حساب «فلوس النهاردة»: رقم واحد بيتحسب من داتا المستخدم الموجودة.
///
/// الطريقة: الرصيد المتاح ناقص الالتزامات اللي لسه جاية قبل القبض، مقسوم على
/// عدد الأيام الباقية. مفيش أي تخمين ومفيش أي استدعاء موديل: كل مدخل هنا من
/// الأرقام اللي المستخدم مسجلها بنفسه.
class DailyMoneyPlan {
  /// الرصيد المتاح للصرف دلوقتي (بعد الحصالة).
  final double available;

  /// التزامات لسه هتتخصم قبل القبض.
  final double obligationsLeft;

  /// الأيام الباقية لحد القبض، بالنهاردة.
  final int daysLeft;

  /// رقم النهاردة.
  final double perDay;

  /// اللي اتصرف النهاردة فعلًا.
  final double spentToday;

  /// الالتزامات الجاية بالتفصيل.
  final List<CommitmentItem> upcoming;

  const DailyMoneyPlan({
    required this.available,
    required this.obligationsLeft,
    required this.daysLeft,
    required this.perDay,
    required this.spentToday,
    required this.upcoming,
  });

  double get remainingToday => perDay - spentToday;

  bool get overToday => spentToday > perDay;

  /// الفلوس المتاحة بعد ما تتحجز الالتزامات.
  double get free => available - obligationsLeft;
}

class DailyMoneyService {
  /// بتحسب الخطة من الحالة نفسها، عشان الشاشة والتنبيه يستخدموا نفس الرقم.
  static DailyMoneyPlan planFor({
    required double available,
    required List<CommitmentItem> commitments,
    required List<FekraTransaction> transactions,
    required int salaryDay,
    required DateTime now,
  }) {
    final today = DateTime(now.year, now.month, now.day);
    final salDay = salaryDay.clamp(1, 28);
    var nextSalary = DateTime(today.year, today.month, salDay);
    if (!nextSalary.isAfter(today)) {
      nextSalary = DateTime(today.year, today.month + 1, salDay);
    }
    // من النهاردة لحد يوم القبض من غير ما نحسب يوم القبض نفسه: الفلوس لازم
    // تكفي الأيام اللي قبل ما تقبض.
    final daysLeft = nextSalary.difference(today).inDays.clamp(1, 31);

    final upcoming = commitments
        .where((c) => c.isActive && c.dueDay > today.day)
        .toList()
      ..sort((a, b) => a.dueDay.compareTo(b.dueDay));
    final obligationsLeft = upcoming.fold(0.0, (sum, c) => sum + c.monthlyAmount);

    final free = available - obligationsLeft;
    final perDay = free <= 0 ? 0.0 : free / daysLeft;

    final spentToday = transactions
        .where((t) =>
            t.type == TransactionType.expense &&
            t.date.year == today.year &&
            t.date.month == today.month &&
            t.date.day == today.day)
        .fold(0.0, (sum, t) => sum + t.amount);

    return DailyMoneyPlan(
      available: available,
      obligationsLeft: obligationsLeft,
      daysLeft: daysLeft,
      perDay: perDay,
      spentToday: spentToday,
      upcoming: upcoming,
    );
  }
}
