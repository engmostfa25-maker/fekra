import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../core/services/startup_probe.dart';

/// شاشة الإطلاق المتحركة: الشعار الجديد نفسه اللي على أيقونة التطبيق، الشكل
/// كامل بالحبر الأبيض على الخلفية الكحلي، بيعمل إشارة بإيده مرة واحدة وبعدين
/// الشاشة كلها بتخفى.
///
/// كانت قبل كده مربع متدرج بلون بنفسجي وعينين — الشكل القديم. اتشال خلاص:
/// اللي بيظهر قبل التطبيق وفي أول ثانية منه بقى نفس العلامة اللي على الجهاز.
/// نفس المدة (٢ ثانية) والضغط بيعدّيها.
///
/// الحركة ستة فريمات جاهزة من الرسمة نفسها: الوقفة، وبعدين الإيد بتطلع،
/// وبعدين ترجع لنفس الوقفة. بتتشغل مرة واحدة بس وبتقف على آخر فريم (الوقفة)
/// لحد ما الشاشة تخفى، فالتسليم للتطبيق زي ما كان بالظبط.
class SplashIntro extends StatefulWidget {
  final VoidCallback onDone;
  const SplashIntro({super.key, required this.onDone});

  static bool shown = false;

  /// للاختبارات: الفريم اللي بيتعرض عند اللحظة دي، وعدد الفريمات، ومدة الحركة.
  @visibleForTesting
  static int frameAtForTest(double elapsedMs) => _SplashIntroState.frameAt(elapsedMs);
  @visibleForTesting
  static int get frameCountForTest => _SplashIntroState._frameMs.length;
  @visibleForTesting
  static int get totalRunMsForTest =>
      _SplashIntroState._frameMs.fold(0, (a, b) => a + b);

  @override
  State<SplashIntro> createState() => _SplashIntroState();
}

class _SplashIntroState extends State<SplashIntro> with SingleTickerProviderStateMixin {
  static const _total = Duration(milliseconds: 2000);

  /// مدة كل فريم بالميلي ثانية. الفريم التاني بيقف ٢٠٠ مللي عشان طلعة الإيد
  /// متبقاش نطة، والباقي ١٤٠. المجموع ٩٠٠ مللي، وبعدها الشكل بيثبت على
  /// آخر فريم لحد آخر الشاشة.
  static const _frameMs = <int>[140, 200, 140, 140, 140, 140];

  /// ارتفاع الشكل على الشاشة. الرسمة نفسها ارتفاعها ٥٨١ من ٦١٤، فالارتفاع ده
  /// بيخلي الحبر على الشاشة ١٨٦ زي الشكل القديم بالظبط — مفيش فرق حجم بين
  /// سبلاش النظام وأول شاشة.
  static const _figureHeight = 197.0;

  static String frameAsset(int index) => 'assets/brand/wave_${index + 1}.png';

  late final AnimationController _c = AnimationController(vsync: this, duration: _total);
  bool _finished = false;
  bool _precached = false;

  @override
  void initState() {
    super.initState();
    _c.forward().whenComplete(_finish);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_precached) return;
    _precached = true;
    // بنحمّل الفريمات الستة قبل ما الحركة تبدأ عشان مفيش فريم يظهر متأخر.
    for (var i = 0; i < _frameMs.length; i++) {
      precacheImage(AssetImage(frameAsset(i)), context);
    }
  }

  void _finish() {
    if (_finished) return;
    _finished = true;
    StartupProbe.introDone();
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

  /// رقم الفريم اللي بيتعرض عند اللحظة دي بالميلي ثانية.
  static int frameAt(double elapsedMs) {
    var acc = 0;
    for (var i = 0; i < _frameMs.length; i++) {
      acc += _frameMs[i];
      if (elapsedMs < acc) return i;
    }
    return _frameMs.length - 1;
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
          final frame = frameAt(t * _total.inMilliseconds);
          // نبضة خفيفة ورا الشكل، مش جزء من الرسمة نفسها.
          final glow = _seg(t, 0.0, 0.12, Curves.easeOut) *
              (0.10 + 0.06 * math.sin(t * math.pi * 2).abs());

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
                    Image.asset(
                      frameAsset(frame),
                      height: _figureHeight,
                      fit: BoxFit.contain,
                      filterQuality: FilterQuality.high,
                      gaplessPlayback: true,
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
