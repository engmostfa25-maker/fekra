import 'dart:math' as math;

import 'package:flutter/material.dart';

/// شاشة الإطلاق المتحركة: الشعار الجديد نفسه اللي على أيقونة التطبيق، الشكل
/// كامل بالحبر الأبيض على الخلفية الكحلي، بيكبر ويثبت لحظة وبعدين الشاشة
/// كلها بتخفى.
///
/// كانت قبل كده مربع متدرج بلون بنفسجي وعينين — الشكل القديم. اتشال خلاص:
/// اللي بيظهر قبل التطبيق وفي أول ثانية منه بقى نفس العلامة اللي على الجهاز.
/// نفس المدة (٢ ثانية) والضغط بيعدّيها.
class SplashIntro extends StatefulWidget {
  final VoidCallback onDone;
  const SplashIntro({super.key, required this.onDone});

  static bool shown = false;

  @override
  State<SplashIntro> createState() => _SplashIntroState();
}

class _SplashIntroState extends State<SplashIntro> with SingleTickerProviderStateMixin {
  static const _total = Duration(milliseconds: 2000);
  late final AnimationController _c = AnimationController(vsync: this, duration: _total);
  bool _finished = false;

  @override
  void initState() {
    super.initState();
    _c.forward().whenComplete(_finish);
  }

  void _finish() {
    if (_finished) return;
    _finished = true;
    widget.onDone();
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  static double _seg(double t, double a, double b, [Curve curve = Curves.linear]) {
    if (t <= a) return 0;
    if (t >= b) return 1;
    return curve.transform((t - a) / (b - a));
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: _finish,
      child: AnimatedBuilder(
        animation: _c,
        builder: (context, _) {
          final t = _c.value;
          final fade = 1 - _seg(t, 0.86, 1.0, Curves.easeIn);
          final markIn = _seg(t, 0.0, 0.40, Curves.easeOutCubic);
          final scale = 0.84 + 0.16 * _seg(t, 0.0, 0.52, Curves.easeOutBack);
          // نبضة خفيفة ورا الشكل، مش جزء من الرسمة نفسها.
          final glow = markIn * (0.10 + 0.06 * math.sin(t * math.pi * 2).abs());

          return Opacity(
            opacity: fade.clamp(0.0, 1.0),
            child: Container(
              color: const Color(0xFF0F0D2E),
              child: Center(
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    Container(
                      width: 300,
                      height: 300,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: RadialGradient(colors: [
                          Colors.white.withValues(alpha: glow),
                          Colors.transparent,
                        ]),
                      ),
                    ),
                    Opacity(
                      opacity: markIn.clamp(0.0, 1.0),
                      child: Transform.scale(
                        scale: scale,
                        child: Image.asset(
                          'assets/brand/logo_white.png',
                          width: 190,
                          fit: BoxFit.contain,
                          filterQuality: FilterQuality.high,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}
