import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:shared_preferences/shared_preferences.dart';

import '../core/services/startup_probe.dart';

/// شاشة الإطلاق: علامته هو، بتتحرك بحبره هو.
///
/// الحبر محفوظ كمضلّعات مأخوذة من فريماته (assets/brand/intro_paths.json):
/// كل حد هو حد الحبر اللي نزل منه، مش خط مرسوم في نص الرسمة. عشان كده التاي
/// المشطّف والكولار المصمت وكومة اللوب بتاعت الراس فضلوا زي ما هما.
///
/// المدة كلها ١٠ ثواني، وبتتشغّل مرة واحدة بعد التسطيب. بعد كده النسخة القصيرة
/// (شدّ اللوب وتستقر) بنفس ميزانية الشاشة القديمة تقريبًا. الشاشة فوق التطبيق
/// في Stack، فمفيش حاجة في التطبيق بتستناها: اللمس بيعديها من أول فريم.
class SplashIntro extends StatefulWidget {
  final VoidCallback onDone;
  const SplashIntro({super.key, required this.onDone});

  static bool shown = false;

  /// مرة واحدة بعد التسطيب: المفتاح بيتكتب أول ما النسخة الطويلة تخلص.
  static const fullPlayedKey = 'intro_full_played_v1';

  /// مدة النسخة الطويلة من الكليب.
  static const longMs = 10000;

  /// النسخة القصيرة: من شدّ اللوب لحد ما الشكل يستقر.
  static const shortStartMs = 7900;
  static const shortMs = 1900;

  /// هل النسخة الطويلة اتشغلت قبل كده على الجهاز ده؟ بتتقرأ مرة واحدة قبل
  /// runApp (primeIntroPlayedFlag) وبتتكتب أول ما النسخة الطويلة تخلص.
  static bool fullPlayed = false;

  @visibleForTesting
  static int runMsFor({required bool full}) => full ? longMs : shortMs;

  @visibleForTesting
  static int clipMsAt(double t, {required bool full}) =>
      full ? (t * longMs).round() : (shortStartMs + t * shortMs).round();

  /// ضربة الكرافة: بتبدأ عند ٤.٤ ثانية، أقصاها عند ٤.٦، وترجع صفر عند ٥.٨.
  @visibleForTesting
  static double tiePull(double ms) {
    if (ms < 4400 || ms > 5800) return 0;
    if (ms <= 4600) return _easeOut((ms - 4400) / 200);
    if (ms <= 5000) return 1;
    return 1 - _easeOut((ms - 5000) / 800);
  }

  static double _easeOut(double x) => 1 - math.pow(1 - x, 3).toDouble();

  @override
  State<SplashIntro> createState() => _SplashIntroState();
}

/// فريم من حبره، مقسوم مسارين: الجسم والتاي. التاي لوحده عشان ضربة الكرافة
/// تتحرّك عليه بترانسفورم على الكانفس بدل ما نعيد حساب كل نقطة كل فريم.
class InkFrame {
  final int atMs;
  final Path body;
  final Path tie;
  InkFrame({required this.atMs, required this.body, required this.tie});

  factory InkFrame.fromJson(Map<String, dynamic> json, Rect tieRect) {
    final body = Path();
    final tie = Path();
    // كل مضلّع ومعاه صندوقه ومساحته. التقسيم لجسم/تاي لازم يحافظ على
    // العلاقة بين الحد الخارجي وثقبه: لو الحد راح لمسار والثقب راح للتاني،
    // nonZero مش بيلغي بعضهم والثقب بيتقفل — وده اللي كان بيعمل بقعة بيضا
    // مكان الراس والدراع.
    final items = <_Poly>[];
    for (final raw in (json['polys'] as List? ?? const [])) {
      if (raw is! List) continue;
      final pts = <double>[];
      for (final v in raw) {
        if (v is num) pts.add(v.toDouble());
      }
      if (pts.length < 6) continue;
      items.add(_Poly(pts));
    }
    final order = List<int>.generate(items.length, (i) => i)
      ..sort((a, b) => items[b].area.compareTo(items[a].area));
    final target = List<Path?>.filled(items.length, null);
    for (final i in order) {
      final p = items[i];
      var assigned = false;
      for (final j in order) {
        if (j == i) continue;
        if (items[j].area <= p.area) continue;
        if (items[j].box.contains(p.box.topLeft) &&
            items[j].box.contains(p.box.bottomRight)) {
          final t = target[j];
          if (t != null) {
            target[i] = t;
            assigned = true;
            break;
          }
        }
      }
      if (!assigned) {
        target[i] = tieRect.contains(p.centroid) ? tie : body;
      }
      p.writeTo(target[i]!);
    }
    return InkFrame(
      atMs: (((json['t'] as num?) ?? 0) * 1000).round(),
      body: body,
      tie: tie,
    );
  }
}

