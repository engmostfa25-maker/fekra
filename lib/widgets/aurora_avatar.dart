import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

/// The seven emotional states of the Fekra companion avatar.
enum AvatarState { idle, listening, thinking, speaking, happy, error, angry }

/// Gradient palette per state: [deep, mid, glow].
const Map<AvatarState, List<Color>> kAuroraPalettes = {
  AvatarState.idle: [Color(0xFF4F46E5), Color(0xFF8B5CF6), Color(0xFF38BDF8)],
  AvatarState.listening: [
    Color(0xFF0EA5E9),
    Color(0xFF22D3EE),
    Color(0xFF34D399)
  ],
  AvatarState.thinking: [
    Color(0xFF6D28D9),
    Color(0xFFC026D3),
    Color(0xFF818CF8)
  ],
  AvatarState.speaking: [
    Color(0xFF2563EB),
    Color(0xFF06B6D4),
    Color(0xFFA78BFA)
  ],
  AvatarState.happy: [Color(0xFFF59E0B), Color(0xFFF472B6), Color(0xFFFDE68A)],
  AvatarState.error: [Color(0xFF475569), Color(0xFF64748B), Color(0xFFF59E0B)],
  AvatarState.angry: [Color(0xFFB91C1C), Color(0xFFF97316), Color(0xFFFB7185)],
};

/// "Aurora Round" avatar: a soft living orb with an aurora gradient whose
/// palette shifts per [state]. No cap. Pass [animate] false for static renders.
class AuroraAvatar extends StatefulWidget {
  final AvatarState state;
  final double size;
  final bool animate;

  /// Optional live signal 0..1 (voice loudness). Negative means "none": the
  /// avatar then uses its built-in idle animation for the current state.
  final ValueListenable<double>? level;
  const AuroraAvatar(
      {super.key,
      this.state = AvatarState.idle,
      this.size = 120,
      this.animate = true,
      this.level});

  @override
  State<AuroraAvatar> createState() => _AuroraAvatarState();
}

class _AuroraAvatarState extends State<AuroraAvatar>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c =
      AnimationController(vsync: this, duration: const Duration(seconds: 6));

  @override
  void initState() {
    super.initState();
    if (widget.animate) _c.repeat();
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<List<Color>>(
      tween: _PaletteTween(end: kAuroraPalettes[widget.state]!),
      duration: const Duration(milliseconds: 500),
      builder: (context, colors, _) => AnimatedBuilder(
        animation:
            widget.level == null ? _c : Listenable.merge([_c, widget.level!]),
        builder: (context, _) => CustomPaint(
          size: Size.square(widget.size),
          painter: AuroraAvatarPainter(
            state: widget.state,
            colors: colors,
            t: _c.value,
            level: widget.level?.value ?? -1,
          ),
        ),
      ),
    );
  }
}

class _PaletteTween extends Tween<List<Color>> {
  _PaletteTween({required List<Color> end}) : super(begin: end, end: end);
  @override
  List<Color> lerp(double t) =>
      [for (var i = 0; i < 3; i++) Color.lerp(begin![i], end![i], t)!];
}

class AuroraAvatarPainter extends CustomPainter {
  final AvatarState state;
  final List<Color> colors;
  final double t; // 0..1 loop
  final double level; // 0..1 live loudness, negative when unavailable
  AuroraAvatarPainter(
      {required this.state,
      required this.colors,
      required this.t,
      this.level = -1});

  @override
  void paint(Canvas canvas, Size size) {
    final r = size.width / 2;
    final c = Offset(r, r);
    final phase = t * 2 * math.pi;
    final live = level >= 0 &&
        (state == AvatarState.speaking || state == AvatarState.listening);
    final pulse = switch (state) {
      AvatarState.listening => live
          ? 1 + 0.02 * math.sin(phase * 3) + 0.08 * level
          : 1 + 0.05 * math.sin(phase * 3),
      AvatarState.speaking => live
          ? 1 + 0.015 * math.sin(phase * 5) + 0.07 * level
          : 1 + 0.04 * math.sin(phase * 5),
      AvatarState.angry => 1 + 0.025 * math.sin(phase * 8),
      _ => 1 + 0.02 * math.sin(phase),
    };
    final orbR = r * 0.72 * pulse;

    // Outer glow
    canvas.drawCircle(
      c,
      orbR * 1.25,
      Paint()
        ..shader = RadialGradient(colors: [
          colors[2].withValues(alpha: 0.45),
          colors[2].withValues(alpha: 0)
        ]).createShader(Rect.fromCircle(center: c, radius: orbR * 1.25)),
    );

    // Orb body
    final body = Rect.fromCircle(center: c, radius: orbR);
    canvas.save();
    canvas.clipPath(Path()..addOval(body));
    canvas.drawRect(
      body,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment(-1 + 0.4 * math.cos(phase), -1),
          end: Alignment(1, 1 - 0.4 * math.sin(phase)),
          colors: [colors[0], colors[1]],
        ).createShader(body),
    );
    // Aurora ribbons: drifting soft blobs
    for (var i = 0; i < 3; i++) {
      final a = phase + i * 2.1;
      final p = c +
          Offset(math.cos(a) * orbR * 0.45, math.sin(a * 0.8) * orbR * 0.45);
      canvas.drawCircle(
        p,
        orbR * 0.6,
        Paint()
          ..shader = RadialGradient(colors: [
            (i == 1 ? colors[2] : colors[1]).withValues(alpha: 0.65),
            Colors.transparent,
          ]).createShader(Rect.fromCircle(center: p, radius: orbR * 0.6)),
      );
    }
    // Top highlight
    final hl = c + Offset(-orbR * 0.35, -orbR * 0.45);
    canvas.drawCircle(
      hl,
      orbR * 0.5,
      Paint()
        ..shader = RadialGradient(colors: [
          Colors.white.withValues(alpha: 0.5),
          Colors.white.withValues(alpha: 0)
        ]).createShader(Rect.fromCircle(center: hl, radius: orbR * 0.5)),
    );
    canvas.restore();

