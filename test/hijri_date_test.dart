import 'package:fekra/features/fasting/hijri_date.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('التقويم الهجري الحسابي', () {
    test('بدايات رمضان المعروفة', () {
      expect(HijriDate.fromGregorian(DateTime(2024, 3, 11)).month, 9);
      expect(HijriDate.fromGregorian(DateTime(2024, 3, 11)).day, 1);
      expect(HijriDate.fromGregorian(DateTime(2024, 3, 11)).year, 1445);

      expect(HijriDate.fromGregorian(DateTime(2025, 3, 1)).month, 9);
      expect(HijriDate.fromGregorian(DateTime(2025, 3, 1)).day, 1);
      expect(HijriDate.fromGregorian(DateTime(2025, 3, 1)).year, 1446);

      expect(HijriDate.fromGregorian(DateTime(2026, 2, 18)).month, 9);
      expect(HijriDate.fromGregorian(DateTime(2026, 2, 18)).day, 1);
      expect(HijriDate.fromGregorian(DateTime(2026, 2, 18)).year, 1447);
    });

    test('النهاردة 14 ديسمبر 2026', () {
      final h = HijriDate.fromGregorian(DateTime(2026, 12, 14));
      expect(h.label, '4 رجب 1448');
      expect(h.isRamadan, isFalse);
      expect(h.isWhiteDay, isFalse);
    });

    test('فرق اليوم بيغيّر التاريخ', () {
      final base = HijriDate.fromGregorian(DateTime(2026, 12, 14));
      final plus = HijriDate.fromGregorian(DateTime(2026, 12, 14), offsetDays: 1);
      final minus = HijriDate.fromGregorian(DateTime(2026, 12, 14), offsetDays: -1);
      expect(plus.day, base.day + 1);
      expect(minus.day, base.day - 1);
    });

    test('الأيام البيض والعد التنازلي', () {
      // 4 رجب: الأيام البيض بعد 9 أيام
      final now = DateTime(2026, 12, 14);
      expect(HijriDate.daysUntilDay(now, 13), 9);
      final white = HijriDate.after(now, 9);
      expect(white.day, 13);
      expect(white.isWhiteDay, isTrue);

      // 14 رجب النهاردة = من الأيام البيض
      final day14 = HijriDate.after(now, 10);
      expect(day14.isWhiteDay, isTrue);
      expect(day14.day, 14);
    });

    test('عد تنازلي لرمضان', () {
      final now = DateTime(2026, 12, 14);
      final days = HijriDate.daysUntilRamadan(now);
      expect(days, greaterThan(0));
      final ramadan = HijriDate.after(now, days);
      expect(ramadan.month, 9);
      expect(ramadan.day, 1);
      expect(ramadan.year, 1448);
    });
  });
}