/// مضلّع واحد من الحبر: صندوقه ومساحته ومركزه، وبيكتب نفسه على مسار.
class _Poly {
  _Poly(this.pts)
      : area = _areaOf(pts),
        box = _boxOf(pts),
        centroid = _centroidOf(pts);

  final List<double> pts;
  final double area;
  final Rect box;
  final Offset centroid;

  static double _areaOf(List<double> p) {
    var s = 0.0;
    for (var i = 0; i + 3 < p.length; i += 2) {
      s += p[i] * p[i + 3] - p[i + 2] * p[i + 1];
    }
    return s.abs() / 2;
  }

  static Rect _boxOf(List<double> p) {
    var minX = p[0], maxX = p[0], minY = p[1], maxY = p[1];
    for (var i = 0; i + 1 < p.length; i += 2) {
      if (p[i] < minX) minX = p[i];
      if (p[i] > maxX) maxX = p[i];
      if (p[i + 1] < minY) minY = p[i + 1];
      if (p[i + 1] > maxY) maxY = p[i + 1];
    }
    return Rect.fromLTRB(minX, minY, maxX, maxY);
  }

  static Offset _centroidOf(List<double> p) {
    var sx = 0.0, sy = 0.0, n = 0;
    for (var i = 0; i + 1 < p.length; i += 2) {
      sx += p[i];
      sy += p[i + 1];
      n++;
    }
    return n == 0 ? Offset.zero : Offset(sx / n, sy / n);
  }

  void writeTo(Path path) {
    path.moveTo(pts[0], pts[1]);
    for (var k = 2; k + 1 < pts.length; k += 2) {
      path.lineTo(pts[k], pts[k + 1]);
    }
    path.close();
  }
}

class _SplashIntroState extends State<SplashIntro> with SingleTickerProviderStateMixin {
  static const _navy = Color(0xFF0F0D2E);

  /// التاي: صندوقه في مساحة الكليب (٧٢٠×١٢٨٠). ضربة الكرافة بتتحرك على
  /// الحبر ده نفسه، مش بترسم حبر جديد.
  static const tieRect = Rect.fromLTRB(300, 300, 420, 600);

  late final AnimationController _c;
  List<InkFrame> _frames = const [];
  bool _full = false;
  bool _finished = false;
  bool _ready = false;

  @override
  void initState() {
    super.initState();
    _full = !SplashIntro.fullPlayed;
    _c = AnimationController(
      vsync: this,
      duration: Duration(milliseconds: SplashIntro.runMsFor(full: _full)),
    )..addStatusListener((s) {
        if (s == AnimationStatus.completed) _finish();
      });
    _load();
  }

  Future<void> _load() async {
    try {
      final raw = await rootBundle.loadString('assets/brand/intro_paths.json');
      final data = jsonDecode(raw) as Map<String, dynamic>;
      final frames = <InkFrame>[];
      for (final f in (data['frames'] as List? ?? const [])) {
        if (f is Map) {
          frames.add(InkFrame.fromJson(Map<String, dynamic>.from(f), tieRect));
        }
      }
      frames.sort((a, b) => a.atMs.compareTo(b.atMs));
      if (!mounted) return;
      setState(() {
        _frames = frames;
        _ready = true;
      });
      _c.forward();
    } catch (e) {
      debugPrint('Intro ink failed to load: $e');
      // مش هنعلّق التطبيق عشان أنيميشن.
      _finish();
    }
  }

