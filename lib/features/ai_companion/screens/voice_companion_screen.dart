import '../../../core/utils/transcript_append.dart';
import '../../../core/utils/time_format.dart';
import '../../sync/chat_sync.dart';
import 'dart:async';
import 'dart:convert';
import 'dart:io' show File;
import 'package:image_picker/image_picker.dart';
import 'package:connectivity_plus/connectivity_plus.dart';

import 'package:flutter/cupertino.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import '../../floating_avatar/floating_avatar_service.dart';
import '../widgets/brand_mark_avatar.dart';
import '../../../widgets/aurora_avatar.dart' show AvatarState;
import '../widgets/live_avatar_stage.dart';
import '../widgets/companion_composer.dart';
import '../../voice_call/services/gemini_tts_service.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:speech_to_text/speech_to_text.dart' as stt;
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../database/app_database.dart';
import '../../../models/fekra_models.dart';
import '../../../providers/fekra_provider.dart';
import '../../ai_router/widgets/voice_text_capture_sheet.dart';
import '../../ai_router/services/command_execution_router.dart';
import '../../ai_router/services/local_context_builder.dart';
import '../services/companion_study_loader.dart';
import '../services/turn_retry.dart';
import '../services/utterance_dedupe.dart';
import '../services/companion_usage_context.dart';
import '../services/usage_service.dart';
import '../../voice_call/services/voice_call_reminder_service.dart';
import '../services/companion_context.dart';
import '../services/companion_gates.dart';
import '../services/companion_tools.dart';
import '../models/companion_message.dart';
import '../services/companion_chat_service.dart';
import '../services/image_prep.dart';
import '../../ai_router/widgets/confirm_chips.dart';
import '../../ai_router/widgets/confirm_actions.dart';
import '../widgets/brand_avatar.dart';
import '../services/local_usage_counter.dart';
import '../services/offline_layer0.dart';
import '../services/pending_proposal.dart';
import '../../../core/services/latency_probe.dart';

class VoiceCompanionScreen extends ConsumerStatefulWidget {
  const VoiceCompanionScreen({Key? key}) : super(key: key);

  @override
  ConsumerState<VoiceCompanionScreen> createState() =>
      _VoiceCompanionScreenState();
}

class _VoiceCompanionScreenState extends ConsumerState<VoiceCompanionScreen> {
  static const _historyKeyPrefix = 'fekra_companion_history_v1';
  static const _memoryKeyPrefix = 'fekra_companion_memory_v1';
  static const _voiceRepliesKeyPrefix = 'fekra_companion_voice_replies_v1';
  static const _micChannel = MethodChannel('com.fekra.app/mic_permission');

  final stt.SpeechToText _speech = stt.SpeechToText();
  final TextEditingController _textController = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  final List<CompanionMessage> _messages = [];
  final CompanionChatService _chatService = const CompanionChatService();

  CompanionQuota? _quota;
  String? _failedText;
  bool _failedOffline = false;
  String _memorySummary = '';
  String _liveTranscript = '';
  /// الجزء اللي المتعرّف قفله خلاص في نفس الجملة. المتعرّف بيقفل الجزء
  /// الأول ويبدأ جزء جديد من نفس الكلام، فالنتيجة الجديدة بتحتوي آخر
  /// الكلام بس. من غير الحفظ ده كل جزء جديد بيمسح اللي قبله.
  String _committedTranscript = '';
  String _status = 'دوس على المايك واحكيلي عن يومك.';
  bool _isLoaded = false;
  bool _isListening = false;
  DateTime? _recordStartedAt;
  bool _isSending = false;
  Timer? _replyWatchdog;
  bool _isFinalizingSpeech = false;
  bool _voiceReplies = true;
  bool _liveMode = false;
  bool _resumeListening = false;
  final ValueNotifier<double> _micLevel = ValueNotifier<double>(-1);
  final ValueNotifier<double> _avatarLevel = ValueNotifier<double>(-1);

  String get _storageScope {
    try {
      return Supabase.instance.client.auth.currentUser?.id ?? 'local';
    } catch (_) {
      return 'local';
    }
  }

  String get _historyKey => '${_historyKeyPrefix}_$_storageScope';
  String get _memoryKey => '${_memoryKeyPrefix}_$_storageScope';
  String get _voiceRepliesKey => '${_voiceRepliesKeyPrefix}_$_storageScope';

  @override
  void initState() {
    super.initState();
    _loadConversation();
    // بنسجّل "ثانية واحدة" بالصوت المتفق عليه من بدري، عشان أول صوت في
    // المكالمة يطلع بيه مش بصوت الجهاز.
    unawaited(GeminiTtsService.warmPhrase('ثانية واحدة'));
    GeminiTtsService.level.addListener(_syncAvatarLevel);
    _micLevel.addListener(_syncAvatarLevel);
  }

  void _syncAvatarLevel() {
    // While the avatar speaks it follows the reply audio; while it listens, the mic.
    if (VoiceCallReminderService.isSpeakingNotifier.value) {
      _avatarLevel.value = GeminiTtsService.level.value;
    } else if (_isListening) {
      _avatarLevel.value = _micLevel.value;
    } else {
      _avatarLevel.value = -1;
    }
  }

  AvatarState get _liveAvatarState {
    if (VoiceCallReminderService.isSpeakingNotifier.value)
      return AvatarState.speaking;
    if (_isListening) return AvatarState.listening;
    if (_isSending) return AvatarState.thinking;
    return AvatarState.idle;
  }

  String get _liveHint {
    switch (_liveAvatarState) {
      case AvatarState.speaking:
        return 'بتكلم...';
      case AvatarState.listening:
        return 'سامعك...';
      case AvatarState.thinking:
        return 'بفكر...';
      default:
        return _liveMode && _messages.isEmpty
            ? 'دوس عليّا واحكيلي'
            : 'أنا معاك';
    }
  }

  String get _liveCaption {
    if (_isListening && _liveTranscript.isNotEmpty) return _liveTranscript;
    for (var i = _messages.length - 1; i >= 0; i--) {
      if (_messages[i].role == 'assistant') return _messages[i].text;
    }
    return 'احكيلي يومك زي ما هو، وأنا هسمعك وأرد عليك.';
  }

  Future<void> _toggleLiveMode() async {
    final next = !_liveMode;
    if (!next) {
      _resumeListening = false;
      if (_isListening) {
        try {
          await _speech.stop();
        } catch (_) {}
      }
      await VoiceCallReminderService.stopAssistantReply();
      if (mounted) setState(() => _isListening = false);
    }
    if (!mounted) return;
    setState(() => _liveMode = next);
    if (next) await _toggleListening();
  }

  /// Tap on the avatar: interrupt it if it is talking, otherwise start listening.
  Future<void> _onAvatarTap() async {
    if (VoiceCallReminderService.isSpeakingNotifier.value) {
      await VoiceCallReminderService.stopAssistantReply();
      if (mounted) setState(() {});
    }
    if (!_isListening) await _toggleListening();
  }

