import 'package:flutter/cupertino.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../core/services/latency_probe.dart';
import 'voice_recording_bar.dart';

const _brandBlue = Color(0xFF007AFF);
const _brandIndigo = Color(0xFF5856D6);

/// شريط الكتابة في شات ميرا: مربع الكلام، وزر الإرسال، وزر المايك.
///
/// اتجاه الشريط في العربي: الكلام على اليمين، وزر الإرسال على الشمال جنب
/// المايك، والمسافة بينهم ثابتة. الشريط مفصول لوحده عشان يتشاف ويتصور
/// من غير ما الشاشة كلها تتشغل.
class CompanionComposer extends StatelessWidget {
  const CompanionComposer({
    Key? key,
    required this.controller,
    required this.busy,
    required this.ready,
    required this.isListening,
    this.micLevel,
    required this.recordStartedAt,
    required this.caption,
    required this.onSend,
    required this.onMicTap,
    required this.onStopAndSend,
    required this.onDiscard,
  }) : super(key: key);

  final TextEditingController controller;

  /// ميرا بتفكر أو بترد. الشريط بيفضل شغال عشان تقدر تتكلم فوقها.
  final bool busy;

  /// الإعداد خلص. قبل كده الشريط مقفول.
  final bool ready;

  final bool isListening;

  /// مستوى المايك الحقيقي من الشاشة (‎-1 وهي مش بتسمع، ٠..١ وهي بتسمع).
  /// بيغذي مؤشر التنفس جوه الشريط وقت السماع.
  final ValueListenable<double>? micLevel;
  final DateTime? recordStartedAt;
  final String? caption;
  final VoidCallback onSend;
  final VoidCallback onMicTap;
  final VoidCallback onStopAndSend;
  final VoidCallback onDiscard;


  static const double _buttonSize = 46;

  /// البيل العائم أبيض زي صفحة الشات، والفيلد جواه رمادي فاتح عشان ما يبقاش
  /// بقعة على أبيض. الظل ناعم: أسود ١٢٪ بـ blur ١٨ ولتحت ٦.
  static const Color _pillFill = Colors.white;
  /// ظل ناعم بيفصل البيل عن الأبيض، وقصير عشان ما يوصلش لحد آخر الشاشة
  /// ويدّي إحساس إنه بيسيح في الحافة.
  /// رمادي أغمق شوية من الافتراضي عشان الهينت والكابشن يعدّوا
  /// نسبة التباين (٤.٥:١) على المربع الفاتح #F2F2F5.
  static const Color _mutedOnLight = Color(0xFF616875);

  static const List<BoxShadow> _pillShadow = [
    BoxShadow(color: Color(0x14000000), blurRadius: 12, offset: Offset(0, 4)),
  ];

  /// الشكل الكامل على زرار المايك، من نفس الأصل اللي في الشات: ارتفاع ٢٤
  /// جوه دايرة ٤٦، في النص، بنفس المساحة اللي المايك كان واخدها.
  static const double _markSize = 24;

