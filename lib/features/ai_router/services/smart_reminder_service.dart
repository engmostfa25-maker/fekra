import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest_all.dart' as tz;
import 'package:timezone/timezone.dart' as tz;
import '../models/parsed_command_models.dart';

class SmartReminderService {
  static final FlutterLocalNotificationsPlugin _notifications = FlutterLocalNotificationsPlugin();
  static bool _isInitialized = false;

  static const String channelId = 'fekra_smart_reminders';
  static const String channelName = 'تنبيهات فكرة الذكية';
  static const String channelDescription = 'تنبيهات الحصص والمذاكرة والمراجعة اليومية';

  /// Global callback handler for notification clicks
  static ValueNotifier<String?> onNotificationPayload = ValueNotifier<String?>(null);

  static Future<void> initialize() async {
    if (_isInitialized) return;
    if (kIsWeb) {
      _isInitialized = true;
      return;
    }

    try {
      tz.initializeTimeZones();
      try {
        tz.setLocalLocation(tz.getLocation('Africa/Cairo'));
      } catch (_) {
        tz.setLocalLocation(tz.local);
      }

      const androidSettings = AndroidInitializationSettings('@mipmap/ic_launcher');
      const darwinSettings = DarwinInitializationSettings(
        requestAlertPermission: true,
        requestBadgePermission: true,
        requestSoundPermission: true,
      );

      const initSettings = InitializationSettings(
        android: androidSettings,
        iOS: darwinSettings,
        macOS: darwinSettings,
      );

      await _notifications.initialize(
        settings: initSettings,
        onDidReceiveNotificationResponse: (NotificationResponse response) {
          if (response.payload != null) {
            onNotificationPayload.value = response.payload;
          }
        },
      );

      final androidPlugin = _notifications.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();
      if (androidPlugin != null) {
        await androidPlugin.requestNotificationsPermission();
        await androidPlugin.createNotificationChannel(
          const AndroidNotificationChannel(
            channelId,
            channelName,
            description: channelDescription,
            importance: Importance.max,
            enableVibration: true,
          ),
        );
      }

      _isInitialized = true;
      debugPrint('SmartReminderService initialized successfully');

      // The nightly review is scheduled from settings (see syncNightlyReview).
    } catch (e) {
      debugPrint('Error initializing SmartReminderService: $e');
    }
  }

  /// Request Android 14+ Exact Alarm & Full Screen Intent permissions when user enables Voice Call Reminders
  static Future<void> ensureExactAndFullScreenPermissions() async {
    if (kIsWeb) return;
    if (!_isInitialized) await initialize();

    try {
      final androidPlugin = _notifications.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();
      if (androidPlugin == null) return;

      await androidPlugin.requestNotificationsPermission();
      final canExact = await androidPlugin.canScheduleExactNotifications() ?? true;
      if (!canExact) {
        await androidPlugin.requestExactAlarmsPermission();
      }
      await androidPlugin.requestFullScreenIntentPermission();
    } catch (e) {
      debugPrint('Exact/FullScreen permission check warning: $e');
    }
  }

  static int? _quietStart;
  static int _quietEnd = 7;

  /// Set from user settings. Pass null start to disable quiet hours.
  static void setQuietHours(int? startHour, int endHour) {
    _quietStart = startHour;
    _quietEnd = endHour;
  }

  /// Moves a scheduled time out of the quiet-hours window to its end.
  static tz.TZDateTime _applyQuietHours(tz.TZDateTime t) {
    final start = _quietStart;
    if (start == null || start == _quietEnd) return t;
    final h = t.hour;
    final inQuiet = start > _quietEnd ? (h >= start || h < _quietEnd) : (h >= start && h < _quietEnd);
    if (!inQuiet) return t;
    var end = tz.TZDateTime(t.location, t.year, t.month, t.day, _quietEnd);
    if (!end.isAfter(t)) end = end.add(const Duration(days: 1));
    return end;
  }