  /// Hands-free loop: when the reply has finished, listen again.
  Future<void> _continueConversation() async {
    await Future.delayed(const Duration(milliseconds: 400));
    final deadline = DateTime.now().add(const Duration(seconds: 60));
    while (mounted &&
        VoiceCallReminderService.isSpeakingNotifier.value &&
        DateTime.now().isBefore(deadline)) {
      await Future.delayed(const Duration(milliseconds: 200));
    }
    if (!mounted ||
        !_liveMode ||
        !_resumeListening ||
        _isListening ||
        _isSending) return;
    await Future.delayed(const Duration(milliseconds: 250));
    if (mounted &&
        _liveMode &&
        _resumeListening &&
        !_isListening &&
        !_isSending) {
      await _toggleListening();
    }
  }

  @override
  void dispose() {
    GeminiTtsService.level.removeListener(_syncAvatarLevel);
    _micLevel.dispose();
    _avatarLevel.dispose();
    _speech.stop();
    _textController.dispose();
    _scrollController.dispose();
    VoiceCallReminderService.stopAssistantReply();
    super.dispose();
  }

  Future<void> _loadConversation() async {
    await ChatSync.pull();
    final prefs = await SharedPreferences.getInstance();
    await prefs.reload(); // the floating avatar writes to the same history
    try {
      final raw = prefs.getString(_historyKey);
      if (raw != null) {
        final decoded = jsonDecode(raw);
        if (decoded is List) {
          _messages.addAll(
            decoded
                .whereType<Map>()
                .map((item) =>
                    CompanionMessage.fromJson(Map<String, dynamic>.from(item)))
                .where((message) => message.text.isNotEmpty),
          );
        }
      }
    } catch (e) {
      debugPrint('Could not load companion history: $e');
    }
    _memorySummary = prefs.getString(_memoryKey) ?? '';
    _voiceReplies = prefs.getBool(_voiceRepliesKey) ?? true;
    if (mounted) setState(() => _isLoaded = true);
    _scrollToBottom(jump: true);
    // An action the floating avatar handed over: confirm and save here.
    final pending = prefs.getString(FloatingAvatarKeys.pendingAction);
    if (pending != null && pending.isNotEmpty) {
      await prefs.remove(FloatingAvatarKeys.pendingAction);
      if (mounted)
        await VoiceTextCaptureSheet.show(context, initialText: pending, proposal: true);
    }
  }

  Future<void> _persistConversation() async {
    final prefs = await SharedPreferences.getInstance();
    final retained = _messages.length > 80
        ? _messages.sublist(_messages.length - 80)
        : _messages;
    if (!identical(retained, _messages)) {
      _messages
        ..clear()
        ..addAll(retained);
    }
    await prefs.setString(
      _historyKey,
      jsonEncode(_messages.map((message) => message.toJson()).toList()),
    );
    await prefs.setString(_memoryKey, _memorySummary);
    ChatSync.schedulePush();
  }

