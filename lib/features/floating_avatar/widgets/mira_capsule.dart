import 'package:flutter/material.dart';

import '../../ai_companion/widgets/brand_mark_avatar.dart';
import '../../ai_companion/widgets/brand_avatar.dart';
import '../floating_avatar_service.dart';

/// الكبسولة الثابتة اللي ميرا بتظهر فيها فوق التطبيقات.
///
/// نفس اللون الأسود بتاع شريط الحالة، والمارك الجديد على جنب عين الكاميرا،
/// وخط رفيع حوالينها عشان تبان على الخلفية الغامقة. وقت السكات بتصغر وبتبقى
/// في النص بالظبط، ووقت الكلام بتتوسّع بنبضة صوت.
class MiraCapsule extends StatelessWidget {
  const MiraCapsule({super.key, required this.active, this.onTap});

  /// بتسمع أو بتفكر أو بتتكلم: بتتوسّع وتظهر النبضة.
  final bool active;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        curve: Curves.easeOut,
        height: kCapsuleHeight,
        width: active ? kCapsuleActiveWidth : kCapsuleWidth,
        padding: const EdgeInsets.symmetric(horizontal: 8),
        decoration: BoxDecoration(
          color: Colors.black,
          borderRadius: BorderRadius.circular(kCapsuleHeight / 2),
          border: Border.all(color: Colors.white.withValues(alpha: 0.10)),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            // المارك لوحده على شفاف: مفيش مربع أزرق جوه الكبسولة.
            const BrandMarkAvatar(size: 20, animate: false),
            const SizedBox(width: 8),
            // عين الكاميرا زي ما هي في النوتش، عشان الكبسولة تبان مدمجة مع
            // الكاميرا مش معلقة في الفراغ.
            Container(
              width: 9,
              height: 9,
              decoration: BoxDecoration(
                color: const Color(0xFF0B0D10),
                shape: BoxShape.circle,
                border: Border.all(color: Colors.white.withValues(alpha: 0.14)),
              ),
            ),
            if (active) ...[
              const SizedBox(width: 8),
              const MiraPulse(),
            ],
          ],
        ),
      ),
    );
  }
}

/// نبضة صوت صغيرة: تلات شرطات بارتفاع مختلف.
class MiraPulse extends StatelessWidget {
  const MiraPulse({super.key});

  static const _heights = [6.0, 12.0, 8.0];

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (final h in _heights)
          Container(
            margin: const EdgeInsets.symmetric(horizontal: 1.5),
            width: 2.5,
            height: h,
            decoration: BoxDecoration(
              color: BrandAvatar.brandBlue,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
      ],
    );
  }
}
