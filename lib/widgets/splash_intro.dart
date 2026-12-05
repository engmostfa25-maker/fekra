import 'dart:math' as math;

import 'package:flutter/material.dart';

/// Animated launch intro. The gradient tile flies in with perspective, the two
/// eyes pop in as separate pieces, blink, then the whole overlay fades out.
/// Total about 1.9 s. Tap to skip. Shown once per app launch.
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
          final tileIn = _seg(t, 0.0, 0.34, Curves.easeOutCubic);
          final tileScale = 0.55 + 0.45 * _seg(t, 0.0, 0.40, Curves.easeOutBack);
          final eyeL = _seg(t, 0.26, 0.48, Curves.elasticOut);
          final eyeR = _seg(t, 0.32, 0.54, Curves.elasticOut);
          final glare = _seg(t, 0.48, 0.74, Curves.easeInOut);
          final blinkT = _seg(t, 0.66, 0.74);
          final blink = 1 - 0.85 * math.sin(blinkT * math.pi);
          final settle = _seg(t, 0.0, 0.7, Curves.easeOut);
          // Slow idle tilt so the tile keeps feeling 3D after it lands.
          final tiltX = (1 - tileIn) * 0.9 + 0.05 * math.sin(t * math.pi * 2) * settle;
          final tiltY = -(1 - tileIn) * 1.1 + 0.08 * math.cos(t * math.pi * 2) * settle;
          const size = 148.0;

          return Opacity(
            opacity: fade,
            child: Container(
              decoration: const BoxDecoration(
                gradient: RadialGradient(
                  center: Alignment(0, -0.2),
                  radius: 1.1,
                  colors: [Color(0xFF2A2470), Color(0xFF0F0D2E)],
                ),
              ),
              child: Center(
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    // Soft glow behind the tile
                    Container(
                      width: size * 2.2,
                      height: size * 2.2,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: RadialGradient(colors: [
                          const Color(0xFF8B5CF6).withValues(alpha: 0.38 * tileIn),
                          Colors.transparent,
                        ]),
                      ),
                    ),
                    Opacity(
                      opacity: tileIn.clamp(0.0, 1.0),
                      child: Transform(
                        alignment: Alignment.center,
                        transform: Matrix4.identity()
                          ..setEntry(3, 2, 0.0012)
                          ..rotateX(tiltX)
                          ..rotateY(tiltY)
                          ..scale(tileScale),
                        child: SizedBox(
                          width: size,
                          height: size,
                          child: Stack(
                            clipBehavior: Clip.none,
                            children: [
                              Container(
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(size * 0.3),
                                  gradient: const LinearGradient(
                                    begin: Alignment.topLeft,
                                    end: Alignment.bottomRight,
                                    colors: [Color(0xFF4F46E5), Color(0xFF8B5CF6), Color(0xFF38BDF8)],
                                  ),
                                  boxShadow: [
                                    BoxShadow(
                                      color: const Color(0xFF6D5BF0).withValues(alpha: 0.55),
                                      blurRadius: 40,
                                      offset: const Offset(0, 22),
                                    ),
                                  ],
                                ),
                              ),
                              // Glare sweep
                              ClipRRect(
                                borderRadius: BorderRadius.circular(size * 0.3),
                                child: Transform.translate(
                                  offset: Offset((glare * 2 - 1) * size * 1.2, 0),
                                  child: Transform.rotate(
                                    angle: -0.5,
                                    child: Container(
                                      width: size * 0.28,
                                      height: size * 2,
                                      color: Colors.white.withValues(alpha: 0.22 * math.sin(glare * math.pi)),
                                    ),
                                  ),
                                ),
                              ),
                              // Eyes: separate pieces, lifted off the tile with their own shadow.
                              _eye(size, -1, eyeL, blink),
                              _eye(size, 1, eyeR, blink),
                            ],
                          ),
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

  Widget _eye(double size, int side, double p, double blink) {
    final w = size * 0.17;
    final h = size * 0.26;
    final lift = (1 - p.clamp(0.0, 1.0)) * -size * 0.5;
    return Positioned(
      left: size / 2 + side * size * 0.15 - w / 2,
      top: size / 2 - h / 2 + lift,
      child: Opacity(
        opacity: p.clamp(0.0, 1.0),
        child: Transform.scale(
          scale: p.clamp(0.0, 1.4),
          child: Container(
            width: w,
            height: h * blink,
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(w),
              boxShadow: [
                BoxShadow(color: Colors.black.withValues(alpha: 0.22), blurRadius: 10, offset: const Offset(0, 6)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
