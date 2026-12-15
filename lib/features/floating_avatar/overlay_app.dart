import '../../core/utils/transcript_append.dart';
import '../sync/chat_sync.dart';
import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;

import 'package:android_intent_plus/android_intent.dart';
import 'package:android_intent_plus/flag.dart';
import 'package:flutter/material.dart';
import 'package:flutter_overlay_window/flutter_overlay_window.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:speech_to_text/speech_to_text.dart' as stt;
import 'package:supabase_flutter/supabase_flutter.dart';

import '../ai_companion/widgets/brand_avatar.dart';
import 'widgets/mira_capsule.dart';
import '../ai_companion/models/companion_message.dart';
import '../ai_companion/services/companion_chat_service.dart';
import 'floating_avatar_service.dart';
/// حالة ميرا في الكبسولة: ساكتة، بتسمع، بتفكر، ردّت، أو حصل خطأ.
/// الشكل القديم (البلوب) اتشال، والحالة لسه بتفرق عشان الكبسولة تعرف تتوسّع.
enum AvatarState { idle, listening, thinking, happy, error }

/// Entry point of the overlay Flutter engine (a second engine that draws on top
/// of other apps). It talks to the same companion-chat function with the same
/// Supabase session and the same stored conversation as the main app.
void runFloatingOverlay() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const MaterialApp(
    debugShowCheckedModeBanner: false,
    color: Colors.transparent,
    home: Directionality(textDirection: TextDirection.rtl, child: FloatingAvatarOverlay()),
  ));
}

class FloatingAvatarOverlay extends StatefulWidget {
  const FloatingAvatarOverlay({super.key});

  @override
  State<FloatingAvatarOverlay> createState() => _FloatingAvatarOverlayState();
}

class _FloatingAvatarOverlayState extends State<FloatingAvatarOverlay> {
  static const _historyPrefix = 'fekra_companion_history_v1';
  static const _memoryPrefix = 'fekra_companion_memory_v1';

  final _service = const CompanionChatService();
  final _speech = stt.SpeechToText();
  final _controller = TextEditingController();
  final _scroll = ScrollController();

  bool _expanded = false;
  bool _busy = false;
  bool _listening = false;
  bool _ready = false;
  String? _notice;
  String? _pendingAction;
  AvatarState _avatar = AvatarState.idle;
  List<CompanionMessage> _messages = [];
  String _memory = '';
  Timer? _calmTimer;

  @override
  /// مقاس الكبسولة المحسوب من النوتش، بنستخدم منه عرض الكاميرا عشان
  /// الكبسولة تتقسم [جنب | كاميرا | جنب] صح.
  CapsuleGeometry? _capsule;

  void initState() {
    super.initState();
    _init();
    _loadCapsule();
  }

  Future<void> _loadCapsule() async {
    try {
      final g = await FloatingAvatarService.capsuleGeometry();
      if (!mounted) return;
      setState(() => _capsule = g);
    } catch (e) {
      debugPrint('Capsule: geometry load failed: $e');
    }
  }

  Future<void> _init() async {
    try {
      await Supabase.initialize(
        url: 'https://sewwvdpvpmhigswidyla.supabase.co',
        anonKey: 'sb_publishable_-vu2I635fIfrGSPzQqzsxw_kJ4EDXDv',
        // التطبيق الأساسي هو اللي بيجدد التوكن. الإنجن ده بياخد أحدث نسخة
        // محفوظة قبل أي طلب بدل ما يعمل refresher تاني يتخانق معاه.
        authOptions: const FlutterAuthClientOptions(autoRefreshToken: false),
      );
    } catch (e) {
      debugPrint('Overlay Supabase init: $e');
    }
    await _syncSessionWithApp();
    if (mounted) setState(() => _ready = true);
  }

  /// مفتاح الجلسة اللي مكتبة supabase_flutter بتحفظ بيه في SharedPreferences
  /// (sb-<project-ref>-auth-token). الإنجنين بيقروا نفس الملف.
  static const _sessionKey = 'sb-sewwvdpvpmhigswidyla-auth-token';

