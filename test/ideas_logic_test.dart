// الأربع أفكار المحلية: الحساب نفسه، بأرقام بتتحسب باليد.
import 'package:fekra/features/ideas/ideas_logic.dart';
import 'package:fekra/models/fekra_models.dart';
import 'package:flutter_test/flutter_test.dart';

FekraTransaction _tx(TransactionType type, double amount, String category, DateTime d) =>
    FekraTransaction(
      id: 't${d.millisecondsSinceEpoch}$amount',
      type: type,
      amount: amount,
      category: category,
      description: '',
      date: d,
    );

FekraEvent _ev(String title, DateTime start, DateTime end, {bool done = false}) =>
    FekraEvent(
      id: 'e${start.millisecondsSinceEpoch}',
      title: title,
      type: EventType.personal,
      source: EventSource.user,
      startTime: start,
      endTime: end,
      isCompleted: done,
    );

void main() {
  test('العادة: السلسلة بتتحسب من النهاردة أو من إمبارح لو النهاردة لسه', () {
    final today = DateTime(2026, 12, 15);
    final h = Habit(id: 'h1', title: 'مشي', done: {
      today,
      today.subtract(const Duration(days: 1)),
      today.subtract(const Duration(days: 2)),
      today.subtract(const Duration(days: 5)),
    });
    expect(h.streakOn(today), 3);
    // النهاردة لسه ما اتعملتش: السلسلة لسه ٢ ومش بتتكسر
    final y = Habit(id: 'h2', title: 'قراية', done: {
      today.subtract(const Duration(days: 1)),
      today.subtract(const Duration(days: 2)),
    });
    expect(y.streakOn(today), 2);
    // آخر مرة من ٣ أيام = صفر
    expect(Habit(id: 'h3', title: 'x', done: {today.subtract(const Duration(days: 3))})
        .streakOn(today), 0);
  });

  test('العادة: نسبة الالتزام في ٧ أيام', () {
    final today = DateTime(2026, 12, 15);
    final h = Habit(id: 'h', title: 'مشي', done: {
      for (var i = 0; i < 7; i += 2) today.subtract(Duration(days: i)),
    });
    expect(h.rate(now: today), closeTo(4 / 7, 1e-9));
  });

  test('العادة: الدوسة بتضيف اليوم وبعدين بتشيله', () {
    final today = DateTime(2026, 12, 15, 18, 30);
    final h = Habit(id: 'h', title: 'مشي');
    final on = h.toggled(today);
    expect(on.doneOn(today), isTrue);
    expect(on.done.single, DateTime(2026, 12, 15), reason: 'اليوم من غير ساعة');
    expect(on.toggled(today).doneOn(today), isFalse);
  });

  test('توقع آخر الشهر: ١٥ يوم صرفوا ٣٠٠٠ من ٥٠٠٠ متاح', () {
    final now = DateTime(2026, 12, 15);
    final tx = [
      _tx(TransactionType.expense, 2000, 'أكل', DateTime(2026, 12, 2)),
      _tx(TransactionType.expense, 1000, 'مواصلات', DateTime(2026, 12, 10)),
      _tx(TransactionType.income, 6000, 'شغل', DateTime(2026, 12, 1)),
      // الشهر اللي فات ما يتحسبش
      _tx(TransactionType.expense, 9999, 'أكل', DateTime(2026, 11, 20)),
    ];
    final f = forecastMonth(availableNow: 5000, transactions: tx, now: now);
    expect(f.spentSoFar, 3000);
    expect(f.incomeSoFar, 6000);
    expect(f.dailyAverage, 200, reason: '3000 على 15 يوم');
    expect(f.projectedSpend, 6200, reason: '200 في 31 يوم');
    expect(f.daysLeft, 16);
    expect(f.projectedEnd, 5000 - 200 * 16);
    expect(f.willEndShort, isFalse);
  });

  test('توقع آخر الشهر: بيقول ناقص لما المعدل يكسر المتاح', () {
    final now = DateTime(2026, 12, 20);
    final tx = [_tx(TransactionType.expense, 4000, 'أكل', DateTime(2026, 12, 5))];
    final f = forecastMonth(availableNow: 1000, transactions: tx, now: now);
    expect(f.dailyAverage, 200);
    expect(f.projectedEnd, lessThan(0));
    expect(f.willEndShort, isTrue);
  });

  test('المراجعة الأسبوعية: المجموع وأكبر بند والمقارنة بالأسبوع اللي فات', () {
    final now = DateTime(2026, 12, 15);
    final tx = [
      _tx(TransactionType.expense, 300, 'أكل', DateTime(2026, 12, 15)),
      _tx(TransactionType.expense, 200, 'أكل', DateTime(2026, 12, 12)),
      _tx(TransactionType.expense, 100, 'مواصلات', DateTime(2026, 12, 10)),
      _tx(TransactionType.income, 1000, 'شغل', DateTime(2026, 12, 11)),
      // الأسبوع اللي فات
      _tx(TransactionType.expense, 400, 'أكل', DateTime(2026, 12, 5)),
      // أقدم من كده ما يتحسبش
      _tx(TransactionType.expense, 777, 'أكل', DateTime(2026, 11, 20)),
    ];
    final events = [
      _ev('جيم', DateTime(2026, 12, 14, 18), DateTime(2026, 12, 14, 19), done: true),
      _ev('مذاكرة', DateTime(2026, 12, 13, 20), DateTime(2026, 12, 13, 21)),
      _ev('قديم', DateTime(2026, 12, 1, 20), DateTime(2026, 12, 1, 21)),
    ];
    final r = weeklyReview(transactions: tx, events: events, now: now);
    expect(r.spent, 600);
    expect(r.income, 1000);
    expect(r.topCategory, 'أكل');
    expect(r.topCategoryAmount, 500);
    expect(r.lastWeekSpent, 400);
    expect(r.changePct, closeTo(0.5, 1e-9));
    expect(r.completedEvents, 1);
    expect(r.missedEvents, 1, reason: 'مذاكرة فاتت من غير ما تتعلّم');
  });

  test('الوقت الفاضي: بيطلع الفراغات بين المواعيد وبيرمي اللي أقل من الحد', () {
    final day = DateTime(2026, 12, 15);
    final events = [
      _ev('شغل', DateTime(2026, 12, 15, 9), DateTime(2026, 12, 15, 13)),
      _ev('قهوة', DateTime(2026, 12, 15, 14), DateTime(2026, 12, 15, 14, 20)),
      _ev('جيم', DateTime(2026, 12, 15, 17), DateTime(2026, 12, 15, 18)),
    ];
    final slots = idleSlots(
      events: events,
      day: day,
      from: DateTime(2026, 12, 15, 8),
      to: DateTime(2026, 12, 15, 20),
    );
    // ٨-٩ (٦٠)، ١٣-١٤ (٦٠)، ١٤:٢٠-١٧ (١٦٠)، ١٨-٢٠ (١٢٠)
    expect(slots.map((s) => s.minutes).toList(), [60, 60, 160, 120]);
    expect(slots.first.start, DateTime(2026, 12, 15, 8));
    expect(slots.last.end, DateTime(2026, 12, 15, 20));
  });

  test('الوقت الفاضي: ميعاد ملزوق في ميعاد ما بيكسرش الحساب', () {
    final day = DateTime(2026, 12, 15);
    final events = [
      _ev('أ', DateTime(2026, 12, 15, 9), DateTime(2026, 12, 15, 12)),
      _ev('ب', DateTime(2026, 12, 15, 10), DateTime(2026, 12, 15, 11)),
    ];
    final slots = idleSlots(
      events: events,
      day: day,
      from: DateTime(2026, 12, 15, 9),
      to: DateTime(2026, 12, 15, 13),
      minMinutes: 30,
    );
    expect(slots.single.start, DateTime(2026, 12, 15, 12));
    expect(slots.single.minutes, 60);
  });
}