  /// زر اللايف قطر ٤٦ زي دايرة المايك بالظبط: هو مرايتها في الطرف التاني.
  static const double _liveSize = 46;
  static const double _gap = 10;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    if (isListening) {
      // نفس الحاوية العائمة بالظبط، اللي جواها بس اللي بيتغير: التسجيل بيقعد
      // جوه البيل بدل ما يستبدل الشريط كله، فالشكل ما بيتنطش.
      return Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            // توهج أزرق خفيف تحت الشريط على حافة الشاشة، بيظهر بس وقت السماع.
            Positioned(
              left: 6,
              right: 6,
              bottom: -10,
              height: 34,
              child: IgnorePointer(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(40),
                    gradient: const LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [Color(0x00007AFF), Color(0x3D007AFF)],
                    ),
                  ),
                ),
              ),
            ),
            Container(
          padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
          decoration: BoxDecoration(
            color: _pillFill,
            borderRadius: BorderRadius.circular(40),
            boxShadow: _pillShadow,
          ),
          // نفس ارتفاع صف الكتابة (٥٠) عشان البيل ما يتغيرش حجمه لما التسجيل
          // يبدأ، والقفلة بين الحالتين تبقى ناعمة.
          child: SizedBox(
            height: 50,
            child: VoiceRecordingBar(
            startedAt: recordStartedAt ?? DateTime.now(),
            onDiscard: onDiscard,
            onSend: onStopAndSend,
            onCancel: onDiscard,
            embedded: true,
            level: micLevel,
          ),
          ),
            ),
          ],
        ),
      );
    }
    // نفس أبعاد شريط التنقل العائم (FekraBottomNav في lib/widgets/fekra_shell.dart):
    // هامش ١٦ من الجناب و١٢ من تحت، راديوس ٤٠. اللون أبيض زي صفحة الشات
    // نفسها بدل الأسود، والظل بقى أنعم عشان يفصل عن الأبيض من غير ما يبقى تقيل.
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // سطر القياس ده بتاعنا إحنا، مش بتاع المستخدم. في الريليز الشرط ده
          // ثابت false فالسطر كله بيتشال من الـ build.
          if (LatencyProbe.readoutsEnabled)
            ValueListenableBuilder<String?>(
              valueListenable: LatencyProbe.lastLine,
              builder: (context, latencyLine, _) {
                if (latencyLine == null) return const SizedBox.shrink();
                return Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: GestureDetector(
                    onTap: () {
                      Clipboard.setData(ClipboardData(text: latencyLine));
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text('اتنسخ',
                              style: TextStyle(fontFamily: 'Cairo')),
                          duration: Duration(seconds: 1),
                        ),
                      );
                    },
                    child: Text(
                      latencyLine,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 10,
                        color: scheme.onSurfaceVariant,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                );
              },
            ),
          if (caption != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Text(caption!,
                  style: TextStyle(
                      fontSize: 11.5,
                      color: scheme.onSurfaceVariant,
                      fontWeight: FontWeight.w600)),
            ),
          Container(
            // ٦ فوق وتحت زي شريط التنقل، و٩ على الجنبين عشان دايرة المايك
            // (٤٦) تقعد جوه القوس بتاع الطرف من غير ما تتقص.
            padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
            decoration: BoxDecoration(
              color: _pillFill,
              borderRadius: BorderRadius.circular(40),
              boxShadow: _pillShadow,
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                _actionSlot(scheme),
                const SizedBox(width: _gap),
                Expanded(child: _field(scheme)),
                // في العربي آخر عنصر في الصف بيقعد أقصى الشمال: مراية دايرة
                // المايك في الطرف التاني، والكلام في النص بينهم.
                const SizedBox(width: 6),
                _liveButton(),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _field(ColorScheme scheme) {
    return ValueListenableBuilder<TextEditingValue>(
      valueListenable: controller,
      builder: (context, value, _) {
        final hasText = value.text.trim().isNotEmpty;
        return _textField(scheme, showMic: hasText);
      },
    );
  }

  Widget _textField(ColorScheme scheme, {required bool showMic}) {
    return TextField(
      controller: controller,
      minLines: 1,
      maxLines: 4,
      textInputAction: TextInputAction.send,
      inputFormatters: [LengthLimitingTextInputFormatter(800)],
      onSubmitted: (_) => onSend(),
      decoration: InputDecoration(
        hintText: 'اكتبلي هنا...',
        hintStyle: const TextStyle(
            fontFamily: 'Cairo', fontSize: 16, color: _mutedOnLight),
        filled: true,
        fillColor: const Color(0xFFF2F2F5),
        isDense: true,
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(24),
          borderSide: BorderSide.none,
        ),
        // في العربي الـ prefixIcon بيقعد على يمين المربع: المايك جنب زر
        // الإرسال، ومفيش أي حاجة على شمال المربع.
        prefixIcon: showMic
            ? IconButton(
                tooltip: 'اتكلم بدل الكتابة',
                onPressed: ready ? onMicTap : null,
                icon: Icon(CupertinoIcons.mic_fill,
                    size: 19, color: scheme.onSurfaceVariant),
              )
            : null,
      ),
    );
  }

  /// زر واحد بس في آخر الشريط (على الشمال في العربي، زي باقي تطبيقات
  /// الواتس): مايك لما المربع فاضي، وسهم إرسال لما يبقى فيه كلام. زرين
  /// أزرقين جنب بعض كان شكلهم غلط.
  Widget _actionSlot(ColorScheme scheme) {
    return ValueListenableBuilder<TextEditingValue>(
      valueListenable: controller,
      builder: (context, value, _) {
        final hasText = value.text.trim().isNotEmpty;
        if (!hasText) return _micButton();
        final canSend = ready && !busy;
        return Tooltip(
          message: busy ? 'ميرا بترد' : 'إرسال',
          child: SizedBox(
            width: _buttonSize,
            height: _buttonSize,
            child: Material(
              color: Colors.transparent,
              shape: const CircleBorder(),
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                onTap: canSend ? onSend : null,
                child: Ink(
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: LinearGradient(
                      colors: canSend
                          ? const [_brandBlue, _brandIndigo]
                          : [scheme.outlineVariant, scheme.outlineVariant],
                    ),
                  ),
                  child: Center(
                    child: busy
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(
                                strokeWidth: 2, color: Colors.white),
                          )
                        : const Icon(CupertinoIcons.arrow_up,
                            color: Colors.white, size: 20),
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  /// زر اللايف في أول الشريط، قصاد زر المايك: دايرة بنفس قطره بلون أزرق
  /// فاتح وعلامة موجة. بيفتح نفس وضع السماع من غير ما يخرج من الشات.
  Widget _liveButton() {
    return Tooltip(
      message: 'اتكلم لايف',
      child: SizedBox(
        width: _liveSize,
        height: _liveSize,
        child: Material(
          color: const Color(0xFFEAF1FF),
          shape: const CircleBorder(),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: ready ? onMicTap : null,
            child: const Center(
              child: CustomPaint(
                size: Size(15, 14),
                painter: _LiveMarkPainter(),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _micButton() {
    return Tooltip(
      message: 'اتكلم مع ميرا',
      child: SizedBox(
        width: _buttonSize,
        height: _buttonSize,
        child: Material(
          color: Colors.transparent,
          shape: const CircleBorder(),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: ready ? onMicTap : null,
            child: Ink(
              decoration: const BoxDecoration(
                shape: BoxShape.circle,
                gradient: LinearGradient(colors: [_brandBlue, _brandIndigo]),
              ),
              child: Center(
                child: Image.asset(
                  'assets/brand/logo_white.png',
                  height: _markSize,
                  filterQuality: FilterQuality.high,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// علامة اللايف: خمس شرايين بأطوال مختلفة في وسط دايرة صغيرة.
class _LiveMarkPainter extends CustomPainter {
  const _LiveMarkPainter();

  static const List<double> _heights = [0.42, 0.72, 1.0, 0.66, 0.36];
  static const double _barWidth = 2.4;
  static const double _gap = 2.1;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = _brandBlue;
    final total = _heights.length * _barWidth + (_heights.length - 1) * _gap;
    var x = (size.width - total) / 2;
    for (final h in _heights) {
      final barHeight = size.height * h;
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(x, (size.height - barHeight) / 2, _barWidth, barHeight),
          const Radius.circular(_barWidth / 2),
        ),
        paint,
      );
      x += _barWidth + _gap;
    }
  }

  @override
  bool shouldRepaint(_LiveMarkPainter oldDelegate) => false;
}