  /// الجلسة مشتركة مع التطبيق الأساسي.
  ///
  /// قبل كده الإنجن ده كان بيقرا الجلسة مرة واحدة وقت الفتح، وبعد ما التوكن
  /// تنتهي صلاحيتها كل نداء من الفقاعة كان بيرجع 401: الشات جوه الفقاعة بيقف
  /// أو بيرد فاضي، وسجل المحادثة بيروح على scope اسمه local. دلوقتي بنقرا
  /// أحدث نسخة التطبيق حفظها قبل كل تيرن، وبنعمل refresh بس لو النسخة المحفوظة
  /// نفسها منتهية (يعني مفيش حد جدّدها).
  Future<void> _syncSessionWithApp() async {
    try {
      final client = Supabase.instance.client;
      final p = await SharedPreferences.getInstance();
      await p.reload();
      final raw = p.getString(_sessionKey);
      if (raw != null && raw.isNotEmpty) {
        await client.auth.recoverSession(raw);
      }
      final session = client.auth.currentSession;
      if (session != null && session.isExpired) {
        await client.auth.refreshSession();
      }
    } catch (e) {
      debugPrint('Overlay session sync: $e');
    }
  }

  @override
  void dispose() {
    _calmTimer?.cancel();
    _speech.stop();
    _controller.dispose();
    _scroll.dispose();
    super.dispose();
  }

  String get _scope {
    try {
      return Supabase.instance.client.auth.currentUser?.id ?? 'local';
    } catch (_) {
      return 'local';
    }
  }

  Future<SharedPreferences> _prefs() async {
    final p = await SharedPreferences.getInstance();
    await p.reload(); // pick up what the main app wrote
    return p;
  }

  Future<void> _loadConversation() async {
    final p = await _prefs();
    final raw = p.getString('${_historyPrefix}_$_scope');
    final list = <CompanionMessage>[];
    if (raw != null) {
      try {
        final decoded = jsonDecode(raw);
        if (decoded is List) {
          for (final item in decoded.whereType<Map>()) {
            final m = CompanionMessage.fromJson(Map<String, dynamic>.from(item));
            if (m.text.isNotEmpty) list.add(m);
          }
        }
      } catch (_) {}
    }
    _messages = list;
    _memory = p.getString('${_memoryPrefix}_$_scope') ?? '';
  }

  Future<void> _persist() async {
    final p = await _prefs();
    final kept = _messages.length > 80 ? _messages.sublist(_messages.length - 80) : _messages;
    _messages = kept;
    await p.setString('${_historyPrefix}_$_scope', jsonEncode(kept.map((m) => m.toJson()).toList()));
    await p.setString('${_memoryPrefix}_$_scope', _memory);
    ChatSync.schedulePush();
  }

  // ---- window control -----------------------------------------------------

  Future<void> _expand() async {
    try {
      // المكتبة بقت بتاخد كل المقاسات بكسل، وx إزاحة عن مركز الشاشة،
      // فبنحسب من مقاسات النوتش الحقيقية بدل الـdp.
      final c = await FlutterOverlayWindow.getCutout();
      final density = c.density <= 0 ? 3.0 : c.density;
      final screenW = c.screenWidth > 0 ? c.screenWidth : 1080.0;
      final screenH = c.screenHeight > 0 ? c.screenHeight : 2400.0;
      final w = math.min(screenW - 16 * density, 360 * density);
      final h = math.min(screenH * 0.6, 480 * density);
      await FlutterOverlayWindow.updateOverlay(
        x: 0,
        y: (48 * density).round(),
        width: w.round(),
        height: h.round(),
        enableDrag: false,
      );
      await FlutterOverlayWindow.updateFlag(OverlayFlag.focusPointer);
    } catch (e) {
      debugPrint('Overlay expand: $e');
    }
    setState(() {
      _expanded = true;
      _notice = null;
    });
    await _loadConversation();
    if (mounted) setState(() {});
    _scrollToEnd();
  }

