import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_callkit_incoming/entities/entities.dart';
import 'package:flutter_callkit_incoming/flutter_callkit_incoming.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'gemini_tts_service.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timezone/timezone.dart' as tz;
import '../../../main.dart';
import '../widgets/in_call_screen.dart';
import '../../../core/services/alert_sound_service.dart';
import '../../../core/services/latency_probe.dart';

class VoiceCallReminderService {
  static final FlutterTts _tts = FlutterTts();
  static final FlutterLocalNotificationsPlugin _notifications = FlutterLocalNotificationsPlugin();
  static bool _isInitialized = false;

  static const String _prefVoiceCallKey = 'fekra_voice_call_reminders_enabled';
  static bool _isVoiceCallEnabled = true;

  static final ValueNotifier<bool> isSpeakingNotifier = ValueNotifier<bool>(false);

  static bool get isVoiceCallEnabled => _isVoiceCallEnabled;

  static Future<void> setVoiceCallEnabled(bool enabled) async {
    _isVoiceCallEnabled = enabled;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_prefVoiceCallKey, enabled);
  }

  /// Initialize TTS and CallKit listeners
  static Future<void> initialize() async {
    if (_isInitialized) return;
    if (kIsWeb) {
      _isInitialized = true;
      return;
    }

    try {
      final prefs = await SharedPreferences.getInstance();
      _isVoiceCallEnabled = prefs.getBool(_prefVoiceCallKey) ?? true;

      // Configure Arabic Text-to-Speech
      await _configureTts();

      // Load the chosen sounds before anything can ring.

      // Listen to CallKit incoming/accepted/declined events
      _setupCallKitListener();

      // Drop any call left ringing by an earlier session (old test call or a
      // reminder that was never answered), so it cannot resurface later.
      await clearStaleCalls();

      _isInitialized = true;
      debugPrint('VoiceCallReminderService initialized successfully (enabled: $_isVoiceCallEnabled)');
    } catch (e) {
      debugPrint('VoiceCallReminderService initialize error: $e');
    }
  }

  static Future<void> _configureTts() async {
    try {
      await _tts.setLanguage('ar');
      await _tts.setSpeechRate(0.46); // Natural Arabic cadence
      await _tts.setVolume(1.0);
      await _tts.setPitch(1.0);

      _tts.setStartHandler(() {
        isSpeakingNotifier.value = true;
      });

      _tts.setCompletionHandler(() {
        isSpeakingNotifier.value = false;
      });

      _tts.setErrorHandler((msg) {
        debugPrint('TTS Error: $msg');
        isSpeakingNotifier.value = false;
      });
    } catch (e) {
      debugPrint('Error configuring TTS: $e');
    }
  }

  static void _setupCallKitListener() {
    try {
      FlutterCallkitIncoming.onEvent.listen((CallEvent? event) {
        if (event == null) return;
        debugPrint('FlutterCallkitIncoming event received: ${event.eventName}');

        switch (event) {
          case CallEventActionCallAccept acceptEvent:
            _handleCallAccepted(acceptEvent.callKitParams);
            break;
          case CallEventActionCallDecline declineEvent:
            _handleCallDeclined(declineEvent.callKitParams);
            break;
          case CallEventActionCallEnded _:
            stopTts();
            break;
          case CallEventActionCallTimeout timeoutEvent:
            _handleCallTimeout(timeoutEvent.id);
            break;
          default:
            break;
        }
      });
    } catch (e) {
      debugPrint('Error in _setupCallKitListener: $e');
    }
  }

  static void _handleCallAccepted(CallKitParams params) {
    final extra = params.extra ?? {};
    final eventId = extra['eventId']?.toString() ?? params.id;
    final title = extra['title']?.toString() ?? params.handle ?? 'تذكير موعد فكرة';
    final category = extra['category']?.toString();
    final instructorOrPlace = extra['instructorOrPlace']?.toString();

    final navContext = rootNavigatorKey.currentContext;
    if (navContext != null) {
      InCallScreen.show(
        navContext,
        eventId: eventId,
        title: title,
        category: category,
        instructorOrPlace: instructorOrPlace,
      );
    }
  }

  static void _handleCallDeclined(CallKitParams params) {
    stopTts();
    final extra = params.extra ?? {};
    final eventId = extra['eventId']?.toString() ?? params.id;
    final title = extra['title']?.toString() ?? params.handle ?? 'موعدك';
    snoozeReminder(eventId, title);
  }

  static void _handleCallTimeout(String id) {
    stopTts();
    snoozeReminder(id, 'موعد فكرة');
  }

  /// Trigger a simulated native incoming call
  static Future<void> triggerIncomingCall({
    required String id,
    required String title,
    String? category,
    String? instructorOrPlace,
  }) async {
    if (!_isVoiceCallEnabled) return;
    // مكالمات التذكير ميزة Pro. السيرفر بيرفض الصوت لأي حساب تاني، فبنوقف
    // المكالمة من الأول بدل ما ترن وتسكت.
    if (!await _proEntitled()) {
      debugPrint('Reminder call skipped: Pro required');
      return;
    }

    final placeText = (instructorOrPlace != null && instructorOrPlace.isNotEmpty)
        ? ' ($instructorOrPlace)'
        : '';

    final params = CallKitParams(
      id: id,
      nameCaller: 'فكرة • تذكير موعد',
      appName: 'فكرة',
      avatar: 'assets/icons/app_icon.png',
      handle: '$title$placeText',
      type: 0, // Audio call
      duration: 35000, // Ring for 35s
      extra: <String, dynamic>{
        'eventId': id,
        'title': title,
        'category': category ?? 'general',
        'instructorOrPlace': instructorOrPlace ?? '',
      },
      android: AndroidParams(
        isCustomNotification: false,
        isShowLogo: false,
        ringtonePath: 'system_ringtone_default',
        backgroundColor: '#090A10',
        actionColor: '#10B981',
        textColor: '#FFFFFF',
        incomingCallNotificationChannelName: 'مكالمات تذكير فكرة',
        missedCallNotificationChannelName: 'مكالمات فائتة',
        isShowFullLockedScreen: true,
        isImportant: true,
        isFullScreen: true,
        textAccept: 'رد',
        textDecline: 'تأجيل 10 د',
      ),
      ios: const IOSParams(
        iconName: 'AppIcon',
        handleType: 'generic',
        supportsVideo: false,
        maximumCallGroups: 1,
        maximumCallsPerCallGroup: 1,
        audioSessionMode: 'voiceChat',
        audioSessionActive: true,
        ringtonePath: 'system_ringtone_default',
      ),
    );

    try {
      await FlutterCallkitIncoming.showCallkitIncoming(params);
    } catch (e) {
      debugPrint('Failed to showCallkitIncoming: $e');
      // If CallKit fails (e.g. web or desktop), fallback directly to InCallScreen
      final navContext = rootNavigatorKey.currentContext;
      if (navContext != null) {
        InCallScreen.show(
          navContext,
          eventId: id,
          title: title,
          category: category,
          instructorOrPlace: instructorOrPlace,
        );
      }
    }
  }

  /// Speak Arabic speech announcement with natural pause and repetition
  static Future<void> speakEventAnnouncement({
    required String title,
    String? instructorOrPlace,
  }) async {
    try {
      await _tts.stop();

      final placePhrase = (instructorOrPlace != null && instructorOrPlace.trim().isNotEmpty)
          ? ' في $instructorOrPlace'
          : '';

      final message1 = 'تنبيه من تطبيق فكرة. حان الآن موعد: $title$placePhrase.';
      final message2 = 'تذكير: حان وقت $title.';

      isSpeakingNotifier.value = true;
      await _tts.speak(message1);

      // Wait for first sentence and short pause
      await Future.delayed(const Duration(milliseconds: 3800));

      // Repeat brief reminder once
      if (isSpeakingNotifier.value) {
        await _tts.speak(message2);
      }
    } catch (e) {
      debugPrint('Error during speakEventAnnouncement: $e');
      isSpeakingNotifier.value = false;
    }
  }

  /// Stop TTS audio immediately
  static Future<void> stopTts() async {
    try {
      await _tts.stop();
      isSpeakingNotifier.value = false;
    } catch (_) {}
  }

  /// Snooze reminder for 10 minutes
  static Future<void> snoozeReminder(String eventId, String title) async {
    try {
      final snoozeTime = tz.TZDateTime.now(tz.local).add(const Duration(minutes: 10));
      final notifId = (eventId.hashCode.abs() % 100000) * 3 + 7;

      await _notifications.zonedSchedule(
        id: notifId,
        title: '⏰ تذكير مؤجل: $title',
        body: 'مرت 10 دقائق على تأجيل موعد: $title',
        scheduledDate: snoozeTime,
        notificationDetails: NotificationDetails(
          android: AndroidNotificationDetails(
            AlertSoundService.notificationChannelId,
            AlertSoundService.notificationChannelName,
            importance: Importance.max,
            priority: Priority.high,
            sound: const RawResourceAndroidNotificationSound(AlertSoundService.soundRaw),
            playSound: true,
          icon: 'ic_stat_mark',
          ),
          iOS: DarwinNotificationDetails(sound: 'default'),
        ),
        androidScheduleMode: AndroidScheduleMode.exactAllowWhileIdle,
        payload: 'voice_call_trigger:$eventId',
      );

      debugPrint('Reminder snoozed for 10 minutes: $title');
    } catch (e) {
      debugPrint('Failed to snooze reminder: $e');
    }
  }

  /// Ends any call still marked active from an earlier session.
  ///
  /// The call plugin keeps the last shown call around, and a call that was
  /// never answered or declined can be shown again the next time the app is
  /// opened. Nothing real survives a restart, so everything active is ended
  /// here at startup.
  static Future<void> clearStaleCalls() async {
    if (kIsWeb) return;
    try {
      final active = await FlutterCallkitIncoming.activeCalls();
      for (final call in active) {
        final id = call.id;
        if (id.isNotEmpty) {
          await FlutterCallkitIncoming.endCall(id);
        }
      }
      await FlutterCallkitIncoming.endAllCalls();
      if (active.isNotEmpty) {
        debugPrint('Cleared ${active.length} stale call(s) on startup');
      }
    } catch (e) {
      debugPrint('clearStaleCalls skipped: $e');
    }
  }

  /// Speaks an assistant conversational reply in Arabic using FlutterTts when enabled.
  /// FlutterTts uses the browser speech synthesis API on Web and native TTS on phones.
  static Future<void> speakAssistantReply(String text) async {
    final trimmed = text.trim();
    if (trimmed.isEmpty) return;
    LatencyProbe.mark('tts_start');
    _firstAudioMarked = false;
    // أول جملة لوحدها عشان أول صوت يطلع بدري، والباقي بعدها.
    final split = _splitFirstSentence(trimmed);
    final played = await _speakChunk(split.$1);
    if (played) {
      if (split.$2.isNotEmpty) await _speakChunk(split.$2);
      return;
    }
    try {
      await initialize();
      if (isSpeakingNotifier.value) {
        // Cutting an utterance short leaves the engine still flushing; the next
        // one spoken into that flush loses its first word.
        await _tts.stop();
        await Future.delayed(const Duration(milliseconds: 150));
      }
      await _tts.setLanguage('ar-EG');
      await _tts.setSpeechRate(0.48);
      if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
        // A lead-in of silence and its own audio focus, so the device voice
        // starts on the speaker and not in the middle of a route change.
        await _tts.setSilence(300);
        await _tts.speak(trimmed, focus: true);
      } else {
        await _tts.speak(trimmed);
      }
    } catch (e) {
      debugPrint('Assistant TTS skipped/error: $e');
    }
  }

  static bool _firstAudioMarked = false;

  /// بيرجّع أول جملة والباقي. الجملة القصيرة أوي مش بنقسّمها.
  static (String, String) _splitFirstSentence(String text) {
    final match = RegExp(r'[.؟!\n]').firstMatch(text);
    if (match == null) return (text, '');
    final first = text.substring(0, match.end).trim();
    final rest = text.substring(match.end).trim();
    if (first.length < 12 || rest.isEmpty) return (text, '');
    return (first, rest);
  }

  /// الاشتراك من السيرفر، مش من إعدادات الجهاز.
  static Future<bool> _proEntitled() async {
    try {
      final res = await Supabase.instance.client.rpc('get_my_entitlement');
      if (res is Map) return res['active'] == true;
      return false;
    } catch (_) {
      return false;
    }
  }

  static Future<bool> _speakChunk(String text) {
    return GeminiTtsService.speak(
      text,
      onStart: () {
        isSpeakingNotifier.value = true;
        if (!_firstAudioMarked) {
          _firstAudioMarked = true;
          LatencyProbe.mark('first_audio');
          LatencyProbe.finish();
          unawaited(LatencyProbe.ship());
        }
      },
      onEnd: () => isSpeakingNotifier.value = false,
    );
  }

  /// كلمة قصيرة بصوت الجهاز فورًا بعد ما المستخدم يخلص كلام،
  /// عشان مايحسّش إن التطبيق واقف وهو مستني الرد.
  static Future<void> speakFiller([String text = 'ثانية واحدة']) async {
    // الكلمة القصيرة لازم تطلع بنفس الصوت اللي هيرد بيه. صوت الجهاز كان
    // بيطلع بصوت ست تانية خالص في أول ثانية وبعدها الرد يكمّل بالصوت
    // المتفق عليه — ده اللي كان بيلخبط.
    if (GeminiTtsService.voiceIsGemini) {
      // متسجلة عندنا؟ بنقولها بنفس الصوت. مش متسجلة؟ سكوت أنضف من صوت غريب.
      try {
        if (await GeminiTtsService.speakPhrase(text)) return;
      } catch (_) {}
      return;
    }
    try {
      await initialize();
      await _tts.setLanguage('ar-EG');
      await _tts.setSpeechRate(0.5);
      await _tts.speak(text);
    } catch (_) {}
  }

  /// Stops any active assistant TTS utterance safely.
  static Future<void> stopAssistantReply() async {
    await GeminiTtsService.stop();
    try {
      await _tts.stop();
      isSpeakingNotifier.value = false;
    } catch (_) {}
  }
}
