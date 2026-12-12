import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:speech_to_text/speech_to_text.dart' as stt;

/// خانة "علامة الموقف": جملة قصيرة عن الوضع اللي حصلت فيه العملية.
/// اختيارية، وبتتكتب أو تتقال بالمايك — الاتنين بيروحوا لنفس الخانة.
class SituationMarkField extends StatefulWidget {
  final String? initial;
  final ValueChanged<String> onChanged;

  const SituationMarkField({super.key, this.initial, required this.onChanged});

  @override
  State<SituationMarkField> createState() => _SituationMarkFieldState();
}

class _SituationMarkFieldState extends State<SituationMarkField> {
  static const Color _blue = Color(0xFF007AFF);
  static const Color _red = Color(0xFFFF3B30);

  late final TextEditingController _ctrl =
      TextEditingController(text: widget.initial ?? '');
  final stt.SpeechToText _speech = stt.SpeechToText();
  bool _listening = false;
  bool _unavailable = false;

  @override
  void dispose() {
    _speech.stop();
    _ctrl.dispose();
    super.dispose();
  }

  Future<void> _toggleMic() async {
    if (_listening) {
      await _speech.stop();
      if (mounted) setState(() => _listening = false);
      return;
    }
    try {
      final ready = await _speech.initialize(
        onStatus: (status) {
          if (!mounted) return;
          if (status == 'done' || status == 'notListening') {
            setState(() => _listening = false);
          }
        },
        onError: (_) {
          if (mounted) setState(() => _listening = false);
        },
      );
      if (!ready) {
        if (mounted) setState(() => _unavailable = true);
        return;
      }
      if (!mounted) return;
      setState(() {
        _listening = true;
        _unavailable = false;
      });
      await _speech.listen(
        localeId: 'ar_EG',
        listenOptions: stt.SpeechListenOptions(partialResults: true),
        onResult: (result) {
          _ctrl.text = result.recognizedWords;
          widget.onChanged(_ctrl.text);
          if (result.finalResult && mounted) {
            setState(() => _listening = false);
          }
        },
      );
    } catch (_) {
      if (mounted) {
        setState(() {
          _listening = false;
          _unavailable = true;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 10, 8, 8),
      decoration: BoxDecoration(
        color: const Color(0xFFEAF3FF),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFB9D7FF)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(CupertinoIcons.location_solid, size: 13, color: _blue),
              const SizedBox(width: 5),
              const Text(
                'علامة الموقف',
                style: TextStyle(
                  fontFamily: 'Cairo',
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: _blue,
                ),
              ),
              const Spacer(),
              GestureDetector(
                onTap: _toggleMic,
                behavior: HitTestBehavior.opaque,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
                  decoration: BoxDecoration(
                    color: _listening ? _red : _blue,
                    borderRadius: BorderRadius.circular(9),
                  ),
                  child: Icon(
                    _listening ? CupertinoIcons.stop_fill : CupertinoIcons.mic_solid,
                    size: 13,
                    color: Colors.white,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 2),
          CupertinoTextField(
            controller: _ctrl,
            maxLength: 140,
            padding: const EdgeInsets.symmetric(vertical: 4),
            placeholder: 'قدام السوبر ماركت، مع أحمد',
            placeholderStyle: const TextStyle(
              fontFamily: 'Cairo',
              fontSize: 12,
              color: Color(0xFF9AA3AF),
            ),
            style: const TextStyle(
              fontFamily: 'Cairo',
              fontSize: 12.5,
              fontWeight: FontWeight.w600,
              color: Color(0xFF1A1D21),
            ),
            decoration: const BoxDecoration(color: Colors.transparent),
            onChanged: widget.onChanged,
          ),
          Text(
            _listening
                ? 'بسمعك… قول الوضع اللي حصلت فيه العملية'
                : (_unavailable
                    ? 'المايك مش متاح دلوقتي — اكتبها بإيدك'
                    : 'اختياري — اكتبها أو دوس المايك وقولها'),
            style: const TextStyle(fontFamily: 'Cairo', fontSize: 10.5, color: Color(0xFF6B7280)),
          ),
        ],
      ),
    );
  }
}