  void _finish() {
    if (_finished) return;
    _finished = true;
    if (_full && !SplashIntro.fullPlayed) {
      SplashIntro.fullPlayed = true;
      unawaited(markIntroFullPlayed());
    }
    StartupProbe.introDone();
    widget.onDone();
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  /// لمّا التطبيق يبقى جاهز: الشاشة تختفي بسرعة بدل ما تستنى آخر الكليب.
  Future<void> fadeOutAndFinish() async {
    if (_finished) return;
    await _c.animateTo(1.0, duration: const Duration(milliseconds: 220));
  }

  static double _seg(double t, double a, double b) {
    if (t <= a) return 0;
    if (t >= b) return 1;
    return (t - a) / (b - a);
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
          final ms = SplashIntro.clipMsAt(t, full: _full);
          final fade = 1 - _seg(t, _full ? 0.94 : 0.88, 1.0);
          final appear = _seg(t, 0.0, _full ? 0.06 : 0.10);
          return Opacity(
            opacity: (fade * (0.35 + 0.65 * appear)).clamp(0.0, 1.0),
            child: ColoredBox(
              color: _navy,
              child: _ready
                  ? CustomPaint(
                      painter: InkPainter(
                        frames: _frames,
                        atMs: ms.toDouble(),
                        tiePull: SplashIntro.tiePull(ms.toDouble()),
                        tieRect: tieRect,
                      ),
                      child: const SizedBox.expand(),
                    )
                  : const SizedBox.expand(),
            ),
          );
        },
      ),
    );
  }
}

/// بيرسم حبره عند اللحظة المطلوبة: الفريمين اللي حواليها بتلاشي قصير (٩٠ مللي)،
/// وضربة الكرافة على مسار التاي.
class InkPainter extends CustomPainter {
  InkPainter({
    required this.frames,
    required this.atMs,
    required this.tiePull,
    required this.tieRect,
  });

  final List<InkFrame> frames;
  final double atMs;
  final double tiePull;
  final Rect tieRect;

  /// ٩٠ مللي = فريمين على ٢٤. أطول من كده بيتقرأ شبح رمادي في نص الحركة.
  static const _blendMs = 60.0;

  @override
  void paint(Canvas canvas, Size size) {
    if (frames.isEmpty) return;
    // Full-bleed: الكليب ٧٢٠×١٢٨٠ والشاشة أطول، فبنملأ الشاشة بالطول والباقي
    // بيتقص من الجناب. حبره أصلاً بيطلع بره فريمه من الجناب، فالقص ده مش
    // بيشيل حاجة من الرسمة.
    final scale = math.max(size.width / 720.0, size.height / 1280.0);
    final dx = (size.width - 720.0 * scale) / 2;
    final dy = (size.height - 1280.0 * scale) / 2;
    canvas.save();
    canvas.translate(dx, dy);
    canvas.scale(scale);

    var i = 0;
    while (i < frames.length - 1 && frames[i + 1].atMs <= atMs) {
      i++;
    }
    final a = frames[i];
    final b = i < frames.length - 1 ? frames[i + 1] : null;
    if (b == null) {
      _draw(canvas, a, 1.0);
    } else {
      final blend = ((atMs - (b.atMs - _blendMs)) / _blendMs).clamp(0.0, 1.0);
      if (blend <= 0.001) {
        _draw(canvas, a, 1.0);
      } else {
        _draw(canvas, a, 1 - blend);
        _draw(canvas, b, blend);
      }
    }
    canvas.restore();
  }

  void _draw(Canvas canvas, InkFrame frame, double alpha) {
    if (alpha <= 0.01) return;
    final paint = Paint()
      ..color = Colors.white.withValues(alpha: alpha)
      ..style = PaintingStyle.fill
      ..isAntiAlias = true;
    canvas.drawPath(frame.body, paint);
    if (tiePull <= 0.001) {
      canvas.drawPath(frame.tie, paint);
    } else {
      // الشدّ: التاي بيهبط ٤ بكسل في مساحة الكليب وبيتعدّل ناحية نصّه ١٦٪.
      final cx = tieRect.center.dx;
      canvas.save();
      canvas.translate(0, 4.0 * tiePull);
      canvas.translate(cx, 0);
      canvas.scale(1 - 0.16 * tiePull, 1);
      canvas.translate(-cx, 0);
      canvas.drawPath(frame.tie, paint);
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(covariant InkPainter old) =>
      old.atMs != atMs || old.tiePull != tiePull || old.frames != frames;
}

/// بتتنده من main قبل runApp: بتقرأ علم "النسخة الطويلة اتشغلت".
Future<void> primeIntroPlayedFlag() async {
  try {
    final p = await SharedPreferences.getInstance();
    SplashIntro.fullPlayed = p.getBool(SplashIntro.fullPlayedKey) ?? false;
  } catch (_) {}
}

/// بتتنده لما النسخة الطويلة تخلص.
Future<void> markIntroFullPlayed() async {
  try {
    final p = await SharedPreferences.getInstance();
    await p.setBool(SplashIntro.fullPlayedKey, true);
  } catch (_) {}
}
