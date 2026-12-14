import '../../../core/utils/transcript_append.dart';
import '../save_summary.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:path_provider/path_provider.dart';
import 'package:record/record.dart';
import 'package:speech_to_text/speech_to_text.dart' as stt;
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../../core/utils/platform_audio_reader.dart';
import '../../../database/app_database.dart';
import '../../../models/fekra_models.dart';
import '../../../providers/fekra_provider.dart';
import '../../muslim/providers/muslim_provider.dart';
import '../../voice_call/services/voice_call_reminder_service.dart';
import '../../people/person_ledger.dart';
import '../models/parsed_command_models.dart';
import '../services/command_execution_router.dart';
import '../services/utterance_classifier.dart';
import '../services/confirmation_gate.dart';
import 'confirmation_bottom_sheet.dart';
import '../../skills/widgets/skill_setup_wizard_sheet.dart';
import '../../../main.dart';
import '../../ai_companion/widgets/voice_recording_bar.dart';

class VoiceTextCaptureSheet extends ConsumerStatefulWidget {
  final String? initialText;

  /// Parse on-device only (no server/model call). Used by the scripted layer.
  final bool localOnly;

  /// الشاشة اتفتحت بكلام جه من المساعد: بنقول للمستخدم ده صريح.
  final bool proposal;
  const VoiceTextCaptureSheet({
    Key? key,
    this.initialText,
    this.localOnly = false,
    this.proposal = false,
  }) : super(key: key);

  /// [proposal] يعني الشاشة اتفتحت بكلام جه من المساعد، مش من المستخدم:
  /// بنقول ده صريح فوق، والحفظ لسه محتاج دوسة تأكيد.
  static Future<void> show(
    BuildContext context, {
    String? initialText,
    bool localOnly = false,
    bool proposal = false,
  }) {
    return showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => VoiceTextCaptureSheet(
        initialText: initialText,
        localOnly: localOnly,
        proposal: proposal,
      ),
    );
  }

  @override
  ConsumerState<VoiceTextCaptureSheet> createState() =>
      _VoiceTextCaptureSheetState();
}