  Future<void> _collapse() async {
    if (_listening) await _stopListening();
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() => _expanded = false);
    try {
      await FlutterOverlayWindow.updateFlag(OverlayFlag.defaultFlag);
      // الكبسولة مابيتسحبش، فبنرجعها لمكانها الثابت المحسوب من النوتش.
      // نفس حساب النوتش اللي اتعمل وقت العرض، عشان ترجع لنفس المكان بالظبط.
      final g = await FloatingAvatarService.capsuleGeometry();
      await FlutterOverlayWindow.updateOverlay(
        x: g.x,
        y: g.y,
        width: g.width,
        height: g.height,
        enableDrag: false,
      );
    } catch (e) {
      debugPrint('Overlay collapse: $e');
    }
  }

  Future<void> _closeForGood() async {
    final p = await SharedPreferences.getInstance();
    await p.setBool(FloatingAvatarKeys.enabled, false);
    await FlutterOverlayWindow.closeOverlay();
  }

  Future<void> _openApp({String? action}) async {
    final p = await SharedPreferences.getInstance();
    await p.setBool(FloatingAvatarKeys.openCompanion, true);
    if (action != null && action.isNotEmpty) {
      await p.setString(FloatingAvatarKeys.pendingAction, action);
    }
    try {
      final info = await PackageInfo.fromPlatform();
      await AndroidIntent(
        action: 'android.intent.action.MAIN',
        category: 'android.intent.category.LAUNCHER',
        package: info.packageName,
        componentName: 'com.fekra.app.MainActivity',
        flags: [Flag.FLAG_ACTIVITY_NEW_TASK, Flag.FLAG_ACTIVITY_RESET_TASK_IF_NEEDED],
      ).launch();
      await _collapse();
    } catch (e) {
      debugPrint('Overlay open app: $e');
      setState(() => _notice = 'مقدرتش أفتح التطبيق. افتحه من الأيقونة.');
    }
  }

  // ---- chat ---------------------------------------------------------------

  void _scrollToEnd() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scroll.hasClients) _scroll.jumpTo(_scroll.position.maxScrollExtent);
    });
  }

  void _settleAvatar(AvatarState s, {int ms = 2500}) {
    _calmTimer?.cancel();
    setState(() => _avatar = s);
    _calmTimer = Timer(Duration(milliseconds: ms), () {
      if (mounted && !_busy && !_listening) setState(() => _avatar = AvatarState.idle);
    });
  }

  Future<void> _send([String? override]) async {
    final text = (override ?? _controller.text).trim();
    if (text.isEmpty || _busy) return;
    _controller.clear();
    if (_listening) await _stopListening();
    // أحدث نسخة من الجلسة المشتركة قبل أي طلب شبكة.
    await _syncSessionWithApp();
    if (!mounted) return;
    setState(() {
      _busy = true;
      _notice = null;
      _pendingAction = null;
      _avatar = AvatarState.thinking;
      _messages.add(CompanionMessage(role: 'user', text: text, createdAt: DateTime.now()));
    });
    _scrollToEnd();
    try {
      await _persist();
      final client = Supabase.instance.client;
      final session = client.auth.currentSession;
      if (session == null) {
        throw const _NeedsSignIn();
      }
      if (session.isExpired) {
        try {
          await client.auth.refreshSession();
        } catch (_) {
          throw const _NeedsSignIn();
        }
      }
      final p = await _prefs();
      var dialect = 'عامية مصرية';
      Map<String, dynamic> appContext = {'date': DateTime.now().toIso8601String()};
      try {
        final raw = p.getString(FloatingAvatarKeys.context);
        if (raw != null) {
          final m = jsonDecode(raw) as Map<String, dynamic>;
          dialect = m['dialect']?.toString() ?? dialect;
          appContext = Map<String, dynamic>.from(m['app_context'] as Map);
        }
      } catch (_) {}
      Future<CompanionReply> attempt() => _service.sendTurn(
            recentMessages: _messages.skip(_messages.length > 12 ? _messages.length - 12 : 0).toList(),
            memorySummary: _memory,
            appContext: appContext,
            dialect: dialect,
          );
      CompanionReply reply;
      try {
        reply = await attempt();
      } catch (_) {
        await Future.delayed(const Duration(seconds: 2));
        reply = await attempt();
      }
      _memory = reply.memorySummary;
      setState(() {
        _messages.add(CompanionMessage(
          role: 'assistant',
          text: reply.reply,
          createdAt: DateTime.now(),
          journalEntry: reply.journalEntry,
          progressNote: reply.progressNote,
          nextStep: reply.nextStep,
        ));
        _pendingAction = reply.actionText;
      });
      await _persist();
      _settleAvatar(AvatarState.happy);
    } on _NeedsSignIn {
      setState(() {
        _messages.removeLast();
        _notice = 'سجّل دخولك من التطبيق مرة، وبعدين ارجع كلّمني من هنا.';
      });
      _controller.text = text;
      _settleAvatar(AvatarState.error, ms: 4000);
    } catch (e) {
      debugPrint('Overlay chat failed: $e');
      setState(() {
        _notice = 'مش قادر أوصل للمساعد دلوقتي. رسالتك لسه محفوظة، جرّب تاني.';
      });
      _settleAvatar(AvatarState.error, ms: 4000);
    } finally {
      if (mounted) setState(() => _busy = false);
      _scrollToEnd();
    }
  }

  Future<void> _toggleMic() async {
    if (_listening) {
      await _stopListening();
      return;
    }
    final ok = await _speech.initialize(
      onStatus: (s) {
        if ((s == 'done' || s == 'notListening') && _listening && mounted) {
          setState(() {
            _listening = false;
            _avatar = AvatarState.idle;
          });
        }
      },
      onError: (e) {
        if (mounted) {
          setState(() {
            _listening = false;
            _avatar = AvatarState.idle;
            _notice = 'مش قادر أسمعك دلوقتي. اكتبلي أو افتح التطبيق وفعّل المايك.';
          });
        }
      },
    );
    if (!ok) {
      setState(() => _notice = 'الميكروفون مش متاح. افتح التطبيق وفعّل إذن المايك، أو اكتبلي هنا.');
      return;
    }
    setState(() {
      _listening = true;
      _avatar = AvatarState.listening;
      _notice = null;
    });
    await _speech.listen(
      localeId: 'ar-EG',
      listenFor: const Duration(seconds: 45),
      pauseFor: const Duration(seconds: 4),
      partialResults: true,
      listenMode: stt.ListenMode.dictation,
      onResult: (r) {
        if (!mounted) return;
        // الإضافة مش الاستبدال: المتعرّف بيرجع جزء جديد من نفس الجملة،
        // والاستبدال كان بيمسح أول الكلام.
        _controller.text = appendTranscript(_controller.text, r.recognizedWords);
        _controller.selection =
            TextSelection.collapsed(offset: _controller.text.length);
        if (r.finalResult && r.recognizedWords.trim().isNotEmpty) {
          setState(() => _listening = false);
          unawaited(_send());
        }
      },
    );
  }

  Future<void> _stopListening() async {
    await _speech.stop();
    if (mounted) {
      setState(() {
        _listening = false;
        _avatar = AvatarState.idle;
      });
    }
  }

  // ---- UI -----------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    return Material(
      type: MaterialType.transparency,
      child: _expanded ? _panel() : _bubble(),
    );
  }

  /// الكبسولة الثابتة: نفس الويدجت اللي في معاينة الرِندَر بالظبط.
  Widget _bubble() {
    final active = _listening || _busy || _avatar != AvatarState.idle;
    return Center(
      child: MiraCapsule(
        active: active,
        // الدوسة بتفتح الشات مهما كانت حالة الجلسة: الفتح مش محتاج شبكة.
        onTap: _expand,
        cameraWidth: _capsule?.cameraDp ?? 0,
      ),
    );
  }

  Widget _panel() {
    const bg = Color(0xFF14122E);
    return Container(
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(26),
        border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
        boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.5), blurRadius: 24, offset: const Offset(0, 10))],
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 10, 8, 6),
            child: Row(
              children: [
                const BrandAvatar(size: 24),
                const SizedBox(width: 8),
                const Expanded(
                  child: Text('ميرا', style: TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.w700)),
                ),
                _iconBtn(Icons.open_in_new_rounded, 'افتح التطبيق', () => _openApp()),
                _iconBtn(Icons.remove_rounded, 'تصغير', _collapse),
                _iconBtn(Icons.close_rounded, 'إيقاف الفقاعة', _closeForGood),
              ],
            ),
          ),
          const Divider(height: 1, color: Color(0x22FFFFFF)),
          Expanded(child: _messagesView()),
          if (_notice != null)
            Container(
              width: double.infinity,
              color: const Color(0x33F59E0B),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              child: Text(_notice!, style: const TextStyle(color: Color(0xFFFDE68A), fontSize: 12)),
            ),
          if (_pendingAction != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 6, 12, 0),
              child: SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  onPressed: () => _openApp(action: _pendingAction),
                  icon: const Icon(Icons.check_circle_outline, size: 18),
                  label: const Text('كمّل التنفيذ في التطبيق'),
                ),
              ),
            ),
          _inputBar(),
        ],
      ),
    );
  }

  Widget _iconBtn(IconData icon, String tip, VoidCallback onTap) => IconButton(
        onPressed: onTap,
        tooltip: tip,
        visualDensity: VisualDensity.compact,
        icon: Icon(icon, color: Colors.white70, size: 20),
      );

  Widget _messagesView() {
    if (_messages.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text('أنا معاك. اسألني أو احكيلي.', style: TextStyle(color: Colors.white70)),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                alignment: WrapAlignment.center,
                children: [
                  for (final s in ['صرفت كام النهارده؟', 'عندي إيه النهارده؟', 'قولي خطوة صغيرة أبدأ بيها'])
                    ActionChip(
                      label: Text(s, style: const TextStyle(fontSize: 12)),
                      onPressed: () => _send(s),
                    ),
                ],
              ),
            ],
          ),
        ),
      );
    }
    final shown = _messages.length > 30 ? _messages.sublist(_messages.length - 30) : _messages;
    return ListView.builder(
      controller: _scroll,
      padding: const EdgeInsets.all(12),
      itemCount: shown.length + (_busy ? 1 : 0),
      itemBuilder: (context, i) {
        if (i == shown.length) {
          return const Align(
            alignment: AlignmentDirectional.centerStart,
            child: Padding(
              padding: EdgeInsets.all(6),
              child: Text('بفكر...', style: TextStyle(color: Colors.white54)),
            ),
          );
        }
        final m = shown[i];
        final mine = m.role == 'user';
        return Align(
          alignment: mine ? AlignmentDirectional.centerEnd : AlignmentDirectional.centerStart,
          child: Container(
            margin: const EdgeInsets.symmetric(vertical: 4),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            constraints: const BoxConstraints(maxWidth: 270),
            decoration: BoxDecoration(
              color: mine ? const Color(0xFF6D5BF0) : const Color(0xFF241F4D),
              borderRadius: BorderRadius.circular(16),
            ),
            child: Text(m.text, style: const TextStyle(color: Colors.white, fontSize: 14, height: 1.4)),
          ),
        );
      },
    );
  }

  Widget _inputBar() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 8, 8, 10),
      child: Row(
        children: [
          IconButton(
            onPressed: _busy ? null : _toggleMic,
            icon: Icon(_listening ? Icons.stop_circle_rounded : Icons.mic_rounded,
                color: _listening ? const Color(0xFF34D399) : Colors.white70),
          ),
          Expanded(
            child: TextField(
              controller: _controller,
              minLines: 1,
              maxLines: 3,
              style: const TextStyle(color: Colors.white, fontSize: 14),
              textInputAction: TextInputAction.send,
              onSubmitted: (_) => _send(),
              decoration: InputDecoration(
                hintText: 'اكتب هنا...',
                hintStyle: const TextStyle(color: Colors.white38),
                isDense: true,
                filled: true,
                fillColor: const Color(0xFF241F4D),
                contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(20), borderSide: BorderSide.none),
              ),
            ),
          ),
          IconButton(
            onPressed: _busy ? null : () => _send(),
            icon: const Icon(Icons.send_rounded, color: Color(0xFF8B5CF6)),
          ),
        ],
      ),
    );
  }
}

class _NeedsSignIn implements Exception {
  const _NeedsSignIn();
}