  void _scrollToBottom({bool jump = false}) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_scrollController.hasClients) return;
      final position = _scrollController.position.maxScrollExtent;
      if (jump) {
        _scrollController.jumpTo(position);
      } else {
        _scrollController.animateTo(
          position,
          duration: const Duration(milliseconds: 260),
          curve: Curves.easeOut,
        );
      }
    });
  }

  Future<bool> _requestMicrophonePermission() async {
    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
      try {
        final result =
            await _micChannel.invokeMethod<String>('requestMicPermission');
        if (result == 'granted') return true;
        if (mounted) {
          setState(() {
            _status = result == 'permanently_denied'
                ? 'إذن الميكروفون مرفوض. فعّله من إعدادات التطبيق ثم جرّب تاني.'
                : 'اسمح لفكرة باستخدام الميكروفون عشان تسمعك.';
          });
        }
        return false;
      } catch (e) {
        debugPrint('Microphone permission channel unavailable: $e');
      }
    }
    return true;
  }

  Future<void> _toggleListening() async {
    // الضغط على المايك وهو بيفكر مش بيترفض: بيقطع الرد القديم ويسمع الجديد.
    if (_isListening) {
      await _stopListeningAndSend();
      return;
    }

    final permitted = await _requestMicrophonePermission();
    if (!permitted || !mounted) return;
    await VoiceCallReminderService.stopAssistantReply();

    final available = await _speech.initialize(
      onStatus: _handleSpeechStatus,
      onError: (error) {
        if (mounted)
          setState(
              () => _status = 'مش قادر أسمعك دلوقتي. جرّب تاني أو اكتبلي.');
        debugPrint('Companion speech recognition error: ${error.errorMsg}');
      },
    );
    if (!available) {
      if (mounted)
        setState(() =>
            _status = 'التعرف على الصوت مش متاح على الجهاز. تقدر تكتبلي هنا.');
      return;
    }

    if (!mounted) return;
    setState(() {
      _liveTranscript = '';
      _committedTranscript = '';
      _isListening = true;
      _recordStartedAt = DateTime.now();
      _status = '';
    });
    try {
      await _speech.listen(
        localeId: 'ar-EG',
        listenFor: const Duration(seconds: 60),
        pauseFor: const Duration(seconds: 8),
        partialResults: true,
        listenMode: stt.ListenMode.dictation,
        onSoundLevelChange: (l) =>
            _micLevel.value = ((l + 2) / 12).clamp(0.0, 1.0),
        onResult: (result) {
          if (!mounted) return;
          final seg = result.recognizedWords.trim();
          final full = appendTranscript(_committedTranscript, seg);
          setState(() => _liveTranscript = full);
          if (result.finalResult && seg.isNotEmpty) {
            // الجزء ده خلص، بنحفظه ونستنى باقي الجملة. مابنبعتهوش لوحده عشان
            // الجملة الطويلة ماتتقسمش تيرنين ويضيع أولها.
            _committedTranscript = full;
          }
        },
      );
    } catch (e) {
      debugPrint('Companion could not start listening: $e');
      if (mounted)
        setState(() => _status = 'حصلت مشكلة في تشغيل الميكروفون. جرّب تاني.');
    }
  }

  void _handleSpeechStatus(String status) {
    if (!mounted || !_isListening || _isFinalizingSpeech) return;
    if (status == 'done' || status == 'notListening') {
      final transcript = _liveTranscript.trim();
      setState(() => _isListening = false);
      if (transcript.isNotEmpty) {
        // من نفس بوابة الكلام: الوقفة والنتيجة النهائية بتيجوا من حدثين
        // مختلفين لنفس الكلام، وكانوا بيتبعتوا تيرنين.
        unawaited(_submitRecognizedSpeech(transcript));
      } else {
        setState(() => _status = 'ماوصلنيش كلام واضح. جرّب تاني براحة.');
      }
    }
  }

  Future<void> _stopListeningAndSend() async {
    if (_isFinalizingSpeech) return;
    final transcript = _liveTranscript.trim();
    if (transcript.isEmpty) {
      if (mounted) {
        setState(() {
          _isListening = false;
          _status = 'ماوصلنيش كلام واضح. جرّب تاني براحة.';
        });
      }
      try {
        await _speech.stop();
      } catch (_) {}
      return;
    }
    // نفس مسار نتيجة المتعرّف بالظبط، عشان الكلام الواحد يتبعت مرة واحدة
    // مهما جاله من كذا حدث (نتيجة نهائية + وقفة + إعادة سماع).
    await _submitRecognizedSpeech(transcript);
  }

  /// السلة: بيسيب التسجيل من غير ما يبعت حاجة.
  Future<void> _discardRecording() async {
    _recordStartedAt = null;
    if (mounted) {
      setState(() {
        _isListening = false;
        _liveTranscript = '';
        _committedTranscript = '';
        _status = '';
      });
    }
    try {
      await _speech.stop();
    } catch (_) {}
  }

  /// بوابة الكلام اللي جاي من المايك. كل مسارات الصوت (نتيجة المتعرّف،
  /// الوقفة، إيقاف التسجيل بالإرسال) بتمرق من هنا، فالواحد ما يتبعتش مرتين.
  final UtteranceDedupe _utteranceDedupe = UtteranceDedupe();

  Future<void> _submitRecognizedSpeech(String transcript) async {
    if (_isFinalizingSpeech) return;
    final spoken = transcript.trim();
    if (spoken.isEmpty) return;
    // المتعرّف بيرجّع نفس النتيجة النهائية أكتر من مرة، وبيعيد آخر نتيجة لما
    // السماع يبدأ من جديد. من غير البوابة دي الكلام الواحد بيتحوّل لتيرنين:
    // رسالتين في الشات وردّين، وأول رد بيرجّع إجابة اللي قبله.
    if (_utteranceDedupe.isRepeat(spoken)) {
      debugPrint('Duplicate utterance ignored: $spoken');
      return;
    }
    _utteranceDedupe.markSent(spoken);
    _isFinalizingSpeech = true;
    LatencyProbe.beginTurn(voice: true);
    LatencyProbe.mark('end_of_speech');
    if (mounted) setState(() => _isListening = false);
    try {
      await _speech.stop();
    } catch (_) {}
    _isFinalizingSpeech = false;
    LatencyProbe.mark('transcript');
    if (_voiceReplies || _liveMode) unawaited(VoiceCallReminderService.speakFiller());
    await _sendTurn(spoken);
  }

  /// آخر شخص اتكلمنا عنه في المحادثة، عشان سؤال متابع مفيهوش اسم يفضل عليه.
  String? _focusedPersonName;

  /// رقم التيرن الحالي. أي كلام جديد بيزوّد الرقم، فأي رد قديم لسه في الطريق
  /// بيتشال بدل ما يتكتب فوق الجديد — ده اللي كان بيعلّق الشاشة.
  int _turn = 0;

  Future<void> _sendTypedMessage() async {
    final text = _textController.text.trim();
    if (text.isEmpty) return;
    _textController.clear();
    // تيرن كتابة: التوقيت بيتشحن في نفس التيرن، مش مستني صوت.
    LatencyProbe.beginTurn(voice: false);
    await _sendTurn(text);
  }

  /// الاقتراح اللي ميرا قالت "أثبته؟" عليه، لحد ما يرد.
  String? _pendingProposalText;

  /// الاسم اللي اتربط بالمعلّق، وسؤال الاتجاه اللي مستنيين جوابه.
  String? _pendingPerson;
  bool _awaitingDirection = false;

  /// رد محلي بسيط في المحادثة (من غير نموذج).
  Future<void> _replyLocally(String reply) async {
    _messages.add(CompanionMessage(
      role: 'assistant',
      text: reply,
      createdAt: DateTime.now(),
    ));
    await _persistConversation();
    if (!mounted) return;
    setState(() {
      _failedText = null;
      _status = 'أنا معاك. احكيلي أكتر أو اسألني عن يومك.';
    });
    _scrollToBottom();
    if (_voiceReplies || _liveMode) {
      await VoiceCallReminderService.speakAssistantReply(reply);
    }
  }

  /// نفس شرط شاشة المراجعة: لو الأمر مفيهوش حاجة تتحفظ، الشاشة هتقول "مفيش".
  Future<bool> _actionHasItems(String actionText) async {
    try {
      final router = CommandExecutionRouter(
        supabase: Supabase.instance.client,
        db: ref.read(appDatabaseProvider),
      );
      final r = await router.parseInput(
        text: actionText,
        knownPeople: ref.read(fekraProvider).people.map((p) => p.name).toList(),
        categories: ref.read(fekraProvider).settings.categories,
        appState: ref.read(fekraProvider),
        localOnly: true,
      );
      return r.hasAnyItems ||
          r.skillPlanRequest != null ||
          r.isQuerySummary ||
          r.hasReply;
    } catch (_) {
      return true;
    }
  }

  Future<void> _sendTurn(String text) async {
    if (text.trim().isEmpty) return;
    // كلام جديد بياخد مكان اللي قبله: بنقطع أي رد لسه بيطلع صوت أو لسه
    // بيتولد، والتيرن القديم بيرجع من غير ما يلمس الشاشة.
    final turn = ++_turn;
    _isSending = true;
    // الصورة بتتحسب مع التيرن ده، فبتتشال بعد ما التيرن يبدأ.
    final sentImage = _pendingImage;
    final sentPreview = _pendingPreview;
    if (sentImage != null) {
      _pendingImage = null;
      _pendingPreview = null;
    }
    // حارس: لو الرد ما وصلش في ٣٠ ثانية، المؤشر يقفل ويظهر خطأ بدل ما يفضل
    // بيلف للأبد.
    _replyWatchdog?.cancel();
    _replyWatchdog = Timer(const Duration(seconds: 30), () {
      if (!mounted || turn != _turn || !_isSending) return;
      setState(() {
        _isSending = false;
        _failedText = text;
        _status = 'الرد اتأخر. جرّب تاني.';
      });
      _scrollToBottom();
    });
    unawaited(VoiceCallReminderService.stopAssistantReply());
    final userMessage = CompanionMessage(
      role: 'user',
      text: text.trim(),
      createdAt: DateTime.now(),
    );
    setState(() {
      _isListening = false;
      _liveTranscript = '';
      _failedText = null;
      _messages.add(userMessage);
      _status = 'بفكر في اللي قولته...';
    });
    _scrollToBottom();
    await _persistConversation();
    if (!mounted || turn != _turn) return;

    try {
      // اقتراح لسه مفتوح من ميرا: "اه ثبته" بيفتح نفس شاشة المراجعة (الحفظ
      // لسه بدوسة حفظ منه)، و"لا" بيقفله. الرد ده مبيروحش للنموذج.
      final pending = _pendingProposalText;
      if (pending != null) {
        if (isConfirmYes(text)) {
          _pendingProposalText = null;
          _pendingPerson = null;
          _awaitingDirection = false;
          await _replyLocally('تمام، فتحتلك الشاشة. راجعها ودوس حفظ وهتتسجل.');
          if (!mounted) return;
          await VoiceTextCaptureSheet.show(context,
              initialText: pending, localOnly: true, proposal: true);
          _resumeListening = false;
          return;
        }
        if (isConfirmNo(text)) {
          _pendingProposalText = null;
          _pendingPerson = null;
          _awaitingDirection = false;
          await _replyLocally('تمام، سيبته من غير ما أسجّل حاجة.');
          return;
        }
        _pendingProposalText = null;
      }
      // Scripted rules run on-device first (online or offline): no network,
      // no tokens. Same rules and same local data the server layer 0 used.
      final localState = ref.read(fekraProvider);
      final localContext = buildCompanionContext(localState, DateTime.now());
      final localFocus =
          buildPersonFocus(localState, text, previousName: _focusedPersonName);
      if (localFocus?['status'] == 'found') {
        _focusedPersonName = localFocus!['name'] as String?;
      }
      if (localFocus != null) {
        localContext['person_focus'] = localFocus;
        localContext.remove('debts_owed_to_user');
        localContext.remove('debts_user_owes');
      }
      // تصحيح لاقتراح لسه مفتوح: "لأ مش بكرة، الجمعة". بنعدّل نفس الاقتراح
      // ونعيد فتحه، بدل ما نبدأ من الأول أو نبعت التصحيح للموديل.
      final pendingProposal = _pendingProposalText;
      if (pendingProposal != null && isCorrection(text)) {
        final merged = applyCorrection(pendingProposal, text);
        if (merged != null) {
          _pendingProposalText = merged;
          _messages.add(CompanionMessage(
            role: 'assistant',
            text: 'تمام، عدّلت الاقتراح. راجعه.',
            createdAt: DateTime.now(),
          ));
          await _persistConversation();
          if (!mounted) return;
          setState(() {
            _failedText = null;
            _status = 'أنا معاك. احكيلي أكتر أو اسألني عن يومك.';
          });
          _scrollToBottom();
          await VoiceTextCaptureSheet.show(context,
              initialText: merged, localOnly: true, proposal: true);
          return;
        }
      }
      // سؤال الاتجاه اللي فتحناه في التيرن اللي فات: الاتجاه مش بنخمّنه،
      // لأنه بيغيّر دفتر الشخص (هو اللي عليه ولا انت).
      if (_awaitingDirection && _pendingPerson != null) {
        final dir = readDebtDirection(text);
        _awaitingDirection = false;
        if (dir != DebtDirection.unclear) {
          final who = _pendingPerson!;
          final proposal = debtProposal(
            theyOwe: dir == DebtDirection.theyOwe,
            person: who,
            amount: amountInProposal(_pendingProposalText ?? ''),
          );
          _pendingProposalText = proposal;
          _pendingPerson = null;
          await _replyLocally(dir == DebtDirection.theyOwe
              ? 'تمام، سجلتها على $who — هو اللي عليه. راجعها ودوس حفظ.'
              : 'تمام، سجلتها عليك انت لـ$who. راجعها ودوس حفظ.');
          if (!mounted) return;
          await VoiceTextCaptureSheet.show(context,
              initialText: proposal, localOnly: true, proposal: true);
          _resumeListening = false;
          return;
        }
        // مش واضح: منكمل عادي والمعلّق لسه في إيدنا.
      }

      // رد باسم حساب والمعلّق لسه مفتوح: الاسم بيتربط بالمعلّق بدل ما يتوه،
      // وبنسأل سؤال واحد عن الاتجاه قبل ما نفتح شاشة الحفظ.
      if (pendingProposal != null) {
        final focus = buildPersonFocus(localState, text);
        final who = focus?['status'] == 'found'
            ? (focus!['name']?.toString() ?? '').trim()
            : '';
        if (who.isNotEmpty && !pendingProposal.contains(who)) {
          final amount = amountInProposal(pendingProposal);
          _pendingProposalText = attachAccountToProposal(pendingProposal, who);
          _pendingPerson = who;
          _awaitingDirection = true;
          _focusedPersonName = who;
          await _replyLocally(amount == null
              ? 'تمام، على حساب $who. الفلوس دي هو مديونك بيها ولا انت اللي عليه؟'
              : 'تمام، على حساب $who. الـ$amount دول هو مديونك بيهم ولا انت اللي عليه؟');
          return;
        }
      }
      var localHit = offlineLayer0(text, localContext);
      // "جهزته. أثبته؟" ما تتقالش إلا لو الشاشة هتلاقي حاجة تتحفظ فعلًا.
      if (localHit != null && localHit.actionText.isNotEmpty) {
        final found = await _actionHasItems(localHit.actionText);
        if (!found) {
          localHit = OfflineReply(missingPieceQuestion(localHit.actionText), '');
        }
      }
      if (localHit != null) {
        if (localHit.actionText.isNotEmpty) {
          _pendingProposalText = localHit.actionText;
        }
        LocalUsageCounter.increment();
        _messages.add(CompanionMessage(
          role: 'assistant',
          text: localHit.reply,
          createdAt: DateTime.now(),
        ));
        await _persistConversation();
        if (!mounted) return;
        setState(() {
          _failedText = null;
          _status = 'أنا معاك. احكيلي أكتر أو اسألني عن يومك.';
        });
        _scrollToBottom();
        if (_voiceReplies || _liveMode) {
          await VoiceCallReminderService.speakAssistantReply(localHit.reply);
        }
        if (localHit.actionText.isNotEmpty && mounted) {
          await VoiceTextCaptureSheet.show(context,
              initialText: localHit.actionText, localOnly: true, proposal: true);
        }
        _resumeListening = _liveMode && localHit.actionText.isEmpty;
        return;
      }
      if (!kIsWeb) {
        final conn = await Connectivity().checkConnectivity();
        if (conn.every((c) => c == ConnectivityResult.none)) {
          throw const _OfflineException();
        }
      }
      final state = ref.read(fekraProvider);
      final now = DateTime.now();
      final appContext = buildCompanionContext(state, now);
      // سؤال عن شخص بالاسم: بيتبعت بياناته هو بس، ودفتر الناس كله بيتشال
      // عشان المساعد ما يلخبطش حسابات الناس في بعض.
      final personFocus =
          buildPersonFocus(state, text, previousName: _focusedPersonName);
      if (personFocus?['status'] == 'found') {
        _focusedPersonName = personFocus!['name'] as String?;
      }
      if (personFocus != null) {
        appContext['person_focus'] = personFocus;
        appContext.remove('debts_owed_to_user');
        appContext.remove('debts_user_owes');
      }
      try {
        final study = await loadStudyContext(ref.read(appDatabaseProvider), now,
            memoryEvents: state.events);
        appContext['study'] = study;
        final usage = buildUsageContext(
          usage: await UsageService.today(),
          studySessionsDoneToday: (study['sessions_today_done'] as int?) ?? 0,
          eventsCompletedToday: state.events
              .where((e) =>
                  e.isCompleted &&
                  e.startTime.year == now.year &&
                  e.startTime.month == now.month &&
                  e.startTime.day == now.day)
              .length,
          expensesLoggedToday: state.transactions
              .where((t) =>
                  t.type == TransactionType.expense &&
                  t.date.year == now.year &&
                  t.date.month == now.month &&
                  t.date.day == now.day)
              .length,
        );
        if (usage != null) appContext['phone'] = usage;
      } catch (e) {
        debugPrint('Study/usage context unavailable; continuing without it: $e');
      }
      try {
        final snapshot = await LocalContextBuilder.buildSnapshot(
          db: ref.read(appDatabaseProvider),
          appState: state,
        );
        appContext.addAll({
          'today_events': snapshot.todayEvents
              .take(8)
              .map((event) => event.toJson())
              .toList(),
          'tomorrow_events': snapshot.tomorrowEvents
              .take(5)
              .map((event) => event.toJson())
              .toList(),
          'active_skills': snapshot.activeSkills
              .take(5)
              .map((skill) => skill.toJson())
              .toList(),
        });
      } catch (e) {
        debugPrint(
            'Companion context unavailable; continuing without app data: $e');
      }
      // الأدوات: الموديل بيطلب البيانات اللي محتاجها، والجهاز هو اللي بينفذها
      // على الحالة الحقيقية. جولة واحدة بس زيادة، عشان التكلفة والوقت.
      final toolResults = <CompanionToolResult>[];
      Future<CompanionReply> attempt({List<Map<String, dynamic>>? results}) =>
          _chatService.sendTurn(
            recentMessages: _messages
                .skip(_messages.length > 12 ? _messages.length - 12 : 0)
                .toList(),
            memorySummary: _memorySummary,
            appContext: appContext,
            dialect: ref.read(fekraProvider).settings.voiceDialect,
            tools: companionToolCatalogue,
            toolResults: results,
            image: sentImage?.toPayload(),
          );
      CompanionReply response;
      try {
        response = await attempt();
      } catch (e) {
        // إعادة المحاولة بتبعت الطلب تاني. لو الأول وصل السيرفر واتحسب وبس
        // الرد اتأخر، التانية بتخلّي الموديل يرد مرتين وتتحسب مرتين. بنعيد
        // بس لما الفشل يحصل قبل ما الطلب يوصل.
        if (!shouldRetryTurn(e)) rethrow;
        await Future.delayed(const Duration(seconds: 2));
        response = await attempt();
      }
      if (!mounted || turn != _turn) return;
      final firstCall = response.toolCall;
      if (firstCall != null) {
        final result =
            executeCompanionTool(state, firstCall.name, firstCall.args, now: now);
        if (result != null) {
          toolResults.add(result);
          response = await attempt(results: [result.data]);
          if (!mounted || turn != _turn) return;
        }
      }
      // البوابات: مفيش رقم مش في السجلات، ومفيش حفظ من غير موافقة.
      final gated = applyCompanionGates(
        draft: response.reply,
        results: toolResults,
        personName: personFocus?['status'] == 'found'
            ? personFocus!['name'] as String?
            : null,
        otherPeopleNames: [
          for (final p in state.people)
            if (personFocus?['name'] != p.name) p.name,
        ],
      );
      if (gated.replaced) {
        debugPrint('Companion reply replaced by gate: ${gated.violations}');
      }

      final assistantMessage = CompanionMessage(
        role: 'assistant',
        text: gated.text,
        createdAt: DateTime.now(),
        journalEntry: response.journalEntry,
        progressNote: response.progressNote,
        nextStep: response.nextStep,
      );
      _messages.add(assistantMessage);
      _memorySummary = response.memorySummary;
      _quota = response.quota ?? _quota;
      // Save even if the screen was closed while waiting for the reply.
      await _persistConversation();
      if (!mounted || turn != _turn) return;
      setState(() {
        _failedText = null;
        // الرد وصل خلاص: المؤشر يقفل هنا. قبل كده كان بيفضل شغال طول ما
        // الصوت بيتكلم وطول ما شاشة الحفظ مفتوحة، فالمستخدم يشوف
        // «ميرا بترد عليك» بعد ما ردت.
        _isSending = false;
        _replyWatchdog?.cancel();
        _status = response.nextStep?.isNotEmpty == true
            ? 'معاك خطوة صغيرة نقدر نبدأ بيها.'
            : 'أنا معاك. احكيلي أكتر أو اسألني عن يومك.';
      });
      _scrollToBottom();
      if (_voiceReplies || _liveMode)
        await VoiceCallReminderService.speakAssistantReply(response.reply);
      final action = response.actionText;
      _resumeListening = _liveMode && (action == null || action.isEmpty);
      if (action != null && action.isNotEmpty && mounted) {
        // The command sheet parses, asks for confirmation, then saves for real.
        await VoiceTextCaptureSheet.show(context, initialText: action, proposal: true);
      }
    } catch (e) {
      if (turn != _turn) return;
      debugPrint('Companion reply failed: $e');
      // Not stored in the chat history (it would be sent to the model as if
      // the assistant had said it). Shown as an inline card with a retry.
      if (mounted) {
        setState(() {
          _failedText = text;
          _failedOffline = e is _OfflineException;
          // الصورة ترجع مكانها عشان إعادة المحاولة تبعتها معاها.
          _pendingImage ??= sentImage;
          _pendingPreview ??= sentPreview;
          _status = 'تعذر الاتصال. رسالتك لسه محفوظة على الجهاز.';
        });
        _scrollToBottom();
      }
    } finally {
      if (turn == _turn) {
        _replyWatchdog?.cancel();
        _isSending = false;
        if (mounted) setState(() {});
        if (_resumeListening && _liveMode) unawaited(_continueConversation());
      }
    }
  }

  Future<void> _toggleVoiceReplies() async {
    final prefs = await SharedPreferences.getInstance();
    if (!mounted) return;
    setState(() => _voiceReplies = !_voiceReplies);
    if (!_voiceReplies) await VoiceCallReminderService.stopAssistantReply();
    await prefs.setBool(_voiceRepliesKey, _voiceReplies);
  }

  void _showJournal() {
    final today = DateTime.now();
    final entries = _messages
        .where((message) =>
            message.role == 'assistant' &&
            message.journalEntry?.isNotEmpty == true &&
            message.createdAt.year == today.year &&
            message.createdAt.month == today.month &&
            message.createdAt.day == today.day)
        .toList()
        .reversed
        .toList();

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (context) => SafeArea(
        child: SizedBox(
          height: MediaQuery.of(context).size.height * 0.65,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text('يوميات النهارده',
                    style: Theme.of(context).textTheme.titleLarge),
                const SizedBox(height: 12),
                if (entries.isEmpty)
                  const Text('لما تحكيلي عن يومك، هجمعلك خلاصة هنا.')
                else
                  Expanded(
                    child: ListView.builder(
                      itemCount: entries.length,
                      itemBuilder: (context, index) => Padding(
                        padding: const EdgeInsets.only(bottom: 12),
                        child: Text('• ${entries[index].journalEntry}'),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _clearConversation() async {
    final shouldClear = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('مسح المحادثة والذاكرة؟'),
        content: const Text(
            'هيتم مسح سجل الحوار وملخص الذاكرة المحفوظين على الجهاز.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('إلغاء')),
          FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('مسح')),
        ],
      ),
    );
    if (shouldClear != true) return;
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_historyKey);
    await prefs.remove(_memoryKey);
    await ChatSync.clearRemote();
    if (!mounted) return;
    setState(() {
      _messages.clear();
      _memorySummary = '';
      _status = 'اتمسحت المحادثة والذاكرة المحفوظة.';
    });
  }

  static const _brandBlue = Color(0xFF007AFF);
  static const _brandIndigo = Color(0xFF5856D6);

  /// صورة مرفقة في الرد الجاي. بتتبعت مع نفس تيرن الشات، وبتتشال بعده.
  PreparedImage? _pendingImage;
  File? _pendingPreview;

  /// بياخد صورة من المعرض، بيصغّرها، وبيوريها فوق شريط الكتابة لحد ما تتبعت.
  Future<void> _pickImage() async {
    if (_isSending) return;
    final picked = await ImagePicker().pickImage(
      source: ImageSource.gallery,
      imageQuality: 100,
    );
    if (picked == null) return;
    final raw = await picked.readAsBytes();
    final prepared = ImagePrep.prepare(raw);
    if (!mounted) return;
    if (prepared == null) {
      setState(() => _status = 'الصورة دي مش مقروءة. جرّب صورة تانية.');
      return;
    }
    setState(() {
      _pendingImage = prepared;
      _pendingPreview = File(picked.path);
      _status = 'الصورة جاهزة، اكتب أو قول اللي عايزه منها.';
    });
  }

  String _hhmm(DateTime t) => fmtTime12(t);

  void _showPrivacy() {
    showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('الخصوصية'),
        content: const Text(
            'تفريغ كلامك وملخص مواعيدك وأهدافك يُرسلان إلى Gemini عشان يرد عليك. المحادثة وملخص الذاكرة بيتحفظوا على الجهاز.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context), child: const Text('تمام')),
        ],
      ),
    );
  }

  Future<void> _retryFailed() async {
    final text = _failedText;
    if (text == null || _isSending) return;
    setState(() {
      _failedText = null;
      // The unanswered user message is resent below; avoid a duplicate.
      final i = _messages.lastIndexWhere((m) => m.role == 'user' && m.text == text);
      if (i == _messages.length - 1 && i >= 0) _messages.removeAt(i);
    });
    await _sendTurn(text);
  }

  Widget _brandAvatar(double size) => BrandAvatar(size: size);

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final voiceHaptic = ref.watch(
        fekraProvider.select((s) => s.settings.voiceHaptic));
    final q = _quota;
    final quotaOut = q != null && (q.exceeded || q.remaining == 0);
    final quotaLow = q != null && !quotaOut && q.warning;
    return Scaffold(
      appBar: AppBar(
        titleSpacing: 0,
        title: Row(
          children: [
            _brandAvatar(36),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text('ميرا',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
                  // سطر الحصة بس. لو مفيش حصة مش بنكتب «ميرا» تاني تحتها،
                  // عشان الاسم ما يتكررش مرتين ورا بعض.
                  if (q != null)
                    Text(
                      quotaOut
                          ? 'خلصت رسايل الشهر'
                          : 'باقي ${q.remaining} رسالة من ${q.allowance}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 11.5,
                        color: (quotaOut || quotaLow)
                            ? Colors.orange
                            : scheme.onSurfaceVariant,
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'ارفع صورة',
            onPressed: _isSending ? null : _pickImage,
            icon: const Icon(CupertinoIcons.camera),
          ),
          IconButton(
            tooltip: _liveMode ? 'خروج من الوضع الحي' : 'الوضع الحي',
            onPressed: _toggleLiveMode,
            icon: Icon(_liveMode
                ? CupertinoIcons.chat_bubble_text
                : CupertinoIcons.waveform_circle_fill),
          ),
          IconButton(
            tooltip: _voiceReplies ? 'إيقاف الرد الصوتي' : 'تشغيل الرد الصوتي',
            onPressed: _toggleVoiceReplies,
            icon: Icon(_voiceReplies
                ? CupertinoIcons.speaker_2_fill
                : CupertinoIcons.speaker_slash),
          ),
          PopupMenuButton<String>(
            tooltip: 'خيارات المساعد',
            onSelected: (value) {
              if (value == 'journal') _showJournal();
              if (value == 'quick_add') VoiceTextCaptureSheet.show(context);
              if (value == 'privacy') _showPrivacy();
              if (value == 'clear') _clearConversation();
            },
            itemBuilder: (context) => const [
              PopupMenuItem(value: 'journal', child: Text('يومياتي النهارده')),
              PopupMenuItem(value: 'quick_add', child: Text('إضافة موعد أو مصروف')),
              PopupMenuItem(value: 'privacy', child: Text('الخصوصية')),
              PopupMenuItem(value: 'clear', child: Text('مسح المحادثة والذاكرة')),
            ],
            icon: const Icon(CupertinoIcons.ellipsis),
          ),
        ],
      ),
      body: SafeArea(
        top: false,
        child: Column(
          children: [
            Expanded(
              child: !_isLoaded
                  ? const Center(child: CircularProgressIndicator())
                  : _liveMode
                      ? ListenableBuilder(
                          listenable: Listenable.merge(
                              [VoiceCallReminderService.isSpeakingNotifier]),
                          builder: (context, _) => LiveAvatarStage(
                            state: _liveAvatarState,
                            level: _avatarLevel,
                            caption: _liveCaption,
                            hint: _liveHint,
                            onAvatarTap: _onAvatarTap,
                          ),
                        )
                      : _messages.isEmpty
                          ? _buildWelcome(theme)
                          : ListView.builder(
                              controller: _scrollController,
                              keyboardDismissBehavior:
                                  ScrollViewKeyboardDismissBehavior.onDrag,
                              padding: const EdgeInsets.fromLTRB(14, 14, 14, 14),
                              itemCount: _messages.length + (_isSending ? 1 : 0),
                              itemBuilder: (context, index) {
                                if (index == _messages.length) {
                                  return _buildThinking(theme);
                                }
                                final last = index == _messages.length - 1;
                                return _buildMessage(_messages[index], theme,
                                    showChips: _pendingProposalText != null && last,
                                    showActions: last &&
                                        _asksConfirmation(_messages[index].text));
                              },
                            ),
            ),
            if (_isListening && _liveTranscript.isNotEmpty)
              Container(
                width: double.infinity,
                margin: const EdgeInsets.fromLTRB(14, 0, 14, 8),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: scheme.surfaceContainerHighest,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Text(_liveTranscript, textAlign: TextAlign.start),
              ),
            if (_failedText != null)
              _statusCard(
                theme,
                icon: CupertinoIcons.wifi_exclamationmark,
                color: const Color(0xFFFF3B30),
                text: _failedOffline
                    ? 'مفيش إنترنت. الأسئلة البسيطة بجاوبها من غير نت، لكن ده محتاج نت. رسالتك محفوظة، ابعتها تاني لما النت يرجع.'
                    : 'مش قادر أوصل لفكرة دلوقتي. رسالتك محفوظة.',
                actionLabel: 'حاول تاني',
                onAction: _isSending ? null : _retryFailed,
              )
            else if (quotaOut)
              _statusCard(
                theme,
                icon: CupertinoIcons.chat_bubble_2,
                color: Colors.orange,
                text:
                    'خلصت رسايل فكرة الشهر ده. تسجيل المصاريف والمواعيد العادي شغال زي ما هو.',
              )
            else if (quotaLow)
              _statusCard(
                theme,
                icon: CupertinoIcons.info_circle,
                color: Colors.orange,
                text: 'باقي ${q.remaining} رسالة بس هذا الشهر.',
              ),
            if (!_liveMode) _buildComposer(theme, voiceHaptic),
          ],
        ),
      ),
    );
  }

  Widget _statusCard(ThemeData theme,
      {required IconData icon,
      required Color color,
      required String text,
      String? actionLabel,
      VoidCallback? onAction}) {
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.fromLTRB(14, 0, 14, 8),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: color.withValues(alpha: 0.35)),
      ),
      child: Row(
        children: [
          Icon(icon, color: color, size: 19),
          const SizedBox(width: 10),
          Expanded(
            child: Text(text,
                style: TextStyle(
                    color: theme.colorScheme.onSurface,
                    fontSize: 12.5,
                    height: 1.4,
                    fontWeight: FontWeight.w600)),
          ),
          if (actionLabel != null)
            TextButton(
              onPressed: onAction,
              style: TextButton.styleFrom(
                  foregroundColor: color,
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                  minimumSize: const Size(0, 34)),
              child: Text(actionLabel,
                  style: const TextStyle(fontWeight: FontWeight.w800)),
            ),
        ],
      ),
    );
  }

  Widget _buildComposer(ThemeData theme, bool voiceHaptic) {
    final caption = _isSending
        ? 'ميرا بترد عليك...'
        : (_failedText != null || _liveMode || _status.isEmpty ? null : _status);
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (_pendingPreview != null) _imageChip(),
        CompanionComposer(
      controller: _textController,
      busy: _isSending,
      ready: _isLoaded,
      isListening: _isListening,
      micLevel: _micLevel,
      recordStartedAt: _recordStartedAt,
      caption: caption,
      onSend: _sendTypedMessage,
      onMicTap: () {
        if (voiceHaptic) HapticFeedback.mediumImpact();
        _toggleListening();
      },
      onStopAndSend: _stopListeningAndSend,
      onDiscard: _discardRecording,
        ),
      ],
    );
  }

  /// الصورة المرفقة: مصغّرة + الحجم + زر شيلها.
  Widget _imageChip() {
    final kb = ((_pendingImage?.bytes ?? 0) / 1024).round();
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
      child: Row(
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(10),
            child: Image.file(
              _pendingPreview!,
              width: 44,
              height: 44,
              fit: BoxFit.cover,
              errorBuilder: (_, __, ___) => const SizedBox(width: 44, height: 44),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              'صورة مرفقة · ${kb} كيلوبايت',
              style: TextStyle(
                  fontSize: 12,
                  color: Theme.of(context).colorScheme.onSurfaceVariant),
            ),
          ),
          IconButton(
            tooltip: 'شيل الصورة',
            onPressed: () => setState(() {
              _pendingImage = null;
              _pendingPreview = null;
            }),
            icon: const Icon(CupertinoIcons.xmark_circle_fill, size: 20),
          ),
        ],
      ),
    );
  }

  Widget _buildWelcome(ThemeData theme) {
    final scheme = theme.colorScheme;
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(24, 20, 24, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // علامة ميرا بدل الوش البنفسجي: نفس الرسمة بحبره الأسود زي ما
            // رسمها، على ارتفاع ١٢٠ (أطول من ٢٤ في الشريط، ولسه علامة مش زرار).
            Image.asset('assets/brand/logo.png', height: 120),
            const SizedBox(height: 18),
            Text('أنا هنا أسمعك',
                style: theme.textTheme.headlineSmall
                    ?.copyWith(fontWeight: FontWeight.w800)),
            const SizedBox(height: 8),
            Text(
              'احكيلي يومك زي ما هو. أقدر أفتكر أهدافك وتقدمك، وأساعدك تختار خطوة مناسبة من غير ضغط.',
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyMedium
                  ?.copyWith(color: scheme.onSurfaceVariant, height: 1.55),
            ),
            const SizedBox(height: 22),
            Text(
              'تفريغ كلامك وملخص مواعيدك وأهدافك يُرسلان إلى Gemini؛ المحادثة وملخص الذاكرة يُحفظان على الجهاز.',
              textAlign: TextAlign.center,
              style: theme.textTheme.labelSmall?.copyWith(color: scheme.onSurfaceVariant),
            ),
          ],
        ),
      ),
    );
  }

  /// "تثبيت" بيثبت من غير دور كلام وبدون نداء موديل: نفس مسار "أيوه".

  /// سؤال تأكيد من ميرا؟ «أثبتها؟» و«أجهزه؟» و«تحب أسجله؟» كلهم تأكيد.
  static bool _asksConfirmation(String text) {
    if (text.trim().isEmpty) return false;
    return RegExp(r'(أثبتها|أثبته|أثبتهم|أثبتها\?|أجهزه|أجهزها|أجهزها\?|تحب أسجله|'
            r'أفتحهالك|أفتحها|راجعها|نكمل\?)')
        .hasMatch(text);
  }

  /// «أثبت»: نفس مسار «أيوه» بالظبط، من غير كتابة ومن غير موديل.
  Future<void> _confirmQuick() async {
    if (_isSending) return;
    if (_pendingProposalText != null) return _confirmFromChips();
    await _sendTurn('أيوه');
  }

  /// «إلغاء»: نفس مسار «لأ» بالظبط.
  Future<void> _cancelQuick() async {
    if (_isSending) return;
    if (_pendingProposalText != null) {
      _pendingProposalText = null;
      _pendingPerson = null;
      _awaitingDirection = false;
      await _replyLocally('تمام، سيبته من غير ما أسجّل حاجة.');
      return;
    }
    await _sendTurn('لأ');
  }

  Future<void> _confirmFromChips() async {
    final pending = _pendingProposalText;
    if (pending == null) return;
    _pendingProposalText = null;
    await _replyLocally('تمام، فتحتلك الشاشة. راجعها ودوس حفظ وهتتسجل.');
    if (!mounted) return;
    await VoiceTextCaptureSheet.show(context,
        initialText: pending, localOnly: true, proposal: true);
    _resumeListening = false;
  }

  /// "تعديل" بيفتح نفس الشاشة وهي مليانة باللي اتقال.
  Future<void> _editFromChips() async {
    final pending = _pendingProposalText;
    if (pending == null) return;
    _pendingProposalText = null;
    if (!mounted) return;
    await VoiceTextCaptureSheet.show(context,
        initialText: pending, localOnly: true, proposal: true);
    _resumeListening = false;
  }

  /// "تأجيل" بيأجّل الاقتراح. لو مالهوش وقت بيسأل عن الوقت بس.
  Future<void> _postponeFromChips() async {
    final pending = _pendingProposalText;
    if (pending == null) return;
    final hasTime = RegExp(r'(الساعة|الساعه)\s*\d|\d{1,2}\s*[:.]\s*\d{2}|بكرة|بكره|يوم\s*\d')
        .hasMatch(pending);
    if (hasTime) {
      _pendingProposalText = null;
      await _replyLocally('أجّلته. قولي إمتى تحبه وأنا أظبطه.');
    } else {
      await _replyLocally('تأجله لإمتى؟');
    }
  }

  Widget _buildMessage(CompanionMessage message, ThemeData theme,
      {bool showChips = false, bool showActions = false}) {
    final scheme = theme.colorScheme;
    final isAssistant = message.role == 'assistant';
    final radius = BorderRadiusDirectional.only(
      topStart: const Radius.circular(20),
      topEnd: const Radius.circular(20),
      bottomStart: Radius.circular(isAssistant ? 6 : 20),
      bottomEnd: Radius.circular(isAssistant ? 20 : 6),
    );
    final bubble = Container(
      constraints:
          BoxConstraints(maxWidth: MediaQuery.of(context).size.width * 0.78),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: isAssistant ? scheme.surfaceContainerHighest : null,
        gradient: isAssistant
            ? null
            : const LinearGradient(
                colors: [_brandBlue, _brandIndigo],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
        borderRadius: radius,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SelectableText(
            message.text,
            style: TextStyle(
              color: isAssistant ? scheme.onSurface : Colors.white,
              height: 1.5,
              fontSize: 15,
            ),
          ),
          if (message.journalEntry != null ||
              message.progressNote != null ||
              message.nextStep != null) ...[
            const SizedBox(height: 10),
            if (message.journalEntry != null)
              _CompanionNote(
                icon: CupertinoIcons.book,
                label: 'في يومياتك',
                value: message.journalEntry!,
                color: const Color(0xFF7C3AED),
              ),
            if (message.progressNote != null)
              _CompanionNote(
                icon: CupertinoIcons.chart_bar_alt_fill,
                label: 'تقدمك',
                value: message.progressNote!,
                color: const Color(0xFF059669),
              ),
            if (message.nextStep != null)
              _CompanionNote(
                icon: CupertinoIcons.arrow_right_circle,
                label: 'خطوة مقترحة',
                value: message.nextStep!,
                color: const Color(0xFF2563EB),
              ),
            if (showChips)
              ConfirmChips(
                onConfirm: _confirmFromChips,
                onEdit: _editFromChips,
                onLater: _postponeFromChips,
              ),
            if (showActions)
              ConfirmActions(
                onConfirm: _confirmQuick,
                onCancel: _cancelQuick,
              ),
          ],
        ],
      ),
    );
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        mainAxisAlignment:
            isAssistant ? MainAxisAlignment.start : MainAxisAlignment.end,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          if (isAssistant) ...[
            _brandAvatar(28),
            const SizedBox(width: 8),
          ],
          Flexible(
            child: Column(
              crossAxisAlignment:
                  isAssistant ? CrossAxisAlignment.start : CrossAxisAlignment.end,
              children: [
                bubble,
                Padding(
                  padding: const EdgeInsets.only(top: 3, left: 6, right: 6),
                  child: Text(_hhmm(message.createdAt),
                      style: TextStyle(
                          fontSize: 10.5, color: scheme.onSurfaceVariant)),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildThinking(ThemeData theme) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          _brandAvatar(28),
          const SizedBox(width: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            decoration: BoxDecoration(
              color: theme.colorScheme.surfaceContainerHighest,
              borderRadius: BorderRadiusDirectional.only(
                topStart: const Radius.circular(20),
                topEnd: const Radius.circular(20),
                bottomStart: const Radius.circular(6),
                bottomEnd: const Radius.circular(20),
              ),
            ),
            child: _TypingDots(color: theme.colorScheme.onSurfaceVariant),
          ),
        ],
      ),
    );
  }
}