class _VoiceTextCaptureSheetState extends ConsumerState<VoiceTextCaptureSheet>
    with SingleTickerProviderStateMixin {
  static const MethodChannel _micChannel =
      MethodChannel('com.fekra.app/mic_permission');

  late final AudioRecorder _audioRecorder;
  final stt.SpeechToText _speechToText = stt.SpeechToText();
  final TextEditingController _textCtrl = TextEditingController();

  bool _isSpeechInitialized = false;
  Future<bool>? _initSpeechFuture;
  bool _isListening = false;

  /// المحرك بياخد جزء من الثانية بعد ما نطلب التشغيل قبل ما يسمع فعلاً.
  /// أول كلمة كانت بتضيع في الفترة دي، فبنقول للمستخدم يستنى لحد ما نعلّم
  /// إن المايك بقى شغال بدل ما يتكلم في الهوا.
  bool _engineReady = false;
  DateTime? _recordStartedAt;
  bool _isLoading = false;
  bool _isProcessing = false;
  bool _isStoppingForResult = false;
  bool _needsSettingsPermission = false;
  String? _lastSttError;
  String _statusMessage =
      'اضغط على الميكروفون للتحدث بالصوت، أو اسأل هي فكرة...';
  ParsedCommandResponse? _activeReply;

  late AnimationController _pulseController;

  static const List<String> _samplePrompts = [
    'هي فكرة هو أنا النهاردة عندي إيه؟',
    'صرفت كام النهاردة؟',
    'مين ليه فلوس عندي؟',
    'عندي درس فيزياء بكرة بعد العصر وعليا 500 لمحمد',
    'مذاكرة رياضيات النهاردة بعد العشاء وسددت 200',
    'عايز أتعلم Flutter ساعة كل يوم بعد العشاء',
  ];

  @override
  void initState() {
    super.initState();
    if (widget.initialText != null) _textCtrl.text = widget.initialText!;
    _audioRecorder = AudioRecorder();
    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1100),
    )..repeat(reverse: true);

    _preInitIfAlreadyGranted();
  }

  Future<void> _preInitIfAlreadyGranted() async {
    try {
      if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
        final status =
            await _micChannel.invokeMethod<String>('checkMicPermission');
        if (status == 'granted') {
          await _initSpeechRecognizer();
        }
      } else {
        final hasPerm = await _speechToText.hasPermission;
        if (hasPerm) {
          await _initSpeechRecognizer();
        }
      }
    } catch (_) {}
  }

  @override
  void dispose() {
    VoiceCallReminderService.stopAssistantReply();
    try {
      _speechToText.stop();
    } catch (_) {}
    _audioRecorder.dispose();
    _pulseController.dispose();
    _textCtrl.dispose();
    super.dispose();
  }

  Future<bool> _ensureMicPermission() async {
    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
      try {
        final res =
            await _micChannel.invokeMethod<String>('requestMicPermission');
        if (res == 'granted') {
          if (mounted && _needsSettingsPermission) {
            setState(() => _needsSettingsPermission = false);
          }
          return true;
        }
        if (res == 'permanently_denied') {
          if (mounted) {
            setState(() {
              _isListening = false;
              _needsSettingsPermission = true;
              _statusMessage =
                  '⚠️ إذن الميكروفون مرفوض. اضغط تفعيل إذن الميكروفون بالأسفل للسماح للتطبيق بسماعك.';
            });
          }
          return false;
        }
        if (res == 'pending') {
          return false;
        }
        if (mounted) {
          setState(() {
            _isListening = false;
            _statusMessage =
                '⚠️ يرجى السماح للتطبيق بإذن الميكروفون عند ظهوره ليتمكن من سماعك.';
          });
        }
        return false;
      } catch (e) {
        debugPrint('Native mic permission channel error: $e');
      }
    }

    // Web / iOS / Fallback
    try {
      final hasPerm = await _audioRecorder.hasPermission();
      if (!hasPerm && mounted) {
        setState(() {
          _isListening = false;
          _statusMessage =
              '⚠️ يرجى السماح للمتصفح أو التطبيق بإذن الميكروفون للتعرف على صوتك.';
        });
      }
      return hasPerm;
    } catch (_) {
      return false;
    }
  }

  Future<void> _openAppMicSettings() async {
    try {
      await _micChannel.invokeMethod('openAppSettings');
    } catch (_) {}
  }

  void _handleSttStatus(String status) {
    debugPrint('STT status: $status');
    if (!mounted) return;
    if (status == 'listening' && _isListening && !_engineReady) {
      setState(() {
        _engineReady = true;
        if (_textCtrl.text.trim().isEmpty) {
          _statusMessage = 'اتفضل اتكلم';
        }
      });
      HapticFeedback.selectionClick();
      return;
    }
    if ((status == 'notListening' || status == 'done') && _engineReady) {
      setState(() => _engineReady = false);
    }
    if ((status == 'notListening' || status == 'done') &&
        mounted &&
        _isListening &&
        !_isProcessing) {
      if (_textCtrl.text.trim().isNotEmpty) {
        _stopListeningAndProcess();
      }
    }
  }

  void _handleSttError(dynamic err) {
    final errorMsg = err.errorMsg?.toString() ?? '';
    final isPermanent = err.permanent == true;
    debugPrint('STT error: $errorMsg permanent: $isPermanent');
    _lastSttError = errorMsg;

    if (mounted && _isListening && !_isProcessing) {
      if (_textCtrl.text.trim().isNotEmpty) {
        _stopListeningAndProcess();
      } else if (isPermanent) {
        String msg = 'تعذر التعرف على الصوت. اضغط مجدداً أو اكتب أمرك بالأسفل';
        if (errorMsg.contains('permission')) {
          _needsSettingsPermission = true;
          msg =
              '⚠️ التطبيق لا يملك إذن الميكروفون. فعّل الإذن من الزر بالأسفل.';
        } else if (errorMsg.contains('network')) {
          msg = '⚠️ التعرف الصوتي يحتاج اتصالاً بالإنترنت على جهازك.';
        } else if (errorMsg.contains('language')) {
          msg =
              '⚠️ حزمة اللغة العربية غير مفعلة في خدمة Google الصوتية بجهازك.';
        }
        setState(() {
          _isListening = false;
          _pulseController.stop();
          _statusMessage = msg;
        });
      }
    }
  }

  Future<bool> _initSpeechRecognizer() {
    if (_isSpeechInitialized) return Future.value(true);
    if (_initSpeechFuture != null) return _initSpeechFuture!;

    _initSpeechFuture = _performSpeechInit();
    return _initSpeechFuture!;
  }

  Future<bool> _performSpeechInit() async {
    try {
      var available = await _speechToText.initialize(
        options: [
          stt.SpeechToText.androidNoBluetooth,
          stt.SpeechToText.androidAlwaysUseStop,
        ],
        onStatus: _handleSttStatus,
        onError: _handleSttError,
      );

      // Some Android ROMs require explicit RecognitionService intent lookup if default returns false
      if (!available &&
          !kIsWeb &&
          defaultTargetPlatform == TargetPlatform.android) {
        available = await _speechToText.initialize(
          options: [
            stt.SpeechToText.androidNoBluetooth,
            stt.SpeechToText.androidIntentLookup,
            stt.SpeechToText.androidAlwaysUseStop,
          ],
          onStatus: _handleSttStatus,
          onError: _handleSttError,
        );
      }

      if (mounted) {
        setState(() {
          _isSpeechInitialized = available;
        });
      }
      if (!available) _initSpeechFuture = null;
      return available;
    } catch (e) {
      debugPrint('Speech init exception: $e');
      _initSpeechFuture = null;
      if (mounted) {
        setState(() => _isSpeechInitialized = false);
      }
      return false;
    }
  }

  Future<void> _toggleListening() async {
    if (_isListening) {
      await _stopListeningAndProcess();
    } else {
      await _startListening();
    }
  }

  Future<void> _startListening() async {
    _textCtrl.clear();
    _lastSttError = null;

    // 1. Explicitly verify & request runtime Microphone permission first
    final hasPerm = await _ensureMicPermission();
    if (!hasPerm) return;
    if (ref.read(fekraProvider).settings.voiceHaptic) {
      HapticFeedback.lightImpact();
    }

    if (!mounted) return;
    setState(() {
      _isListening = true;
      _engineReady = false;
      _recordStartedAt = DateTime.now();
      _statusMessage = 'بجهّز المايك... استنى ثانية';
    });
    _pulseController.repeat(reverse: true);

    // 2. Initialize & start SpeechToText (Live dictation)
    if (!_isSpeechInitialized) {
      await _initSpeechRecognizer();
    }

    if (_isSpeechInitialized) {
      try {
        String? selectedLocale;
        try {
          final locales = await _speechToText.locales();
          for (final l in locales) {
            final id = l.localeId.toLowerCase();
            if (id == 'ar-eg' || id == 'ar_eg') {
              selectedLocale = l.localeId;
              break;
            }
          }
          if (selectedLocale == null) {
            for (final l in locales) {
              if (l.localeId.toLowerCase().startsWith('ar')) {
                selectedLocale = l.localeId;
                break;
              }
            }
          }
        } catch (_) {}

        await _speechToText.listen(
          localeId: selectedLocale ?? 'ar-EG',
          listenFor: const Duration(seconds: 60),
          pauseFor: const Duration(seconds: 5),
          partialResults: true,
          cancelOnError: false,
          listenMode: stt.ListenMode.dictation,
          onResult: (result) {
            if (!mounted) return;
            // Always accept recognized words while listening OR waiting for stop() finalResult
            if (_isListening || _isStoppingForResult) {
              if (result.recognizedWords.isNotEmpty) {
                setState(() {
                  // إضافة مش استبدال: الجزء الجديد من نفس الجملة مايمسحش اللي قبله.
                  _textCtrl.text =
                      appendTranscript(_textCtrl.text, result.recognizedWords);
                  _textCtrl.selection =
                      TextSelection.collapsed(offset: _textCtrl.text.length);
                  _statusMessage =
                      'سمعت: ${result.recognizedWords} (اضغط للإنهاء)';
                });
              }

              if (result.finalResult &&
                  result.recognizedWords.trim().isNotEmpty &&
                  !_isProcessing) {
                _stopListeningAndProcess();
              }
            }
          },
        );
        // Live speech recognition active: return immediately to prevent hardware mic collision
        return;
      } catch (e) {
        debugPrint('STT listen failed: $e');
      }
    }

    // 3. Audio recording fallback (only if SpeechToText is unavailable on this device)
    try {
      if (kIsWeb) {
        const config = RecordConfig(
          encoder: AudioEncoder.opus,
          sampleRate: 16000,
          numChannels: 1,
        );
        await _audioRecorder.start(config, path: '');
      } else {
        final tempDir = await getTemporaryDirectory();
        final path =
            '${tempDir.path}/fekra_voice_${DateTime.now().millisecondsSinceEpoch}.m4a';
        const config = RecordConfig(
          encoder: AudioEncoder.aacLc,
          sampleRate: 16000,
          numChannels: 1,
        );
        await _audioRecorder.start(config, path: path);
      }
      if (mounted) {
        setState(() {
          _statusMessage =
              '🎙️ جاري تسجيل الصوت... تحدث واضغط على الميكروفون عند الانتهاء';
        });
      }
    } catch (e) {
      debugPrint('Audio recording backup warning: $e');
      if (mounted) {
        setState(() {
          _isListening = false;
          _pulseController.stop();
          _statusMessage =
              'تعذر تشغيل الميكروفون. يرجى كتابة الأمر يدوياً بالأسفل';
        });
      }
    }
  }

  /// السلة: يرمي التسجيل من غير تحليل ومن غير ما يتبعت.
  Future<void> _discardRecording() async {
    _recordStartedAt = null;
    _isStoppingForResult = true;
    _pulseController.stop();
    _pulseController.reset();
    if (mounted) {
      setState(() {
        _isListening = false;
        _textCtrl.clear();
        _statusMessage = '';
      });
    }
    try {
      if (_speechToText.isListening) {
        await _speechToText.stop();
      }
    } catch (_) {}
    _isStoppingForResult = false;
  }

  Future<void> _stopListeningAndProcess() async {
    _engineReady = false;
    if (_isProcessing) return;
    _isProcessing = true;
    _isStoppingForResult = true;
    if (ref.read(fekraProvider).settings.voiceHaptic) {
      HapticFeedback.selectionClick();
    }

    _pulseController.stop();
    _pulseController.reset();

    if (mounted) {
      setState(() {
        _isListening = false;
      });
    }

    try {
      if (_speechToText.isListening) {
        await _speechToText.stop();
      }
    } catch (_) {}

    // Give Android SpeechRecognizer up to 600ms to deliver finalResult after stop()
    if (_textCtrl.text.trim().isEmpty) {
      for (var i = 0; i < 6; i++) {
        await Future.delayed(const Duration(milliseconds: 100));
        if (!mounted || _textCtrl.text.trim().isNotEmpty) break;
      }
    }
    _isStoppingForResult = false;

    Uint8List? recordedAudioBytes;
    try {
      if (await _audioRecorder.isRecording()) {
        final path = await _audioRecorder.stop();
        if (path != null && path.isNotEmpty) {
          recordedAudioBytes = await readAudioBytesFromPath(path);
        }
      }
    } catch (_) {}

    final spokenText = _textCtrl.text.trim();
    if (spokenText.isNotEmpty) {
      await _processWithRouter(text: spokenText);
    } else if (recordedAudioBytes != null && recordedAudioBytes.isNotEmpty) {
      await _processWithRouter(audioBytes: recordedAudioBytes);
    } else {
      _isProcessing = false;
      if (mounted) {
        setState(() {
          _statusMessage = _lastSttError != null &&
                  _lastSttError!.contains('permission')
              ? '⚠️ التطبيق لا يملك إذن الميكروفون. فعّل الإذن من الزر بالأسفل.'
              : 'لم يتم التقاط صوت واضح. تحدث مجدداً أو اختر أحد الأمثلة السريعة بالأسفل';
        });
      }
    }
  }

  Future<void> _processText() async {
    if (_isProcessing || _isLoading) return;
    final text = _textCtrl.text.trim();
    if (text.isEmpty) return;

    _isProcessing = true;
    if (mounted) {
      setState(() {
        _isLoading = true;
        _statusMessage =
            'جاري تحليل النص واستخراج النوايا بالذكاء الاصطناعي...';
      });
    }

    await _processWithRouter(text: text);
  }

  Future<void> _processWithRouter({Uint8List? audioBytes, String? text}) async {
    if (mounted) {
      setState(() {
        _isLoading = true;
        _activeReply = null;
        _statusMessage = 'جاري المعالجة والاستخراج الذكي...';
      });
    }

    try {
      final db = ref.read(appDatabaseProvider);
      final router = CommandExecutionRouter(
        supabase: Supabase.instance.client,
        db: db,
      );

      final appState = ref.read(fekraProvider);
      final knownPeople = appState.people.map((p) => p.name).toList();
      final categories = appState.settings.categories;

      final muslimSettings = ref.read(muslimSettingsProvider);
      Map<String, String>? prayerTimes;
      if (muslimSettings.isEnabled) {
        final todayPrayers = ref.read(todayPrayersProvider);
        prayerTimes = todayPrayers.toContextMap();
      }

      // Capture notifier BEFORE Navigator.pop() disposes this widget & ref
      final fekraNotifier = ref.read(fekraProvider.notifier);

      final parsedResponse = await router.parseInput(
        audioBytes: audioBytes,
        text: text,
        knownPeople: knownPeople,
        categories: categories,
        prayerTimes: prayerTimes,
        appState: appState,
        localOnly: widget.localOnly,
      );

      if (!mounted) return;
      setState(() => _isLoading = false);

      // Handle conversational query/briefing response directly in the sheet
      if (parsedResponse.isQuerySummary ||
          (parsedResponse.hasReply && !parsedResponse.hasAnyItems)) {
        _isProcessing = false;
        final replyText = parsedResponse.replyMessage?.trim().isNotEmpty == true
            ? parsedResponse.replyMessage!.trim()
            : 'معندكش بيانات مسجلة حالياً في النطاق ده.';

        setState(() {
          _activeReply = parsedResponse.copyWith(replyMessage: replyText);
          _statusMessage = 'تمت الإجابة من بياناتك المحلية بدقة';
        });

        if (appState.settings.voiceReplyTtsEnabled) {
          VoiceCallReminderService.speakAssistantReply(replyText);
        }
        return;
      }

      // Check if nothing was extracted
      if (!parsedResponse.hasAnyItems &&
          parsedResponse.skillPlanRequest == null) {
        _isProcessing = false;
        // مصروف من غير مبلغ: بنسأل عن المبلغ زي مسار الدين، بدل ما نقول "مفيش
        // حاجة" ونسد الطريق على المستخدم وهو قال اللي عنده.
        setState(() {
          _statusMessage = missingPieceQuestion(text ?? '');
        });
        return;
      }

      final rootContext = rootNavigatorKey.currentContext ?? context;

      // Close this capture modal
      Navigator.of(context).pop();

      // Route directly to Skill Roadmap Wizard if requested
      if (parsedResponse.intentType == 'skill_plan_request' ||
          parsedResponse.skillPlanRequest != null) {
        final req = parsedResponse.skillPlanRequest;
        await SkillSetupWizardSheet.show(
          rootContext,
          initialSkillTitle: req?.skillTitle,
          initialDailyMinutes: req?.dailyMinutes,
          initialLevel: req?.currentLevel,
          initialAnchor: req?.preferredAnchor,
        );
        return;
      }

      // Open Confirmation Bottom Sheet for review & edits
      await CategorizedConfirmationSheet.show(
        rootContext,
        response: parsedResponse,
        onConfirm: (finalResponse) async {
          try {
            final receipt = await router.executeTransaction(
              response: finalResponse,
              confirmation: ConfirmationGate.issue(finalResponse),
            );

            // Reflect immediately in Riverpod fekraProvider without using disposed ref
            final added = _syncToFekraNotifier(fekraNotifier, finalResponse,
                receipt: receipt);

            final scContext = rootNavigatorKey.currentContext ?? rootContext;
            if (scContext.mounted) {
              ScaffoldMessenger.of(scContext).showSnackBar(
                SnackBar(
                  content: Text(
                    buildSaveSummary(finalResponse),
                    style: const TextStyle(fontFamily: 'Cairo'),
                  ),
                  backgroundColor: const Color(0xFF10B981),
                  duration: const Duration(seconds: 6),
                  action: SnackBarAction(
                    label: 'تراجع (Undo)',
                    textColor: Colors.white,
                    onPressed: () async {
                      await router.undoExecution(receipt);
                      // والمحلي كمان: السطور اللي اتكتبت في حالة التطبيق
                      // بتتشال، وإلا العملية تفضل في المحفظة وفي الإجمالي.
                      fekraNotifier.removeRows(
                        transactionIds: added.txIds,
                        eventIds: added.eventIds,
                      );
                      if (scContext.mounted) {
                        ScaffoldMessenger.of(scContext).showSnackBar(
                          const SnackBar(
                            content: Text(
                                'تم التراجع عن كافة العمليات المحفوظة بنجاح',
                                style: TextStyle(fontFamily: 'Cairo')),
                            backgroundColor: Color(0xFFEF4444),
                          ),
                        );
                      }
                    },
                  ),
                ),
              );
            }
          } catch (e) {
            debugPrint('Error saving confirmed actions: $e');
            final scContext = rootNavigatorKey.currentContext ?? rootContext;
            if (scContext.mounted) {
              ScaffoldMessenger.of(scContext).showSnackBar(
                SnackBar(
                  content: Text('مقدرتش أحفظ. جرّب تاني.',
                      style: const TextStyle(fontFamily: 'Cairo')),
                  backgroundColor: const Color(0xFFEF4444),
                ),
              );
            }
          }
        },
      );
    } catch (e) {
      debugPrint('Error in _processWithRouter: $e');
      _isProcessing = false;
      if (mounted) {
        setState(() {
          _isLoading = false;
          _statusMessage = e is VoiceTranscriptionUnavailable
              ? 'تعذر تفريغ التسجيل الصوتي الآن. تحقق من اتصال الإنترنت أو اكتب الأمر يدوياً.'
              : 'حدث خطأ أثناء المعالجة. حاول مرة أخرى أو اكتب الأمر يدوياً.';
        });
      }
    }
  }

  ({Set<String> txIds, Set<String> eventIds}) _syncToFekraNotifier(
    FekraNotifier notifier,
    ParsedCommandResponse response, {
    ExecutionReceipt? receipt,
  }) {
    final txIdsBefore = notifier.transactionIdSnapshot;
    final eventIdsBefore = notifier.eventIdSnapshot;
    // "الغيه" / "الغي ميعاد الدكتور": بنلغي الميعاد اللي اتقال عليه، ومش
    // بنسجّل ميعاد جديد مكانه. لو مفيش ميعاد مطابق، بنسيبه للسؤال.
    final cancelTitle = response.cancelTitle;
    if (cancelTitle != null && cancelTitle.trim().isNotEmpty) {
      final wanted = cancelTitle
          .replaceAll(RegExp(r'^(?:ميعاد|موعد)\s+'), '')
          .replaceAll(RegExp(r'^(?:ال)?(?:دكتور|الدكتور)\s+'), '')
          .trim();
      final matches = notifier.state.events
          .where((e) => e.title.contains(wanted) || wanted.contains(e.title))
          .where((e) => !e.isCompleted)
          .toList()
        ..sort((a, b) => a.startTime.compareTo(b.startTime));
      if (matches.isNotEmpty) {
        notifier.deleteEvent(matches.first.id);
      }
    }
    for (final ev in response.events) {
      final evType = eventTypeForStored(ev.category, title: ev.title);
      notifier.addEvent(
        title: ev.title,
        type: evType,
        startTime: ev.startTime,
        endTime: ev.endTime,
      );
    }

    // السيرفر بيسجّل العملية ويرجّع الـ id بتاعها. بنستخدم نفس الـ id في النسخة
    // المحلية، عشان المزامنة تدمج السطر بدل ما تضيفه تاني.
    final txIds = receipt?.insertedTransactionIds ?? const <String>[];
    var txIndex = 0;
    // أول خصم اترفض بيوقف الباقي وبيتعرض سببه، بدل ما يتسجل نص الكلام.
    String? moneyError;
    for (final tx in response.transactions) {
      final savedId = txIndex < txIds.length ? txIds[txIndex] : null;
      txIndex++;
      final err = notifier.addTransaction(
        type: tx.type == 'income'
            ? TransactionType.income
            : TransactionType.expense,
        amount: tx.amount,
        category: tx.category,
        description: tx.note,
        tx: savedId == null
            ? null
            : FekraTransaction(
                id: savedId,
                type: tx.type == 'income'
                    ? TransactionType.income
                    : TransactionType.expense,
                amount: tx.amount,
                category: tx.category,
                description: tx.note,
                date: DateTime.now(),
              ),
      );
      if (err != null) {
        moneyError = err;
        break;
      }
    }
    if (moneyError != null && mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(moneyError)));
    }

    for (final pr in response.projects) {
      notifier.addProject(FreelanceProject(
        id: pr.id,
        client: pr.client,
        title: pr.title,
        startDate: pr.startDate,
        dueDate: pr.dueDate,
        totalAmount: pr.totalAmount,
        receivedAmount: pr.receivedAmount,
      ));
    }

    for (final c in response.commitments) {
      // التزام لسه من غير عدد شهور ميتحفظش: الشيت بيسأل الأول.
      if (c.needsMonths) continue;
      final isInstallment = c.type == 'installment';
      notifier.addCommitment(
        title: c.title,
        type: isInstallment ? CommitmentType.installment : CommitmentType.gameya,
        monthlyAmount: c.monthlyAmount,
        totalMonths: c.totalMonths,
        dueDay: c.dueDay,
        // قسط النهاردة اتحسب مصروف، فالفاضل عليه شهر أقل من الإجمالي.
        commitment: isInstallment && c.totalMonths > 0
            ? CommitmentItem(
                id: DateTime.now().microsecondsSinceEpoch.toString(),
                title: c.title,
                type: CommitmentType.installment,
                monthlyAmount: c.monthlyAmount,
                totalMonths: c.totalMonths,
                remainingMonths: c.totalMonths - 1,
                dueDay: c.dueDay,
              )
            : null,
      );
    }

    for (final d in response.debts) {
      // The preposition in the sentence decides the direction; when it does
      // not settle it, the row is saved unclassified instead of guessed.
      final direction = directionFromArabic(_textCtrl.text) ?? d.direction;
      // علامة الموقف: السيرفر بيفصلها في situation_mark، ولو ما رجّعهاش
      // (نسخة قديمة من الدالة) بنفصلها من نفس الجملة اللي قالها. الوصف
      // بيفضل العملية، والوضع بيروح لخانته بدل ما الجملة كلها تتحبس في الوصف.
      final serverMark = (d.situationMark ?? '').trim();
      final split = serverMark.isEmpty
          ? splitSpokenSituation(d.note ?? _textCtrl.text)
          : null;
      notifier.recordPersonDebt(
        name: d.personName,
        amount: d.amount,
        direction: direction,
        note: split?.note ?? d.note,
        situationMark: serverMark.isEmpty ? split?.mark : serverMark,
      );
    }

    return (
      txIds: notifier.transactionIdSnapshot.difference(txIdsBefore),
      eventIds: notifier.eventIdSnapshot.difference(eventIdsBefore),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final voiceHaptic =
        ref.watch(fekraProvider.select((s) => s.settings.voiceHaptic));

    return Directionality(
      textDirection: TextDirection.rtl,
      child: Container(
        decoration: BoxDecoration(
          color: theme.scaffoldBackgroundColor,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(32)),
        ),
        padding: EdgeInsets.only(
          bottom: MediaQuery.of(context).viewInsets.bottom + 24,
          left: 20,
          right: 20,
          top: 14,
        ),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Handle Bar
              Center(
                child: Container(
                  width: 44,
                  height: 4,
                  decoration: BoxDecoration(
                    color: theme.colorScheme.outlineVariant,
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
              ),
              const SizedBox(height: 18),
              if (widget.proposal) ...[
                Container(
                  width: double.infinity,
                  margin: const EdgeInsets.only(bottom: 12),
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFFF4E5),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: const Color(0xFFF0C48A)),
                  ),
                  child: const Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(CupertinoIcons.lightbulb,
                          size: 16, color: Color(0xFF8A5300)),
                      SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'ده اقتراح من المساعد، مش حاجة اتحفظت. راجعه وعدّل اللي تحبه، ومش هيتسجل غير لما تدوس حفظ.',
                          style: TextStyle(
                            fontFamily: 'Cairo',
                            fontSize: 12,
                            height: 1.5,
                            color: Color(0xFF6B4100),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],

              // Title Header
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                          colors: [Color(0xFF6366F1), Color(0xFF8B5CF6)]),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Icon(CupertinoIcons.waveform_path_badge_plus,
                        color: Colors.white, size: 20),
                  ),
                  const SizedBox(width: 10),
                  Flexible(
                    child: Text(
                      'المساعد الذكي للأوامر (صوت وكتابة)',
                      style: TextStyle(
                        fontFamily: 'Cairo',
                        fontWeight: FontWeight.w800,
                        fontSize: 16.5,
                        color: theme.colorScheme.onSurface,
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                'تحدث أو اكتب بالعامية، الفصحى، أو الفرانكو وسيتم استخراج كل المواعيد والمصاريف والديون دفعة واحدة',
                textAlign: TextAlign.center,
                style: TextStyle(
                    fontSize: 12.5,
                    color: theme.colorScheme.onSurfaceVariant,
                    fontFamily: 'Cairo'),
              ),
              const SizedBox(height: 20),

              // Status Banner
              Container(
                width: double.infinity,
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                decoration: BoxDecoration(
                  color: _isListening
                      ? const Color(0xFFFEF2F2)
                      : (_isLoading
                          ? const Color(0xFFEEF2FF)
                          : theme.colorScheme.surfaceContainerHighest
                              .withOpacity(0.5)),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: _isListening
                        ? const Color(0xFFFCA5A5)
                        : (_isLoading
                            ? const Color(0xFFC7D2FE)
                            : theme.colorScheme.outlineVariant
                                .withOpacity(0.5)),
                  ),
                ),
                child: Row(
                  children: [
                    Icon(
                      _isListening
                          ? CupertinoIcons.waveform
                          : (_isLoading
                              ? CupertinoIcons.sparkles
                              : CupertinoIcons.info_circle_fill),
                      size: 16,
                      color: _isListening
                          ? const Color(0xFFEF4444)
                          : (_isLoading
                              ? const Color(0xFF4F46E5)
                              : theme.colorScheme.onSurfaceVariant),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        _statusMessage,
                        style: TextStyle(
                          fontFamily: 'Cairo',
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: _isListening
                              ? const Color(0xFFB91C1C)
                              : (_isLoading
                                  ? const Color(0xFF4338CA)
                                  : theme.colorScheme.onSurface),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              if (_needsSettingsPermission) ...[
                const SizedBox(height: 10),
                SizedBox(
                  width: double.infinity,
                  child: CupertinoButton(
                    padding: const EdgeInsets.symmetric(
                        vertical: 10, horizontal: 14),
                    color: const Color(0xFFF59E0B),
                    borderRadius: BorderRadius.circular(12),
                    onPressed: _openAppMicSettings,
                    child: const Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(CupertinoIcons.lock_open_fill,
                            size: 16, color: Colors.white),
                        SizedBox(width: 8),
                        Text(
                          'تفعيل إذن الميكروفون من إعدادات الهاتف',
                          style: TextStyle(
                            fontFamily: 'Cairo',
                            fontWeight: FontWeight.w700,
                            fontSize: 13,
                            color: Colors.white,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
              const SizedBox(height: 18),

              // Pulsing Mic Button
              if (_isLoading)
                Column(
                  children: const [
                    SizedBox(height: 12),
                    CircularProgressIndicator(color: Color(0xFF4F46E5)),
                    SizedBox(height: 16),
                  ],
                )
              else
                Column(
                  children: [
                    if (_isListening)
                      VoiceRecordingBar(
                        startedAt: _recordStartedAt ?? DateTime.now(),
                        caption: 'سامعك... بيتحلل لما تبعت',
                        onDiscard: _discardRecording,
                        onSend: _stopListeningAndProcess,
                        onCancel: _discardRecording,
                      ),
                    GestureDetector(
                      onTap: _isListening
                          ? _stopListeningAndProcess
                          : () {
                              if (voiceHaptic) HapticFeedback.mediumImpact();
                              _toggleListening();
                            },
                      child: AnimatedBuilder(
                        animation: _pulseController,
                        builder: (context, child) {
                          final scale = _isListening
                              ? (1.0 + _pulseController.value * 0.16)
                              : 1.0;
                          return Transform.scale(
                            scale: scale,
                            child: Container(
                              width: 82,
                              height: 82,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                gradient: LinearGradient(
                                  colors: _isListening
                                      ? [
                                          const Color(0xFFEF4444),
                                          const Color(0xFFDC2626)
                                        ]
                                      : [
                                          const Color(0xFF4F46E5),
                                          const Color(0xFF7C3AED)
                                        ],
                                ),
                                boxShadow: [
                                  BoxShadow(
                                    color: (_isListening
                                            ? const Color(0xFFEF4444)
                                            : const Color(0xFF4F46E5))
                                        .withOpacity(0.35),
                                    blurRadius: _isListening ? 24 : 14,
                                    spreadRadius: _isListening ? 4 : 0,
                                  ),
                                ],
                              ),
                              child: Icon(
                                _isListening
                                    ? CupertinoIcons.stop_fill
                                    : CupertinoIcons.mic_fill,
                                color: Colors.white,
                                size: 36,
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                    const SizedBox(height: 10),
                    Text(
                      _isListening
                          ? 'اضغط للإيقاف وبدء التحليل'
                          : 'اضغط للتحدث بالصوت',
                      style: TextStyle(
                        fontFamily: 'Cairo',
                        fontWeight: FontWeight.w700,
                        fontSize: 13,
                        color: _isListening
                            ? const Color(0xFFEF4444)
                            : theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),

              const SizedBox(height: 16),

              // Conversational Query Reply Bubble right above the input bar
              if (_activeReply != null && _activeReply!.hasReply) ...[
                _buildReplyCard(theme, isDark, _activeReply!),
                const SizedBox(height: 12),
              ],

              // Quick-Command Text Input Bar
              Row(
                children: [
                  Expanded(
                    child: CupertinoTextField(
                      controller: _textCtrl,
                      placeholder:
                          'اسأل هي فكرة عندي إيه؟ أو اكتب أمرك هنا...',
                      placeholderStyle: TextStyle(
                          fontSize: 12.5,
                          color: theme.colorScheme.onSurfaceVariant,
                          fontFamily: 'Cairo'),
                      style: TextStyle(
                          fontSize: 13,
                          color: theme.colorScheme.onSurface,
                          fontFamily: 'Cairo'),
                      padding: const EdgeInsets.symmetric(
                          horizontal: 14, vertical: 12),
                      decoration: BoxDecoration(
                        color: theme.colorScheme.surfaceContainerHighest,
                        borderRadius: BorderRadius.circular(14),
                      ),
                      onSubmitted: (_) => _processText(),
                    ),
                  ),
                  const SizedBox(width: 8),
                  CupertinoButton(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 14, vertical: 12),
                    color: const Color(0xFF4F46E5),
                    borderRadius: BorderRadius.circular(14),
                    onPressed: _isLoading ? null : _processText,
                    child: const Icon(CupertinoIcons.paperplane_fill,
                        size: 18, color: Colors.white),
                  ),
                ],
              ),

              const SizedBox(height: 16),

              // Quick-Sample Pills
              Align(
                alignment: Alignment.centerRight,
                child: Text(
                  'أمثلة مقترحة للتجربة السريعة:',
                  style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                      color: theme.colorScheme.onSurfaceVariant,
                      fontFamily: 'Cairo'),
                ),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: _samplePrompts.map((prompt) {
                  return GestureDetector(
                    onTap: () {
                      _textCtrl.text = prompt;
                      _processText();
                    },
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 10, vertical: 6),
                      decoration: BoxDecoration(
                        color: isDark
                            ? const Color(0xFF1E2238)
                            : const Color(0xFFEEF2FF),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                            color: isDark
                                ? const Color(0xFF373E68)
                                : const Color(0xFFC7D2FE)),
                      ),
                      child: Text(
                        prompt,
                        style: TextStyle(
                          fontSize: 11,
                          color: isDark
                              ? const Color(0xFFA5B4FC)
                              : const Color(0xFF4338CA),
                          fontFamily: 'Cairo',
                        ),
                      ),
                    ),
                  );
                }).toList(),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildReplyCard(
      ThemeData theme, bool isDark, ParsedCommandResponse reply) {
    final actions = _quickActionsForScope(reply.queryScope);
    final replyText = reply.replyMessage ?? '';

    return Container(
      key: const Key('fekra_reply_bubble_card'),
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: isDark
              ? [const Color(0xFF1E243B), const Color(0xFF191E30)]
              : [const Color(0xFFEEF2FF), const Color(0xFFF5F3FF)],
          begin: Alignment.topRight,
          end: Alignment.bottomLeft,
        ),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: isDark ? const Color(0xFF4338CA) : const Color(0xFFC7D2FE),
          width: 1.2,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(5),
                decoration: BoxDecoration(
                  color: const Color(0xFF4F46E5),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: const Icon(CupertinoIcons.sparkles,
                    color: Colors.white, size: 13),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'فكرة تجيبك',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontFamily: 'Cairo',
                    fontWeight: FontWeight.w800,
                    fontSize: 13,
                    color: isDark
                        ? const Color(0xFFC7D2FE)
                        : const Color(0xFF3730A3),
                  ),
                ),
              ),
              IconButton(
                constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
                padding: EdgeInsets.zero,
                tooltip: 'استماع للرد',
                onPressed: () =>
                    VoiceCallReminderService.speakAssistantReply(replyText),
                icon: Icon(
                  CupertinoIcons.speaker_2_fill,
                  size: 16,
                  color: isDark
                      ? const Color(0xFFA5B4FC)
                      : const Color(0xFF4F46E5),
                ),
              ),
              IconButton(
                constraints: const BoxConstraints(minWidth: 28, minHeight: 28),
                padding: EdgeInsets.zero,
                tooltip: 'إغلاق الرد',
                onPressed: () {
                  VoiceCallReminderService.stopAssistantReply();
                  setState(() => _activeReply = null);
                },
                icon: Icon(
                  CupertinoIcons.xmark_circle_fill,
                  size: 16,
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            replyText,
            style: TextStyle(
              fontFamily: 'Cairo',
              fontSize: 13,
              height: 1.45,
              fontWeight: FontWeight.w600,
              color: theme.colorScheme.onSurface,
            ),
          ),
          if (actions.isNotEmpty) ...[
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: actions.map((action) {
                return ActionChip(
                  avatar: Icon(action.icon,
                      size: 14, color: const Color(0xFF4F46E5)),
                  label: Text(
                    action.label,
                    style: const TextStyle(
                      fontFamily: 'Cairo',
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                      color: Color(0xFF4338CA),
                    ),
                  ),
                  backgroundColor:
                      isDark ? const Color(0xFF252B45) : Colors.white,
                  side: BorderSide(
                      color: isDark
                          ? const Color(0xFF4F46E5)
                          : const Color(0xFFC7D2FE)),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10)),
                  onPressed: () {
                    VoiceCallReminderService.stopAssistantReply();
                    final rootContext =
                        rootNavigatorKey.currentContext ?? context;
                    Navigator.of(context).pop();
                    final router = GoRouter.maybeOf(rootContext);
                    router?.go(action.route);
                  },
                );
              }).toList(),
            ),
          ],
        ],
      ),
    );
  }

  List<_QuickReplyAction> _quickActionsForScope(String? scope) {
    switch (scope) {
      case 'today':
      case 'this_week':
        return const [
          _QuickReplyAction('عرض الجدول', '/calendar', CupertinoIcons.calendar),
          _QuickReplyAction(
              'منظم الطلاب', '/student-hub', CupertinoIcons.book_fill),
        ];
      case 'budget':
        return const [
          _QuickReplyAction(
              'عرض المصاريف', '/wallet', CupertinoIcons.creditcard_fill),
          _QuickReplyAction('عرض الأهداف', '/goals', CupertinoIcons.flag_fill),
        ];
      case 'debts':
        return const [
          _QuickReplyAction(
              'دفتر الديون', '/people', CupertinoIcons.person_2_fill),
        ];
      case 'skills':
        return const [
          _QuickReplyAction('خطة المهارات', '/skills', CupertinoIcons.sparkles),
        ];
      default:
        return const [
          _QuickReplyAction('عرض الجدول', '/calendar', CupertinoIcons.calendar),
          _QuickReplyAction(
              'عرض المصاريف', '/wallet', CupertinoIcons.creditcard_fill),
          _QuickReplyAction(
              'دفتر الديون', '/people', CupertinoIcons.person_2_fill),
        ];
    }
  }
}

class _QuickReplyAction {
  final String label;
  final String route;
  final IconData icon;

  const _QuickReplyAction(this.label, this.route, this.icon);
}

/// سؤال الناقص بدل "مفيش حاجة": الشاشة تسأل عن الجزء اللي مش واضح بس، مش
/// تسيب المستخدم قدام شاشة فاضية.
String missingPieceQuestion(String said) {
  if (looksLikeExpenseWithoutAmount(said)) {
    return 'فهمت إنك بتسجل مصروف، بس المبلغ مش في الكلام. المبلغ كام؟';
  }
  final hasEventWord = RegExp(
          r'(موعد|ميعاد|حقنة|حقنه|دكتور|دكتورة|كشف|عيادة|عياده|حصة|حصه|درس|محاضرة|محاضره|اجتماع|شغل|شفت|مشوار|مقابلة|مقابله|تمرين|تحليل|تحاليل|علاج|دواء|أشعة|اشعة|تطعيم|فحص|عملية|امتحان|حجز|سفر)')
      .hasMatch(said);
  final hasClock = RegExp(
          r'(\d{1,2}\s*[:٫]\s*\d{2}|(?:الساعة|الساعه|الساعه)\s*\d|\d\s*(?:ونص|والنص|وربع)|الصبح|بالليل|بعد الضهر|بعد الظهر|العصر|المغرب|العشا|الفجر)')
      .hasMatch(said);
  if (hasEventWord && !hasClock) {
    return 'فهمت إن فيه ميعاد، بس الساعة كام؟ قولي مثلًا: حقنة بكرة الساعة 5 العصر.';
  }
  if (hasClock && !hasEventWord) {
    return 'الساعة دي لميعاد إيه؟ قولي مثلًا: ميعاد دكتور الساعة 5، أو حصة كيمياء الساعة 6.';
  }
  if (hasEventWord && hasClock) {
    return 'فهمت إن فيه ميعاد، بس محتاج أعرف هو إيه بالظبط وإمتى. قولي مثلًا: حقنة بكرة الساعة 5 العصر.';
  }
  return 'قولي الميعاد أو المصروف اللي تحب أسجله، ومتى. مثلًا: عندي حصة كيمياء بكرة الساعة 5، أو صرفت 40 جنيه بنزين.';
}

/// المستخدم قال إنه صرف/دفع، بس المبلغ مش في الكلام. الحالة دي بتسأل عن المبلغ
/// زي مسار الدين، بدل ما تقول "مفيش حاجة" وتسد الطريق.
bool looksLikeExpenseWithoutAmount(String said) {
  if (said.trim().isEmpty) return false;
  final expenseWord = RegExp(r'(صرفت|اشتريت|دفعت|مصروف|مصاريف|سجلت|حسبت)').hasMatch(said);
  final hasNumber = RegExp(r'[\d\u0660-\u0669]').hasMatch(said);
  return expenseWord && !hasNumber;
}
