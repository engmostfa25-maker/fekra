import 'dart:async';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_callkit_incoming/flutter_callkit_incoming.dart';
import '../services/voice_call_reminder_service.dart';

class InCallScreen extends StatefulWidget {
  final String eventId;
  final String title;
  final String? category;
  final String? instructorOrPlace;

  const InCallScreen({
    Key? key,
    required this.eventId,
    required this.title,
    this.category,
    this.instructorOrPlace,
  }) : super(key: key);

  static Future<void> show(
    BuildContext context, {
    required String eventId,
    required String title,
    String? category,
    String? instructorOrPlace,
  }) {
    return Navigator.of(context, rootNavigator: true).push(
      PageRouteBuilder(
        opaque: false,
        barrierDismissible: false,
        pageBuilder: (context, _, __) => InCallScreen(
          eventId: eventId,
          title: title,
          category: category,
          instructorOrPlace: instructorOrPlace,
        ),
      ),
    );
  }

  @override
  State<InCallScreen> createState() => _InCallScreenState();
}

class _InCallScreenState extends State<InCallScreen> with SingleTickerProviderStateMixin {
  late Timer _timer;
  int _secondsElapsed = 0;
  bool _isSpeaking = true;
  late AnimationController _pulseController;

  @override
  void initState() {
    super.initState();
    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1400),
    )..repeat(reverse: true);

    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (mounted) {
        setState(() {
          _secondsElapsed++;
        });
      }
    });

    // Listen to TTS speaking status from service
    VoiceCallReminderService.isSpeakingNotifier.addListener(_onSpeakingChanged);
    _isSpeaking = VoiceCallReminderService.isSpeakingNotifier.value;

    // Trigger the Arabic TTS announcement
    VoiceCallReminderService.speakEventAnnouncement(
      title: widget.title,
      instructorOrPlace: widget.instructorOrPlace,
    );
  }

  void _onSpeakingChanged() {
    if (mounted) {
      setState(() {
        _isSpeaking = VoiceCallReminderService.isSpeakingNotifier.value;
      });
    }
  }

  @override
  void dispose() {
    _timer.cancel();
    _pulseController.dispose();
    VoiceCallReminderService.isSpeakingNotifier.removeListener(_onSpeakingChanged);
    super.dispose();
  }

  String _formatTimer(int seconds) {
    final m = (seconds ~/ 60).toString().padLeft(2, '0');
    final s = (seconds % 60).toString().padLeft(2, '0');
    return '$m:$s';
  }

  String _getCategoryArabic(String? cat) {
    switch (cat) {
      case 'class_lesson':
        return 'حصة / درس تعليمي';
      case 'study_session':
        return 'جلسة مذاكرة ومراجعة';
      case 'appointment':
        return 'موعد هام / كشف طبي';
      case 'career_skill':
        return 'تطوير مهارة ومهنة';
      default:
        return 'تذكير موعد مجدول';
    }
  }

  Future<void> _endCall() async {
    await VoiceCallReminderService.stopTts();
    try {
      await FlutterCallkitIncoming.endAllCalls();
    } catch (_) {}
    if (mounted && Navigator.canPop(context)) {
      Navigator.pop(context);
    }
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      child: Scaffold(
        backgroundColor: const Color(0xFF090A10),
        body: SafeArea(
          child: Column(
            children: [
              const SizedBox(height: 24),
              // Header Tag
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
                decoration: BoxDecoration(
                  color: Colors.white.withOpacity(0.08),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: Colors.white.withOpacity(0.12)),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 8,
                      height: 8,
                      decoration: const BoxDecoration(
                        color: Color(0xFF10B981),
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 8),
                    const Text(
                      'تذكير صوتي نشط • فكرة',
                      style: TextStyle(
                        color: Colors.white70,
                        fontSize: 13,
                        fontWeight: FontWeight.w500,
                        fontFamily: 'Cairo',
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 30),

              // Caller / Reminder Title
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 24),
                child: Text(
                  widget.title,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 26,
                    fontWeight: FontWeight.w700,
                    fontFamily: 'Cairo',
                    height: 1.3,
                  ),
                ),
              ),

              const SizedBox(height: 8),

              // Category Badge & Place
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    _getCategoryArabic(widget.category),
                    style: const TextStyle(
                      color: Color(0xFF60A5FA),
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                      fontFamily: 'Cairo',
                    ),
                  ),
                  if (widget.instructorOrPlace != null && widget.instructorOrPlace!.isNotEmpty) ...[
                    const Text(' • ', style: TextStyle(color: Colors.white38)),
                    Text(
                      widget.instructorOrPlace!,
                      style: const TextStyle(
                        color: Colors.white70,
                        fontSize: 14,
                        fontFamily: 'Cairo',
                      ),
                    ),
                  ],
                ],
              ),

              const SizedBox(height: 12),

              // Timer
              Text(
                _formatTimer(_secondsElapsed),
                style: const TextStyle(
                  color: Colors.white54,
                  fontSize: 18,
                  fontWeight: FontWeight.w400,
                  letterSpacing: 2,
                ),
              ),

              const Spacer(),

              // Pulsing Center Waves & Avatar
              AnimatedBuilder(
                animation: _pulseController,
                builder: (context, child) {
                  final scale = 1.0 + (_pulseController.value * 0.12);
                  return Stack(
                    alignment: Alignment.center,
                    children: [
                      // Outer Pulse Ring
                      Container(
                        width: 170 * scale,
                        height: 170 * scale,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: const Color(0xFF007AFF).withOpacity(0.08 * (1.0 - _pulseController.value)),
                        ),
                      ),
                      // Middle Pulse Ring
                      Container(
                        width: 140 * scale,
                        height: 140 * scale,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: const Color(0xFF10B981).withOpacity(0.12 * (1.0 - _pulseController.value)),
                        ),
                      ),
                      // Central Glowing Circle
                      Container(
                        width: 110,
                        height: 110,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          gradient: const LinearGradient(
                            colors: [Color(0xFF007AFF), Color(0xFF10B981)],
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: const Color(0xFF10B981).withOpacity(0.35),
                              blurRadius: 30,
                              spreadRadius: 4,
                            ),
                          ],
                        ),
                        child: const Icon(
                          CupertinoIcons.phone_fill,
                          color: Colors.white,
                          size: 48,
                        ),
                      ),
                    ],
                  );
                },
              ),

              const SizedBox(height: 24),

              // Live Speaking Indicator / Sound Waves
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                decoration: BoxDecoration(
                  color: Colors.white.withOpacity(0.06),
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      _isSpeaking ? CupertinoIcons.waveform : CupertinoIcons.speaker_2_fill,
                      color: _isSpeaking ? const Color(0xFF10B981) : Colors.white60,
                      size: 20,
                    ),
                    const SizedBox(width: 8),
                    Text(
                      _isSpeaking ? 'المساعد ينطق التذكير بالعربية...' : 'اكتمل التنبيه الصوتي',
                      style: TextStyle(
                        color: _isSpeaking ? const Color(0xFF10B981) : Colors.white70,
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        fontFamily: 'Cairo',
                      ),
                    ),
                  ],
                ),
              ),

              const Spacer(),

              // Action Buttons Row (Replay & Complete)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 36),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                  children: [
                    // Replay Voice
                    InkWell(
                      onTap: () {
                        VoiceCallReminderService.speakEventAnnouncement(
                          title: widget.title,
                          instructorOrPlace: widget.instructorOrPlace,
                        );
                      },
                      borderRadius: BorderRadius.circular(30),
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
                        decoration: BoxDecoration(
                          color: Colors.white.withOpacity(0.1),
                          borderRadius: BorderRadius.circular(24),
                        ),
                        child: const Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(CupertinoIcons.arrow_counterclockwise, color: Colors.white, size: 18),
                            SizedBox(width: 8),
                            Text(
                              'إعادة النطق',
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                                fontFamily: 'Cairo',
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),

                    // Snooze 10m
                    InkWell(
                      onTap: () {
                        VoiceCallReminderService.snoozeReminder(widget.eventId, widget.title);
                        _endCall();
                      },
                      borderRadius: BorderRadius.circular(30),
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
                        decoration: BoxDecoration(
                          color: Colors.white.withOpacity(0.1),
                          borderRadius: BorderRadius.circular(24),
                        ),
                        child: const Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(CupertinoIcons.clock, color: Color(0xFFFF9500), size: 18),
                            SizedBox(width: 8),
                            Text(
                              'تأجيل 10 د',
                              style: TextStyle(
                                color: Color(0xFFFF9500),
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                                fontFamily: 'Cairo',
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 36),

              // End Call Red Button
              GestureDetector(
                onTap: _endCall,
                child: Container(
                  width: 72,
                  height: 72,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: const Color(0xFFFF3B30),
                    boxShadow: [
                      BoxShadow(
                        color: const Color(0xFFFF3B30).withOpacity(0.4),
                        blurRadius: 20,
                        spreadRadius: 2,
                      ),
                    ],
                  ),
                  child: const Icon(
                    CupertinoIcons.phone_down_fill,
                    color: Colors.white,
                    size: 34,
                  ),
                ),
              ),

              const SizedBox(height: 12),
              const Text(
                'إنهاء المكالمة',
                style: TextStyle(
                  color: Colors.white60,
                  fontSize: 13,
                  fontWeight: FontWeight.w500,
                  fontFamily: 'Cairo',
                ),
              ),

              const SizedBox(height: 28),
            ],
          ),
        ),
      ),
    );
  }
}