class _TypingDots extends StatefulWidget {
  final Color color;
  const _TypingDots({required this.color});

  @override
  State<_TypingDots> createState() => _TypingDotsState();
}

class _TypingDotsState extends State<_TypingDots>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 1000))
    ..repeat();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _c,
      builder: (context, _) => Row(
        mainAxisSize: MainAxisSize.min,
        children: List.generate(3, (i) {
          final t = ((_c.value * 3) - i).clamp(0.0, 1.0);
          final a = 0.3 + 0.7 * (1 - (t - 0.5).abs() * 2).clamp(0.0, 1.0);
          return Container(
            width: 7,
            height: 7,
            margin: const EdgeInsets.symmetric(horizontal: 2.5),
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: widget.color.withValues(alpha: a),
            ),
          );
        }),
      ),
    );
  }
}

class _OfflineException implements Exception {
  const _OfflineException();
}

class _CompanionNote extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;
  final Color color;

  const _CompanionNote(
      {required this.icon,
      required this.label,
      required this.value,
      required this.color});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 7),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 16, color: color),
          const SizedBox(width: 7),
          Expanded(
            child: Text.rich(
              TextSpan(
                children: [
                  TextSpan(
                      text: '$label: ',
                      style:
                          TextStyle(color: color, fontWeight: FontWeight.w700)),
                  TextSpan(text: value),
                ],
              ),
              style:
                  Theme.of(context).textTheme.bodySmall?.copyWith(height: 1.35),
            ),
          ),
        ],
      ),
    );
  }
}

