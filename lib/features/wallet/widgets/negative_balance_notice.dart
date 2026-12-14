import 'package:flutter/material.dart';

/// حالة الرصيد بالسالب.
///
/// الفلوس ممكن تبقى بالسالب فعلًا (حركة بنك اتخصمت، أو محجوز في الحصالة أكبر
/// من اللي معاه). القاعدة: الرقم يظهر زي ما هو، ومعاه تفسيره وسطر واحد إيه
/// اللي يعمله — ممنوع سالب من غير تفسير، وممنوع يتحوّل صفر كأنه مفيش مشكلة.
class NegativeBalanceNotice extends StatelessWidget {
  const NegativeBalanceNotice({
    super.key,
    required this.available,
    required this.amountText,
    required this.lockedText,
    required this.currency,
  });

  /// المتاح الفعلي. لو مش سالب، الويدجت مابترسمش حاجة.
  final double available;
  final String amountText;
  final String lockedText;

  /// مش مستخدمة في النص (الأرقام بتيجي منسقة بالعملة خلاص)، ومحتاجة عشان
  /// الشاشات تبعتها من غير ما تتغير.
  final String currency;

  @override
  Widget build(BuildContext context) {
    if (available >= 0) return const SizedBox.shrink();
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
          const Row(
            children: [
              Icon(Icons.error_outline_rounded, size: 18, color: red),
              SizedBox(width: 6),
              Text('رصيدك بالسالب',
                  style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w700,
                      color: red)),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            'المتاح معاك $amountText، وفي $lockedText محجوزة في الحصالة أكتر من اللي معاك.',
            style: const TextStyle(fontSize: 12.5, height: 1.5),
          ),
          const SizedBox(height: 4),
          const Text(
            'سجّل دخل، أو قلّل المحجوز في الهدف، أو عدّل الحركة اللي اتسجلت غلط.',
            style: TextStyle(fontSize: 12.5, height: 1.5),
          ),
        ],
      ),
    );
  }
}