  /// Helper that attempts exact scheduling and falls back to inexact on Android 13/14+ if denied
  static Future<void> _zonedScheduleWithExactFallback({
    required int id,
    required String title,
    required String body,
    required tz.TZDateTime scheduledDate,
    required NotificationDetails notificationDetails,
    required String payload,
    bool repeatWeekly = false,
  }) async {
    // Work-shift alarms keep their exact time; quiet hours would shift them.
    if (!repeatWeekly) scheduledDate = _applyQuietHours(scheduledDate);
    try {
      await _notifications.zonedSchedule(
        id: id,
        title: title,
        body: body,
        scheduledDate: scheduledDate,
        notificationDetails: notificationDetails,
        androidScheduleMode: AndroidScheduleMode.exactAllowWhileIdle,
        matchDateTimeComponents: repeatWeekly ? DateTimeComponents.dayOfWeekAndTime : null,
        payload: payload,
      );
    } catch (e) {
      debugPrint('Exact schedule failed ($e), falling back to inexactAllowWhileIdle');
      await _notifications.zonedSchedule(
        id: id,
        title: title,
        body: body,
        scheduledDate: scheduledDate,
        notificationDetails: notificationDetails,
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        matchDateTimeComponents: repeatWeekly ? DateTimeComponents.dayOfWeekAndTime : null,
        payload: payload,
      );
    }
  }


  static const _weekdayByArabicName = <String, int>{
    'الإثنين': DateTime.monday,
    'الاثنين': DateTime.monday,
    'الثلاثاء': DateTime.tuesday,
    'الأربعاء': DateTime.wednesday,
    'الخميس': DateTime.thursday,
    'الجمعة': DateTime.friday,
    'السبت': DateTime.saturday,
    'الأحد': DateTime.sunday,
  };

  // Work-shift notification ids: 90000 + weekday*10 (+0 start, +1 end).
  static int _workId(int weekday, bool isStart) => 90000 + weekday * 10 + (isStart ? 0 : 1);

  /// Weekly "work starts" and "work ends" notifications for each work day.
  /// Safe to call repeatedly: it cancels the old ones first.
  static Future<void> scheduleWorkShifts({
    required List<String> workDays,
    required int startHour,
    required int endHour,
  }) async {
    if (kIsWeb) return;
    if (!_isInitialized) await initialize();
    try {
      for (var wd = 1; wd <= 7; wd++) {
        await _notifications.cancel(id: _workId(wd, true));
        await _notifications.cancel(id: _workId(wd, false));
      }
      final now = tz.TZDateTime.now(tz.local);
      for (final name in workDays) {
        final wd = _weekdayByArabicName[name.trim()];
        if (wd == null) continue;
        for (final isStart in [true, false]) {
          final hour = isStart ? startHour : endHour;
          var when = tz.TZDateTime(tz.local, now.year, now.month, now.day, hour);
          while (when.weekday != wd || !when.isAfter(now)) {
            when = when.add(const Duration(days: 1));
          }
          await _zonedScheduleWithExactFallback(
            id: _workId(wd, isStart),
            title: isStart ? '⏰ يلا على الشغل' : '🏁 خلصت ساعات الشغل',
            body: isStart
                ? 'ميعاد بداية الشغل دلوقتي. يوم موفق!'
                : 'انتهى يوم الشغل. فاضي تذاكر أو تسجل مصاريف النهاردة؟',
            scheduledDate: when,
            notificationDetails: const NotificationDetails(
              android: AndroidNotificationDetails(
                channelId,
                channelName,
                channelDescription: channelDescription,
                importance: Importance.max,
                priority: Priority.high,
              ),
              iOS: DarwinNotificationDetails(sound: 'default'),
            ),
            payload: isStart ? 'work_start' : 'work_end',
            repeatWeekly: true,
          );
        }
      }
    } catch (e) {
      debugPrint('Error scheduling work shift reminders: $e');
    }
  }

  static int _eventLeadMinutes = 15;

  /// Lead time of the "before" reminder, from the user's setting.
  static void setEventLeadMinutes(int minutes) {
    if (minutes > 0) _eventLeadMinutes = minutes;
  }