    _paintFace(canvas, c, orbR, phase);
  }

  void _paintFace(Canvas canvas, Offset c, double orbR, double phase) {
    final white = Paint()..color = Colors.white;
    final stroke = Paint()
      ..color = Colors.white
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = orbR * 0.07;
    final eyeDx = orbR * 0.32;
    final eyeY = c.dy - orbR * 0.08;
    final blink = (t % 1.0) > 0.94 ? 0.15 : 1.0;
    final eyeW = orbR * 0.12;
    final eyeH = orbR * 0.17 * blink;

    void ovalEyes({double h = 1, double w = 1, double dy = 0}) {
      for (final s in [-1, 1]) {
        canvas.drawOval(
          Rect.fromCenter(
              center: Offset(c.dx + s * eyeDx, eyeY + dy),
              width: eyeW * 2 * w,
              height: eyeH * 2 * h),
          white,
        );
      }
    }

    switch (state) {
      case AvatarState.idle:
        ovalEyes();
        canvas.drawArc(
            Rect.fromCenter(
                center: Offset(c.dx, c.dy + orbR * 0.28),
                width: orbR * 0.3,
                height: orbR * 0.14),
            0.2,
            math.pi - 0.4,
            false,
            stroke);
        break;
      case AvatarState.listening:
        ovalEyes(h: 1.2, w: 1.1);
        canvas.drawCircle(Offset(c.dx, c.dy + orbR * 0.32), orbR * 0.05, white);
        break;
      case AvatarState.thinking:
        // eyes looking up-right, wavy mouth
        for (final s in [-1, 1]) {
          canvas.drawOval(
            Rect.fromCenter(
                center:
                    Offset(c.dx + s * eyeDx + orbR * 0.05, eyeY - orbR * 0.05),
                width: eyeW * 2,
                height: eyeH * 1.7),
            white,
          );
        }
        final path = Path()..moveTo(c.dx - orbR * 0.14, c.dy + orbR * 0.3);
        path.quadraticBezierTo(
            c.dx - orbR * 0.07, c.dy + orbR * 0.25, c.dx, c.dy + orbR * 0.3);
        path.quadraticBezierTo(c.dx + orbR * 0.07, c.dy + orbR * 0.35,
            c.dx + orbR * 0.14, c.dy + orbR * 0.3);
        canvas.drawPath(path, stroke);
        break;
      case AvatarState.speaking:
        ovalEyes();
        final open = level >= 0
            ? level.clamp(0.0, 1.0)
            : 0.5 + 0.5 * math.sin(phase * 6).abs();
        canvas.drawOval(
          Rect.fromCenter(
              center: Offset(c.dx, c.dy + orbR * 0.3),
              width: orbR * 0.26,
              height: orbR * (0.06 + 0.14 * open)),
          white,
        );
        break;
      case AvatarState.happy:
        // closed smiling eyes (arcs) + big smile
        for (final s in [-1, 1]) {
          canvas.drawArc(
              Rect.fromCenter(
                  center: Offset(c.dx + s * eyeDx, eyeY + orbR * 0.04),
                  width: eyeW * 2.4,
                  height: eyeH * 2),
              math.pi,
              math.pi,
              false,
              stroke);
        }
        canvas.drawArc(
            Rect.fromCenter(
                center: Offset(c.dx, c.dy + orbR * 0.22),
                width: orbR * 0.5,
                height: orbR * 0.3),
            0.1,
            math.pi - 0.2,
            false,
            stroke);
        break;
      case AvatarState.error:
        // dizzy X eyes, flat mouth
        for (final s in [-1, 1]) {
          final e = Offset(c.dx + s * eyeDx, eyeY);
          final d = orbR * 0.1;
          canvas.drawLine(e + Offset(-d, -d), e + Offset(d, d), stroke);
          canvas.drawLine(e + Offset(-d, d), e + Offset(d, -d), stroke);
        }
        canvas.drawLine(Offset(c.dx - orbR * 0.12, c.dy + orbR * 0.32),
            Offset(c.dx + orbR * 0.12, c.dy + orbR * 0.32), stroke);
        break;
      case AvatarState.angry:
        ovalEyes(h: 0.7);
        for (final s in [-1, 1]) {
          final x = c.dx + s * eyeDx;
          canvas.drawLine(
            Offset(x - s * orbR * 0.18, eyeY - orbR * 0.16),
            Offset(x + s * orbR * 0.14, eyeY - orbR * 0.32),
            stroke,
          );
        }
        canvas.drawArc(
            Rect.fromCenter(
                center: Offset(c.dx, c.dy + orbR * 0.42),
                width: orbR * 0.36,
                height: orbR * 0.2),
            math.pi + 0.3,
            math.pi - 0.6,
            false,
            stroke);
        break;
    }
  }

  @override
  bool shouldRepaint(covariant AuroraAvatarPainter old) =>
      old.state != state ||
      old.t != t ||
      old.colors != colors ||
      old.level != level;
}
