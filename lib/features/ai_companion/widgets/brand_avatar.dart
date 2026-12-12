import 'package:flutter/material.dart';

/// شعار التطبيق زي ما بيظهر في الشات: الرسمة بتاعته بحبر أبيض على تدرّج
/// التطبيق. مكوّن لوحده عشان الصور والتستات تشوف نفس اللي المستخدم بيشوفه.
class BrandAvatar extends StatelessWidget {
  const BrandAvatar({super.key, this.size = 28});

  /// تحت 48dp الشكل الكامل بيبقى خطوطه أرفع من البكسل، فبنستخدم قصة الرأس.
  /// من 48dp وطالع الشكل الكامل بيبان، فبنرجّعه.
  static const double headCropBelow = 48;

  final double size;

  static const Color brandBlue = Color(0xFF007AFF);
  static const Color brandIndigo = Color(0xFF5856D6);

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [brandBlue, brandIndigo],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(size * 0.32),
      ),
      child: Padding(
        // تحت ٤٨dp الحلقة لوحدها، وبنكبره شوية عشان تبقى حوالي ٧٠٪ من المربع
        // وتتقري على ٢٨dp بدل ما تبقى صغيرة في النص.
        padding: EdgeInsets.all(size * (size < headCropBelow ? 0.11 : 0.14)),
        child: Image.asset(
          size < headCropBelow
              ? 'assets/brand/logo_head_white.png'
              : 'assets/brand/logo_white.png',
          fit: BoxFit.contain,
        ),
      ),
    );
  }
}
