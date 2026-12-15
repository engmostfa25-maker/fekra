import 'package:flutter/material.dart';

import '../../ai_companion/widgets/brand_mark_avatar.dart';

/// الكبسولة الثابتة اللي ميرا بتظهر فيها فوق التطبيقات.
///
/// النافذة نفسها بتتعمل بمقاس النوتش الحقيقي (من FloatingAvatarService)،
/// والويدجت ده بيملا النافذة كلها: أسود زي شريط الحالة، والمارك وعين الكاميرا
/// في النص، ونبضة صوت وقت الكلام. كل المقاسات نسبة من ارتفاع النافذة عشان
/// تظبط على أي density وأي مقاس شاشة.
class MiraCapsule extends StatelessWidget {
  const MiraCapsule({super.key, required this.active, this.onTap});

  /// بتسمع أو بتفكر أو بتتكلم: بتظهر النبضة.
  final bool active;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final h = constraints.maxHeight.isFinite && constraints.maxHeight > 0
              ? constraints.maxHeight
              : 26.0;
          final markSize = h * 0.62;
          final dot = h * 0.30;
          return Container(
            decoration: BoxDecoration(
              color: Colors.black,
              borderRadius: BorderRadius.circular(h / 2),
              border: Border.all(color: Colors.white.withValues(alpha: 0.10)),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                BrandMarkAvatar(size: markSize, animate: false),
                SizedBox(width: h * 0.30),
                // عين الكاميرا في النص، بنفس حجمها في النوتش.
                Container(
                  width: dot,
                  height: dot,
                  decoration: BoxDecoration(
                    color: const Color(0xFF0B0D10),
                    shape: BoxShape.circle,
                    border:
                        Border.all(color: Colors.white.withValues(alpha: 0.14)),
                  ),
                ),
                if (active) ...[
                  SizedBox(width: h * 0.26),
                  MiraPulse(height: h),
                ],
              ],
            ),
          );
        },
      ),
    );
  }
}

/// نبضة صوت صغيرة: تلات شرطات بارتفاع مختلف، بنسبة من ارتفاع الكبسولة.
class MiraPulse extends StatelessWidget {
  const MiraPulse({super.key, this.height = 26});

  final double height;

  @override
  Widget build(BuildContext context) {
    final base = height;
    final bars = [base * 0.24, base * 0.48, base * 0.32];
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (final b in bars)
          Container(
            margin: EdgeInsets.symmetric(horizontal: base * 0.05),
            width: base * 0.09,
            height: b,
            decoration: BoxDecoration(
              color: const Color(0xFF007AFF),
              borderRadius: BorderRadius.circular(2),
            ),
          ),
      ],
    );
  }
}