  /// Schedule notifications for an event: [_eventLeadMinutes] before + at start time
  static Future<void> scheduleEventNotifications(ParsedEventItem event) async {
    if (kIsWeb) return;
    if (!_isInitialized) await initialize();

    final now = DateTime.now();
    final eventStart = event.startTime;

    // 1. Notification before the event (user-set lead time)
    final lead = _eventLeadMinutes;
    final beforeTime = eventStart.subtract(Duration(minutes: lead));
    if (beforeTime.isAfter(now)) {
      final notifId = (event.id.hashCode.abs() % 100000) * 2;
      try {
        final tzBefore = tz.TZDateTime.from(beforeTime, tz.local);
        await _zonedScheduleWithExactFallback(
          id: notifId,
          title: '⏰ تذكير باقتراب الميعاد: ${event.title}',
          body: 'متبقي $lead دقيقة على موعد: ${event.title} ${event.subjectName != null ? "(${event.subjectName})" : ""}',
          scheduledDate: tzBefore,
          notificationDetails: const NotificationDetails(
            android: AndroidNotificationDetails(
              channelId,
              channelName,
              channelDescription: channelDescription,
              importance: Importance.max,
              priority: Priority.high,
            ),
            iOS: DarwinNotificationDetails(sound: 'default'),
          ),
          payload: 'event_reminder:${event.id}',
        );
      } catch (e) {
        debugPrint('Failed to schedule event lead reminder: $e');
      }
    }

    // 2. Notification at exact start time (or Voice Call trigger)
    if (eventStart.isAfter(now)) {
      final notifId = (event.id.hashCode.abs() % 100000) * 2 + 1;
      final isVoiceCall = event.reminderType == 'voice_call';
      final payload = isVoiceCall
          ? 'voice_call_trigger:${event.id}:${event.title}:${event.instructorOrPlace ?? ""}:${event.category}'
          : 'event_start:${event.id}';

      try {
        final tzStart = tz.TZDateTime.from(eventStart, tz.local);
        await _zonedScheduleWithExactFallback(
          id: notifId,
          title: isVoiceCall ? '📞 مكالمة تذكير: ${event.title}' : '🔔 حان الآن موعد: ${event.title}',
          body: 'بدء الميعاد الآن: ${event.title} ${event.instructorOrPlace != null ? "في ${event.instructorOrPlace}" : ""}',
          scheduledDate: tzStart,
          notificationDetails: const NotificationDetails(
            android: AndroidNotificationDetails(
              channelId,
              channelName,
              channelDescription: channelDescription,
              importance: Importance.max,
              priority: Priority.high,
              fullScreenIntent: true,
            ),
            iOS: DarwinNotificationDetails(sound: 'default'),
          ),
          payload: payload,
        );
      } catch (e) {
        debugPrint('Failed to schedule exact event reminder: $e');
      }
    }
  }

  static int _instantNotifId = 70000;

  /// Show an immediate local notification (used for bank-transaction
  /// suggestions). Never throws.
  static Future<void> showInstant({
    required String title,
    required String body,
    String? payload,
  }) async {
    if (kIsWeb) return;
    if (!_isInitialized) await initialize();
    try {
      await _notifications.show(
        id: _instantNotifId++,
        title: title,
        body: body,
        notificationDetails: const NotificationDetails(
          android: AndroidNotificationDetails(
            channelId,
            channelName,
            channelDescription: channelDescription,
            importance: Importance.max,
            priority: Priority.high,
          ),
          iOS: DarwinNotificationDetails(sound: 'default'),
        ),
        payload: payload,
      );
    } catch (e) {
      debugPrint('showInstant failed: $e');
    }
  }

  /// Schedules the daily review reminder at [hour]:00, or cancels it when
  /// [enabled] is false. Safe to call repeatedly.
  static Future<void> syncNightlyReview({required bool enabled, required int hour}) async {
    if (kIsWeb) return;
    if (!_isInitialized) await initialize();

    const reviewNotifId = 99999;
    try {
      await _notifications.cancel(id: reviewNotifId);
      if (!enabled) return;
      final now = tz.TZDateTime.now(tz.local);
      var scheduledDate = tz.TZDateTime(tz.local, now.year, now.month, now.day, hour.clamp(0, 23), 0);
      if (!scheduledDate.isAfter(now)) {
        scheduledDate = scheduledDate.add(const Duration(days: 1));
      }
      await _notifications.zonedSchedule(
        id: reviewNotifId,
        title: '🌙 مراجعة اليوم في فكرة',
        body: 'هل سجلت حصصك ومواعيد مذاكرتك ومصاريف النهاردة؟ اضغط للتسجيل الصوتي السريع',
        scheduledDate: scheduledDate,
        notificationDetails: const NotificationDetails(
          android: AndroidNotificationDetails(
            channelId,
            channelName,
            channelDescription: channelDescription,
            importance: Importance.high,
            priority: Priority.high,
          ),
          iOS: DarwinNotificationDetails(sound: 'default'),
        ),
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        matchDateTimeComponents: DateTimeComponents.time,
        payload: 'open_voice_quick_add',
      );
    } catch (e) {
      debugPrint('Error scheduling nightly review notification: $e');
    }
  }
}
