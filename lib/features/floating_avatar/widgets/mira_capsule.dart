import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../ai_companion/widgets/brand_mark_avatar.dart';

/// الكبسولة الثابتة اللي ميرا بتظهر فيها فوق التطبيقات.
///
/// النافذة بتتعمل بمقاس النوتش الحقيقي (من FloatingAvatarService)، والويدجت
/// ده بيملا النافذة كلها. الكبسولة بتتقسم تلات أقسام:
/// [جنب] | [النوتش والكاميرا] | [جنب]
/// - الجنب الأول: مارك ميرا (BrandMarkAvatar) كامل وواضح.
/// - النص: النوتش نفسه، بنسيب مكانه فاضي وبانرسم عدسة صغيرة زي اللي العين
///   بتشوفها على الجهاز.
/// - الجنب التاني: النشاط (موجة الصوت وقت الكلام/السمع)، وفاضي وقت السكات.
class MiraCapsule extends StatelessWidget {
  const MiraCapsule({
    super.key,
    required this.active,
    this.onTap,
    this.cameraWidth = 0,
  });

  /// بتسمع أو بتفكر أو بتتكلم: بتظهر الموجة على جنب.
  final bool active;
  final VoidCallback? onTap;

  /// عرض النوتش بالبكسل (الجزء اللي بيتساب فاضي للكاميرا). صفر = مفيش نوتش
  /// مقروء، وساعتها بنرجع للتخطيط القديم المتوسط.
  final double cameraWidth;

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
          final w = constraints.maxWidth.isFinite && constraints.maxWidth > 0
              ? constraints.maxWidth
              : 0.0;
          final lens = h * 0.30;
          // ١ بكسل لكل ناحية للبوردر، والباقي بيتقسم على الجنبين.
          final inner = w - 2;
          final hasCamera = cameraWidth > 0 && inner > cameraWidth;
          final slot = hasCamera ? (inner - cameraWidth) / 2 : 0.0;
          // الأفاتار بياخد أكبر مقاس يقدر عليه من غير ما يلمس حدود الكبسولة.
          // أقل من ٤٨ بنستخدم مارك الراس لوحده (من غير اسم ميرا جنبه)،
          // وده اللي بيبان في كبسولة بارتفاع ٢٤dp.
          final markSize = hasCamera
              ? math.min(h * 0.62, slot * 0.72)
              : h * 0.60;
          return Container(
            decoration: BoxDecoration(
              color: Colors.black,
              borderRadius: BorderRadius.circular(h / 2),
              border: Border.all(color: Colors.white.withValues(alpha: 0.10)),
            ),
            clipBehavior: Clip.antiAlias,
            child: hasCamera
                ? Row(
                    children: [
                      // الجنب الأول: الأفاتار، في النص بالظبط جوه جنبه.
                      SizedBox(
                        width: slot,
                        child: Center(
                          child: BrandMarkAvatar(
                            size: markSize,
                            animate: false,
                          ),
                        ),
                      ),
                      // النص: مكان النوتش والكاميرا، فاضي إلا من العدسة.
                      SizedBox(
                        width: cameraWidth,
                        child: Center(
                          child: _Lens(size: lens),
                        ),
                      ),
                      // الجنب التاني: النشاط وقت الكلام، وفاضي وقت السكات.
                      SizedBox(
                        width: slot,
                        child: Center(
                          child: active
                              ? MiraPulse(height: h)
                              // وقت السكات: نقطة ساكنة خفيفة عشان الكبسولة
                              // متبانش مايلة على جنب واحد.
                              : Container(
                                  width: h * 0.14,
                                  height: h * 0.14,
                                  decoration: BoxDecoration(
                                    color: Colors.white.withValues(alpha: 0.12),
                                    shape: BoxShape.circle,
                                  ),
                                ),
                        ),
                      ),
                    ],
                  )
                : Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      BrandMarkAvatar(size: markSize, animate: false),
                      SizedBox(width: h * 0.30),
                      _Lens(size: lens),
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

/// العدسة اللي بتتقري في نص النوتش.
class _Lens extends StatelessWidget {
  const _Lens({required this.size});
  final double size;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: const Color(0xFF0B0D10),
        shape: BoxShape.circle,
        border: Border.all(color: Colors.white.withValues(alpha: 0.14)),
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
