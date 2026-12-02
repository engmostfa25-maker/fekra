import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

class _Icon extends CustomPainter {
  final bool maskable;
  _Icon(this.maskable);
  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final rect = Offset.zero & size;
    canvas.drawRect(rect, Paint()..shader = const LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color(0xFF4F46E5), Color(0xFF8B5CF6), Color(0xFF38BDF8)]).createShader(rect));
    for (final o in [Alignment(0.7, -0.8), Alignment(-0.8, 0.9)]) {
      final c = Offset((o.x + 1) / 2 * w, (o.y + 1) / 2 * w);
      canvas.drawCircle(c, w * 0.45, Paint()..shader = RadialGradient(colors: [Colors.white.withValues(alpha: 0.22), Colors.transparent]).createShader(Rect.fromCircle(center: c, radius: w * 0.45)));
    }
    final scale = maskable ? 0.8 : 1.0;
    final dx = w * 0.15 * scale;
    final eyeW = w * 0.085 * scale, eyeH = w * 0.13 * scale;
    for (final s in [-1, 1]) {
      canvas.drawOval(Rect.fromCenter(center: Offset(w / 2 + s * w * 0.15 * scale, w * 0.5), width: eyeW * 2, height: eyeH * 2), Paint()..color = Colors.white);
    }
  }
  @override
  bool shouldRepaint(_) => false;
}

void main() {
  for (final m in [false, true]) {
    testWidgets('icon $m', (tester) async {
      tester.view.physicalSize = const Size(1024, 1024);
      tester.view.devicePixelRatio = 1;
      await tester.pumpWidget(Directionality(
        textDirection: TextDirection.ltr,
        child: RepaintBoundary(key: const Key('i'), child: CustomPaint(size: const Size(1024, 1024), painter: _Icon(m))),
      ));
      await expectLater(find.byKey(const Key('i')), matchesGoldenFile(m ? 'icon_maskable.png' : 'icon.png'));
    });
  }
}
