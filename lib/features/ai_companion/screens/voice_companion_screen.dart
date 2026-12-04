import '../../sync/chat_sync.dart';
import 'dart:async';
import 'dart:convert';

import 'package:flutter/cupertino.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import '../../floating_avatar/floating_avatar_service.dart';
import '../../../widgets/aurora_avatar.dart';
import '../widgets/live_avatar_stage.dart';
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
import '../../ai_router/services/local_context_builder.dart';
import '../services/companion_study_loader.dart';
import '../services/companion_usage_context.dart';
import '../services/usage_service.dart';
import '../../voice_call/services/voice_call_reminder_service.dart';
import '../services/companion_context.dart';
import '../models/companion_message.dart';
import '../services/companion_chat_service.dart';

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
  String _memorySummary = '';
  String _liveTranscript = '';
  String _status = 'اضغط على الميكروفون واحكيلي عن يومك.';
  bool _isLoaded = false;
  bool _isListening = false;
  bool _isSending = false;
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
            ? 'اضغط عليا واحكيلي'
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
    if (!_isListening && !_isSending) await _toggleListening();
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
        await VoiceTextCaptureSheet.show(context, initialText: pending);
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
    if (_isSending) return;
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
      _isListening = true;
      _status = 'سامعك... اضغط «خلصت» لما تكمّل.';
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
          setState(() => _liveTranscript = result.recognizedWords);
          if (result.finalResult && result.recognizedWords.trim().isNotEmpty) {
            unawaited(_submitRecognizedSpeech(result.recognizedWords));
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
    if (!mounted || !_isListening || _isFinalizingSpeech || _isSending) return;
    if (status == 'done' || status == 'notListening') {
      final transcript = _liveTranscript.trim();
      setState(() => _isListening = false);
      if (transcript.isNotEmpty) {
        unawaited(_sendTurn(transcript));
      } else {
        setState(() => _status = 'ماوصلنيش كلام واضح. جرّب تاني براحة.');
      }
    }
  }

  Future<void> _stopListeningAndSend() async {
    if (_isFinalizingSpeech) return;
    _isFinalizingSpeech = true;
    final transcript = _liveTranscript.trim();
    if (mounted) setState(() => _isListening = false);
    try {
      await _speech.stop();
    } catch (_) {}
    _isFinalizingSpeech = false;
    if (transcript.isNotEmpty) {
      await _sendTurn(transcript);
    } else if (mounted) {
      setState(() => _status = 'ماوصلنيش كلام واضح. جرّب تاني براحة.');
    }
  }

  Future<void> _submitRecognizedSpeech(String transcript) async {
    if (_isFinalizingSpeech || _isSending) return;
    _isFinalizingSpeech = true;
    if (mounted) setState(() => _isListening = false);
    try {
      await _speech.stop();
    } catch (_) {}
    _isFinalizingSpeech = false;
    await _sendTurn(transcript);
  }

  Future<void> _sendTypedMessage() async {
    final text = _textController.text.trim();
    if (text.isEmpty) return;
    _textController.clear();
    await _sendTurn(text);
  }

  Future<void> _sendTurn(String text) async {
    if (_isSending || text.trim().isEmpty) return;
    _isSending = true;
    final userMessage = CompanionMessage(
      role: 'user',
      text: text.trim(),
      createdAt: DateTime.now(),
    );
    setState(() {
      _isListening = false;
      _liveTranscript = '';
      _messages.add(userMessage);
      _status = 'بفكر في اللي قولته...';
    });
    _scrollToBottom();
    await _persistConversation();

    try {
      final state = ref.read(fekraProvider);
      final now = DateTime.now();
      final appContext = buildCompanionContext(state, now);
      try {
        final study = await loadStudyContext(ref.read(appDatabaseProvider), now);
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
      Future<CompanionReply> attempt() => _chatService.sendTurn(
            recentMessages: _messages
                .skip(_messages.length > 12 ? _messages.length - 12 : 0)
                .toList(),
            memorySummary: _memorySummary,
            appContext: appContext,
            dialect: ref.read(fekraProvider).settings.voiceDialect,
          );
      CompanionReply response;
      try {
        response = await attempt();
      } catch (_) {
        // One automatic retry before giving up.
        await Future.delayed(const Duration(seconds: 2));
        response = await attempt();
      }

      final assistantMessage = CompanionMessage(
        role: 'assistant',
        text: response.reply,
        createdAt: DateTime.now(),
        journalEntry: response.journalEntry,
        progressNote: response.progressNote,
        nextStep: response.nextStep,
      );
      setState(() {
        _messages.add(assistantMessage);
        _memorySummary = response.memorySummary;
        if (response.quota != null) _quota = response.quota;
        _status = response.nextStep?.isNotEmpty == true
            ? 'معاك خطوة صغيرة نقدر نبدأ بيها.'
            : 'أنا معاك. احكيلي أكتر أو اسألني عن يومك.';
      });
      await _persistConversation();
      _scrollToBottom();
      if (_voiceReplies || _liveMode)
        await VoiceCallReminderService.speakAssistantReply(response.reply);
      final action = response.actionText;
      _resumeListening = _liveMode && (action == null || action.isEmpty);
      if (action != null && action.isNotEmpty && mounted) {
        // The command sheet parses, asks for confirmation, then saves for real.
        await VoiceTextCaptureSheet.show(context, initialText: action);
      }
    } catch (e) {
      debugPrint('Companion reply failed: $e');
      final failedMessage = CompanionMessage(
        role: 'assistant',
        text:
            'مش قادر أوصل لخدمة فكرة دلوقتي. كلامك محفوظ هنا؛ جرّب تبعتلي تاني لما الاتصال يرجع.',
        createdAt: DateTime.now(),
      );
      setState(() {
        _messages.add(failedMessage);
        _status = 'تعذر الاتصال. رسالتك لسه محفوظة على الجهاز.';
      });
      await _persistConversation();
      _scrollToBottom();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: const Text('تعذر الاتصال بالمساعد'),
            duration: const Duration(seconds: 8),
            action: SnackBarAction(
              label: 'حاول تاني',
              onPressed: () {
                setState(() {
                  _messages.removeLast(); // failure notice
                  _messages.removeLast(); // the user message; resent below
                });
                _sendTurn(text);
              },
            ),
          ),
        );
      }
    } finally {
      _isSending = false;
      if (mounted) setState(() {});
      if (_resumeListening && _liveMode) unawaited(_continueConversation());
    }
  }

  Future<void> _toggleVoiceReplies() async {
    final prefs = await SharedPreferences.getInstance();
    setState(() => _voiceReplies = !_voiceReplies);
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

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final holdToSpeak = ref.watch(
        fekraProvider.select((s) => s.settings.holdToSpeak));
    final voiceHaptic = ref.watch(
        fekraProvider.select((s) => s.settings.voiceHaptic));
    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('فكرة معاك'),
            Text(
              _quota == null
                  ? 'مساعدك الصوتي'
                  : (_quota!.exceeded || _quota!.remaining == 0)
                      ? 'خلصت رسايل الشهر'
                      : 'باقي ${_quota!.remaining} رسالة من ${_quota!.allowance} الشهر ده',
              style: TextStyle(
                fontSize: 11,
                color: (_quota != null && (_quota!.warning || _quota!.exceeded))
                    ? Colors.orange
                    : Colors.grey,
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: _liveMode ? 'خروج من الوضع الحي' : 'الوضع الحي',
            onPressed: _toggleLiveMode,
            icon: Icon(_liveMode
                ? CupertinoIcons.chat_bubble_text
                : CupertinoIcons.waveform_circle_fill),
          ),
          IconButton(
            tooltip: 'يومياتي النهارده',
            onPressed: _showJournal,
            icon: const Icon(Icons.menu_book),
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
              if (value == 'quick_add') VoiceTextCaptureSheet.show(context);
              if (value == 'clear') _clearConversation();
            },
            itemBuilder: (context) => const [
              PopupMenuItem(
                  value: 'quick_add', child: Text('إضافة موعد أو مصروف')),
              PopupMenuItem(
                  value: 'clear', child: Text('مسح المحادثة والذاكرة')),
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
                              padding:
                                  const EdgeInsets.fromLTRB(16, 16, 16, 20),
                              itemCount:
                                  _messages.length + (_isSending ? 1 : 0),
                              itemBuilder: (context, index) {
                                if (index == _messages.length)
                                  return _buildThinking(theme);
                                return _buildMessage(_messages[index], theme);
                              },
                            ),
            ),
            if (_isListening && _liveTranscript.isNotEmpty)
              Container(
                width: double.infinity,
                margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: theme.colorScheme.surfaceContainerHighest,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Text(_liveTranscript, textAlign: TextAlign.start),
              ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _textController,
                          minLines: 1,
                          maxLines: 3,
                          textInputAction: TextInputAction.send,
                          onSubmitted: (_) => _sendTypedMessage(),
                          decoration: InputDecoration(
                            hintText: 'أو اكتبلي لو حابب...',
                            filled: true,
                            fillColor:
                                theme.colorScheme.surfaceContainerHighest,
                            contentPadding: const EdgeInsets.symmetric(
                                horizontal: 16, vertical: 12),
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(24),
                              borderSide: BorderSide.none,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      IconButton.filled(
                        tooltip: 'إرسال',
                        onPressed:
                            _isSending || !_isLoaded ? null : _sendTypedMessage,
                        icon: const Icon(CupertinoIcons.arrow_up),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  SizedBox(
                    width: double.infinity,
                    child: GestureDetector(
                      onLongPressStart: holdToSpeak && !_isSending && _isLoaded
                          ? (_) {
                              if (voiceHaptic) HapticFeedback.mediumImpact();
                              if (!_isListening) _toggleListening();
                            }
                          : null,
                      onLongPressEnd: holdToSpeak
                          ? (_) {
                              if (_isListening) _toggleListening();
                            }
                          : null,
                      child: FilledButton.icon(
                        onPressed: _isSending || !_isLoaded
                            ? null
                            : (holdToSpeak
                                ? () => ScaffoldMessenger.of(context).showSnackBar(
                                      const SnackBar(
                                        content: Text('اضغط مطولاً على الزرار واتكلم، وسيبه لما تخلص'),
                                        duration: Duration(seconds: 2),
                                      ),
                                    )
                                : _toggleListening),
                        icon: Icon(_isListening
                            ? CupertinoIcons.stop_fill
                            : CupertinoIcons.mic_fill),
                        label: Text(_isSending
                            ? 'فكرة بترد عليك...'
                            : _isListening
                                ? (holdToSpeak ? 'سيب الزرار لما تخلص' : 'خلصت كلامي')
                                : (holdToSpeak ? 'اضغط مطولاً واتكلم' : 'اتكلم مع فكرة')),
                      style: FilledButton.styleFrom(
                        backgroundColor: _isListening
                            ? const Color(0xFFDC2626)
                            : const Color(0xFF2563EB),
                        padding: const EdgeInsets.symmetric(vertical: 15),
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(18)),
                      ),
                    ),
                  ),
                  ),
                  const SizedBox(height: 6),
                  Text(_status,
                      style: theme.textTheme.bodySmall,
                      textAlign: TextAlign.center),
                  const SizedBox(height: 4),
                  Text(
                    'تفريغ كلامك وملخص مواعيدك وأهدافك يُرسلان إلى Gemini؛ المحادثة وملخص الذاكرة يُحفظان على الجهاز.',
                    style: theme.textTheme.labelSmall
                        ?.copyWith(color: theme.colorScheme.onSurfaceVariant),
                    textAlign: TextAlign.center,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildWelcome(ThemeData theme) {
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            AuroraAvatar(
              state: _isListening
                  ? AvatarState.listening
                  : (_isSending ? AvatarState.thinking : AvatarState.idle),
              size: 140,
            ),
            const SizedBox(height: 20),
            Text('أنا هنا أسمعك',
                style: theme.textTheme.headlineSmall
                    ?.copyWith(fontWeight: FontWeight.w800)),
            const SizedBox(height: 10),
            Text(
              'احكيلي يومك زي ما هو. أقدر أفتكر أهدافك وتقدمك، وأساعدك تختار خطوة مناسبة من غير ضغط.',
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyLarge?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant, height: 1.5),
            ),
            const SizedBox(height: 18),
            Wrap(
              alignment: WrapAlignment.center,
              spacing: 8,
              runSpacing: 8,
              children: const [
                _PromptChip(text: 'كان يومي طويل ومحتاج أرتب أفكاري'),
                _PromptChip(text: 'تابع معايا تقدمي في هدفي'),
                _PromptChip(text: 'ساعدني أختار خطوة لبكرة'),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMessage(CompanionMessage message, ThemeData theme) {
    final isAssistant = message.role == 'assistant';
    final background = isAssistant
        ? theme.colorScheme.surfaceContainerHighest
        : theme.colorScheme.primary;
    final foreground = isAssistant ? theme.colorScheme.onSurface : Colors.white;
    return Align(
      alignment: isAssistant
          ? AlignmentDirectional.centerStart
          : AlignmentDirectional.centerEnd,
      child: Container(
        constraints:
            BoxConstraints(maxWidth: MediaQuery.of(context).size.width * 0.84),
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: background,
          borderRadius: BorderRadiusDirectional.only(
            topStart: const Radius.circular(18),
            topEnd: const Radius.circular(18),
            bottomStart: Radius.circular(isAssistant ? 4 : 18),
            bottomEnd: Radius.circular(isAssistant ? 18 : 4),
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(message.text,
                style:
                    TextStyle(color: foreground, height: 1.45, fontSize: 15)),
            if (message.journalEntry != null ||
                message.progressNote != null ||
                message.nextStep != null) ...[
              const SizedBox(height: 12),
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
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildThinking(ThemeData theme) {
    return Align(
      alignment: AlignmentDirectional.centerStart,
      child: Container(
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        decoration: BoxDecoration(
          color: theme.colorScheme.surfaceContainerHighest,
          borderRadius: BorderRadius.circular(18),
        ),
        child: const SizedBox(
            width: 20,
            height: 20,
            child: CircularProgressIndicator(strokeWidth: 2)),
      ),
    );
  }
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

class _PromptChip extends StatelessWidget {
  final String text;
  const _PromptChip({required this.text});

  @override
  Widget build(BuildContext context) {
    return ActionChip(
      label: Text(text),
      onPressed: () {
        final state =
            context.findAncestorStateOfType<_VoiceCompanionScreenState>();
        state?._sendTurn(text);
      },
    );
  }
}
