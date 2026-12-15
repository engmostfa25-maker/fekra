import 'package:flutter/material.dart';

/// تنبيه «حجز أكبر من فلوسك».
///
/// المشكلة بتتقال كحجز زيادة، مش كرصيد سالب: المتاح على الشاشة بيبقى صفر،
/// والتنبيه بيشرح بالأرقام إيه اللي حصل (محجوز كام، واللي معاه كام، والفرق
/// كام) وبيدي حل واحد واضح. ممنوع رقم سالب يظهر كرصيد في أي مكان.
class NegativeBalanceNotice extends StatelessWidget {
  const NegativeBalanceNotice({
    super.key,
    required this.over,
    required this.lockedText,
    required this.moneyText,
    required this.overText,
    this.fromGoalReserve = true,
  });

  /// السالب جاي من حجز أكبر من الفلوس، ولا من صرف أكبر من الدخل؟
  final bool fromGoalReserve;

  /// قد إيه الحجز زايد. لو صفر، الويدجت مابترسمش حاجة.
  final double over;
  final String lockedText;
  final String moneyText;
  final String overText;

  @override
  Widget build(BuildContext context) {
    if (over <= 0) return const SizedBox.shrink();
    const red = Color(0xFFDC2626);
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: red.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: red.withValues(alpha: 0.35)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.error_outline_rounded, size: 18, color: red),
              SizedBox(width: 6),
              Text(fromGoalReserve ? 'حجز أكبر من فلوسك' : 'صرفت أكتر من اللي دخل',
                  style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w700,
                      color: red)),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            fromGoalReserve
                ? 'محجوز في الحصالة $lockedText، واللي معاك $moneyText، فيه $overText محجوزين أكتر من اللي معاك.'
                : 'اللي معاك $moneyText، والمصروف زاد عنهم بـ$overText.',
            style: const TextStyle(fontSize: 12.5, height: 1.5),
          ),
          const SizedBox(height: 4),
          Text(
            fromGoalReserve
                ? 'قلّل حجز الهدف، أو سجّل دخل.'
                : 'سجّل دخل، أو عدّل الحركة اللي اتسجلت غلط.',
            style: const TextStyle(fontSize: 12.5, height: 1.5),
          ),
        ],
      ),
    );
  }
}
