/// شريط التسجيل: بيتحط مكان مربع الكتابة وقت التسجيل.
/// نقرة بدأت التسجيل، ومفيش حاجة بتتفضل مضغوطة: السلة بترمي، والبعت بيبعت،
/// والسحب على الجنب بيلغي.
import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import '../../ai_router/widgets/voice_text_capture_sheet.dart';

class VoiceRecordingBar extends StatefulWidget {
  const VoiceRecordingBar({
    super.key,
    required this.startedAt,
    required this.onDiscard,
    required this.onSend,
    required this.onCancel,
    this.caption = 'سامعك...',
    this.sendLabel,
    this.cancelDistance = 96,
    this.accent = const Color(0xFFDC2626),
    this.brand = const Color(0xFF2563EB),
    this.level,
    this.embedded = false,
  });

  /// وقت ما بدأ التسجيل، والعدّاد بيتحسب منه.
  final DateTime startedAt;
  final VoidCallback onDiscard;
  final VoidCallback onSend;
  final VoidCallback onCancel;
  final String caption;

  /// لو مش فاضي، بيظهر جوه زرار البعت بدل الأيقونة.
  final String? sendLabel;
  final double cancelDistance;
  final Color accent;
  final Color brand;

  /// مستوى المايك الحقيقي (‎-1 وهي مش بتسمع، ومن ٠ لـ١ وهي بتسمع). لما يتبعت،
  /// النص اللي في النص بيتحول لمؤشر بيتنفس مع الكلام بدل النقطة والكلام.
  final ValueListenable<double>? level;

  /// جوه الشريط العائم: من غير خلفية ولا حدود، عشان الحاوية تفضل هي هي.
  final bool embedded;

  @override
  State<VoiceRecordingBar> createState() => _VoiceRecordingBarState();
}

class _VoiceRecordingBarState extends State<VoiceRecordingBar> {
  Timer? _ticker;
  double _drag = 0;
  bool _finished = false;

  @override
  void initState() {
    super.initState();
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _ticker?.cancel();
    super.dispose();
  }

  String get _elapsed {
    var seconds = DateTime.now().difference(widget.startedAt).inSeconds;
    if (seconds < 0) seconds = 0;
    final m = (seconds ~/ 60).toString().padLeft(2, '0');
    final s = (seconds % 60).toString().padLeft(2, '0');
    return '$m:$s';
  }

  bool get _pastThreshold => _drag.abs() >= widget.cancelDistance;

  void _endDrag() {
    if (_finished) return;
    if (_pastThreshold) {
      _finished = true;
      widget.onCancel();
      return;
    }
    setState(() => _drag = 0);
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final pulling = _pastThreshold;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onHorizontalDragUpdate: (details) {
        if (_finished) return;
        setState(() => _drag += details.delta.dx);
      },
      onHorizontalDragEnd: (_) => _endDrag(),
      onHorizontalDragCancel: () {
        if (!_finished) setState(() => _drag = 0);
      },
      child: Container(
        padding: widget.embedded
            ? EdgeInsets.zero
            : const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        decoration: widget.embedded
            ? null
            : BoxDecoration(
                color: scheme.surface,
                border: Border(
                  top: BorderSide(
                      color: scheme.outlineVariant.withValues(alpha: 0.6)),
                ),
              ),
        child: Row(
          children: [
            Semantics(
              button: true,
              label: 'مسح التسجيل',
              child: GestureDetector(
                onTap: _finished ? null : widget.onDiscard,
                child: Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: pulling
                        ? widget.accent
                        : widget.accent.withValues(alpha: 0.07),
                    shape: BoxShape.circle,
                  ),
                  // الإلغاء إجراء تاني مش أساسي: أيقونة أصغر وأخفى من زر البعت.
                  child: Icon(
                    CupertinoIcons.xmark,
                    size: 15,
                    color: pulling
                        ? Colors.white
                        : widget.accent.withValues(alpha: 0.75),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Container(
                height: 44,
                padding: const EdgeInsets.symmetric(horizontal: 14),
                decoration: BoxDecoration(
                  color: widget.embedded
                      ? const Color(0xFFF2F2F5)
                      : scheme.surfaceContainerHighest.withValues(alpha: 0.7),
                  borderRadius: BorderRadius.circular(22),
                  border: Border.all(
                    color: pulling ? widget.accent : Colors.transparent,
                  ),
                ),
                child: Row(
                  children: [
                    // الزائد بيفتح شيت التسجيل السريع اللي في التطبيق.
                    Semantics(
                      button: true,
                      label: 'تسجيل سريع',
                      child: GestureDetector(
                        onTap: _finished ? null : () => VoiceTextCaptureSheet.show(context),
                        child: Padding(
                          padding: const EdgeInsetsDirectional.only(end: 8),
                          child: Icon(CupertinoIcons.plus,
                              size: 17,
                              color: widget.brand.withValues(alpha: 0.85)),
                        ),
                      ),
                    ),
                    if (widget.level != null)
                      _LevelBars(level: widget.level!, pulling: pulling)
                    else
                      Container(
                        width: 8,
                        height: 8,
                        decoration: BoxDecoration(
                          color: widget.accent,
                          shape: BoxShape.circle,
                        ),
                      ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        pulling
                            ? 'سيب عشان تلغي'
                            : (widget.level != null
                                ? 'اسألني...'
                                : widget.caption),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontFamily: 'Cairo',
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                          color: pulling
                              ? widget.accent
                              : (widget.embedded
                                  ? const Color(0xFF616875)
                                  : scheme.onSurfaceVariant),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      _elapsed,
                      style: TextStyle(
                        fontFamily: 'Cairo',
                        fontSize: 13,
                        fontWeight: FontWeight.w800,
                        fontFeatures: const [FontFeature.tabularFigures()],
                        color: scheme.onSurface,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(width: 10),
            Semantics(
              button: true,
              label: 'بعت التسجيل',
              child: GestureDetector(
                onTap: _finished ? null : widget.onSend,
                child: Container(
                  width: 44,
                  height: 44,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: LinearGradient(
                      colors: [widget.brand, widget.brand.withValues(alpha: 0.8)],
                    ),
                  ),
                  child: widget.sendLabel == null
                      ? const Icon(Icons.arrow_upward, size: 20, color: Colors.white)
                      : Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 6),
                          child: Text(
                            widget.sendLabel!,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontFamily: 'Cairo',
                              fontSize: 11.5,
                              fontWeight: FontWeight.w800,
                              color: Colors.white,
                            ),
                          ),
                        ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// مؤشر التنفس: خمس شرايين ارتفاعها بيتحرك مع مستوى المايك الحقيقي.
/// مفيش مؤقت ومفيش حركة وهمية: لو الصوت ساكت بيرجع لأقل ارتفاع (أرضية)
/// عشان يبان إنه شغال، ولو اتكلم بيكبر مع صوته.
class _LevelBars extends StatelessWidget {
  const _LevelBars({required this.level, required this.pulling});

  final ValueListenable<double> level;
  final bool pulling;

  /// كل شريط له وزن وأُس مختلفين، فالشكل بيتغير مش مجرد خمس أعمدة بتطول مع
  /// بعض. المدخل واحد (مستوى المايك) بس كل واحد بيقراه بشكل مختلف.
  static const _bars = <(double, double)>[
    (1.00, 0.55),
    (0.55, 1.10),
    (0.85, 0.80),
    (0.35, 1.40),
    (0.70, 0.90),
  ];

  static const double _maxHeight = 36; // قد جوه المربع (٤٤) بالسالب شوية

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<double>(
      valueListenable: level,
      builder: (context, raw, _) {
        final v = raw.isFinite && raw > 0 ? raw.clamp(0.0, 1.0) : 0.0;
        // على البيل الأبيض الشرايين بلون البراند؛ وقت السحب بتبقى حمرا.
        final color = pulling ? const Color(0xFFDC2626) : const Color(0xFF007AFF);
        return Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final (w, e) in _bars)
              AnimatedContainer(
                duration: const Duration(milliseconds: 110),
                curve: Curves.easeOut,
                width: 5,
                height: _heightFor(v, w, e),
                margin: const EdgeInsets.symmetric(horizontal: 2.5),
                decoration: BoxDecoration(
                  color: color,
                  borderRadius: BorderRadius.circular(3),
                ),
              ),
          ],
        );
      },
    );
  }

  /// أرضية صغيرة مختلفة لكل شريط وقت السكوت، ومدى كامل لحد ٣٦ لما الصوت
  /// يعلى. v هو مستوى المايك زي ما هو (٠..١) من غير أي ضغط تاني.
  static double _heightFor(double v, double w, double e) {
    final floor = 5 + 3 * w;
    return floor + (_maxHeight - floor) * math.pow(v, e) * w;
  }
}
