import 'dart:convert';
import '../../dated/dated_models.dart';
import '../../medications/models/medication_models.dart';

import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import '../../../core/services/device_timezone.dart';
import 'package:timezone/timezone.dart' as tz;
import '../models/parsed_command_models.dart';
import '../../notifications/notification_permissions.dart';
import '../../../models/kids_models.dart';
import '../../../core/services/alert_sound_service.dart';
import '../../notifications/services/notification_ledger.dart';
import '../../../database/app_database.dart';

class SmartReminderService {
  static final FlutterLocalNotificationsPlugin _notifications = FlutterLocalNotificationsPlugin();
  static bool _isInitialized = false;

  // v2: the sound lives on the channel, and Android freezes a channel's sound
  // once it exists. A new id is the only way to give existing installs the
  // app's own notification sound instead of the phone default.
  static const String channelId = 'fekra_smart_reminders_v2';
  static const String channelName = 'تنبيهات فكرة الذكية';
  static const String channelDescription = 'تنبيهات الجلسات والمذاكرة والمراجعة اليومية';

  /// Global callback handler for notification clicks
  static ValueNotifier<String?> onNotificationPayload = ValueNotifier<String?>(null);

  static Future<void> initialize() async {
    if (_isInitialized) return;
    if (kIsWeb) {
      _isInitialized = true;
      return;
    }

    try {
      await DeviceTimezone.sync();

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
        await AlertSoundService.ensureChannels(_notifications);
      }

      _isInitialized = true;
      debugPrint('SmartReminderService initialized successfully');

      // The nightly review is scheduled from settings (see syncNightlyReview).
    } catch (e) {
      debugPrint('Error initializing SmartReminderService: $e');
    }
  }

  /// Creates the channels for the sound the user just picked, so the next
  /// notification already carries it.
  static Future<void> refreshAlertChannels() async {
    if (!_isInitialized) await initialize();
    await AlertSoundService.ensureChannels(_notifications);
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

  /// True when [hour] falls inside the user's quiet hours.
  static bool inQuietHours(int hour) {
    final start = _quietStart;
    if (start == null || start == _quietEnd) return false;
    return start > _quietEnd
        ? (hour >= start || hour < _quietEnd)
        : (hour >= start && hour < _quietEnd);
  }

  /// Moves a scheduled time out of the quiet-hours window to its end.
  static tz.TZDateTime _applyQuietHours(tz.TZDateTime t) {
    if (!inQuietHours(t.hour)) return t;
    final endHour = _quietEnd;
    var end = tz.TZDateTime(t.location, t.year, t.month, t.day, endHour);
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
    bool keepExactTime = false,
  }) async {
    // Work-shift alarms keep their exact time; quiet hours would shift them.
    if (!repeatWeekly && !keepExactTime) scheduledDate = _applyQuietHours(scheduledDate);
    // أندرويد 12+ مش بيدّي إذن المنبهات الدقيقة تلقائي، وأندرويد 14+ بيديه
    // مقفول افتراضياً. بنسأل قبل ما نجدول ونختار الطريقة المناسبة، بدل ما
    // نرمي استثناء على كل محاولة ونصلّحه. غير دقيق معناها بيوصل، بس ممكن
    // يتأخر دقايق، وده ظاهر في شاشة التشخيص.
    final exactAllowed = await exactAlarmsAllowed();
    if (exactAllowed) {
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
        await NotificationLedger.record(id: id, title: title, at: scheduledDate);
        return;
      } catch (e) {
        debugPrint('Exact schedule failed ($e), falling back to inexactAllowWhileIdle');
        await NotificationLedger.recordError(where: 'جدولة دقيقة: $title', error: e);
      }
    }
    try {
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
      await NotificationLedger.record(id: id, title: title, at: scheduledDate);
    } catch (e2) {
      // فشل الاتنين: التنبيه مش متظبط، والسبب بيتسجل بدل ما يضيع في اللوج.
      debugPrint('Inexact schedule failed too ($e2)');
      await NotificationLedger.forget(id);
      await NotificationLedger.recordError(where: 'جدولة: $title', error: e2);
    }
  }

  /// آخر سبب إن التنبيهات متقفلة، عشان الواجهة تنبّه المستخدم بدل ما الجدولة
  /// تفضل شغالة في الفراغ.
  static final ValueNotifier<String?> blockedNotice = ValueNotifier<String?>(null);

  /// بتتنادى قبل الجدولة. لو النظام قافل التنبيهات بنسجّل السبب وبنبلّغ الواجهة،
  /// وبترجع false. اللي بينادي بيكمّل جدولة عادي، عشان أول ما التنبيهات تفتح
  /// المنبهات تبقى موجودة ومش محتاجة يفتح التطبيق تاني.
  static Future<bool> checkCanNotify({required String where}) async {
    try {
      final allowed = await notificationsAllowed();
      if (allowed) {
        blockedNotice.value = null;
        await NotificationLedger.setBlockedReason(null);
        return true;
      }
      const reason = 'التنبيهات مقفولة للتطبيق من إعدادات الموبايل';
      blockedNotice.value = reason;
      await NotificationLedger.setBlockedReason(reason);
      await NotificationLedger.recordError(where: where, error: reason);
      return false;
    } catch (e) {
      debugPrint('checkCanNotify failed: $e');
      return true;
    }
  }


  // ---- موجز فكرة اليومي ----
  static const String dailyBriefChannelId = 'fekra_daily_brief_v1';
  static const String dailyBriefChannelName = 'موجز فكرة اليومي';
  static const String dailyBriefChannelDescription =
      'موجز الصبح: مواعيدك وفلوسك ومذاكرتك وصلواتك';
  static const int dailyBriefNotificationId = 77001;

  /// إشعار واحد كل يوم في الوقت اللي المستخدم اختاره. بيتكرر يومياً بنفس
  /// الوقت، وبيستخدم نفس بدائل المنبه الدقيق بتاعة تنبيهات فكرة.
  static Future<void> scheduleDailyBrief({
    required bool enabled,
    required int hour,
    required int minute,
    required String preview,
  }) async {
    await initialize();
    if (kIsWeb) return;
    await checkCanNotify(where: 'الموجز اليومي');
    try {
      await _notifications.cancel(id: dailyBriefNotificationId);
      await NotificationLedger.forget(dailyBriefNotificationId);
    } catch (_) {}
    if (!enabled) return;

    final now = tz.TZDateTime.now(tz.local);
    var next = tz.TZDateTime(tz.local, now.year, now.month, now.day, hour, minute);
    if (!next.isAfter(now)) next = next.add(const Duration(days: 1));

    final androidDetails = AndroidNotificationDetails(
      dailyBriefChannelId,
      dailyBriefChannelName,
      channelDescription: dailyBriefChannelDescription,
      importance: Importance.high,
      priority: Priority.high,
      styleInformation: BigTextStyleInformation(preview),
      category: AndroidNotificationCategory.reminder,
    icon: 'ic_stat_mark',
    );
    final details = NotificationDetails(
      android: androidDetails,
      iOS: const DarwinNotificationDetails(),
    );

    final exactAllowed = await exactAlarmsAllowed();
    if (exactAllowed) {
      try {
        await _notifications.zonedSchedule(
          id: dailyBriefNotificationId,
          title: 'موجز فكرة',
          body: preview,
          scheduledDate: next,
          notificationDetails: details,
          androidScheduleMode: AndroidScheduleMode.exactAllowWhileIdle,
          matchDateTimeComponents: DateTimeComponents.time,
          payload: 'daily_brief',
        );
        await NotificationLedger.record(
          id: dailyBriefNotificationId,
          title: 'موجز فكرة',
          at: next,
        );
        return;
      } catch (e) {
        debugPrint('Daily brief exact schedule failed ($e), falling back to inexact');
        await NotificationLedger.recordError(where: 'جدولة الموجز اليومي', error: e);
      }
    }
    try {
      await _notifications.zonedSchedule(
        id: dailyBriefNotificationId,
        title: 'موجز فكرة',
        body: preview,
        scheduledDate: next,
        notificationDetails: details,
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        matchDateTimeComponents: DateTimeComponents.time,
        payload: 'daily_brief',
      );
      await NotificationLedger.record(
        id: dailyBriefNotificationId,
        title: 'موجز فكرة',
        at: next,
      );
    } catch (e2) {
      await NotificationLedger.forget(dailyBriefNotificationId);
      await NotificationLedger.recordError(where: 'جدولة الموجز اليومي', error: e2);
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
        await NotificationLedger.forget(_workId(wd, true));
        await NotificationLedger.forget(_workId(wd, false));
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
                ? 'بدأ وقت الشغل. يوم سعيد!'
                : 'خلص يوم الشغل. تحب تذاكر أو تسجل مصاريف النهاردة؟',
            scheduledDate: when,
            notificationDetails: NotificationDetails(
              android: AndroidNotificationDetails(
                AlertSoundService.notificationChannelId,
                AlertSoundService.notificationChannelName,
                channelDescription: channelDescription,
                importance: Importance.max,
                priority: Priority.high,
                playSound: true,
                sound: RawResourceAndroidNotificationSound(AlertSoundService.soundRaw),
              icon: 'ic_stat_mark',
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
  /// بيلغي تذكيرات ميعاد واحد (اللي قبل الميعاد واللي في وقته).
  static Future<void> cancelEventNotifications(String eventId) async {
    if (kIsWeb || !_isInitialized) return;
    final base = (eventId.hashCode.abs() % 100000) * 2;
    try {
      for (final id in [base, base + 1]) {
        await _notifications.cancel(id: id);
        await NotificationLedger.forget(id);
      }
    } catch (e) {
      debugPrint('cancelEventNotifications failed: $e');
    }
  }

  /// تذكير حصص الأولاد: كل حصة ليها تنبيه أسبوعي قبلها بنص ساعة.
  static Future<void> syncKidLessons({
    required List<KidLesson> lessons,
    required List<Kid> kids,
  }) async {
    if (kIsWeb) return;
    if (!_isInitialized) await initialize();
    const baseId = 93000;
    try {
      for (var i = 0; i < 60; i++) {
        await _notifications.cancel(id: baseId + i);
        await NotificationLedger.forget(baseId + i);
      }
      var i = 0;
      for (final l in lessons) {
        if (i >= 60) break;
        final weekday = weekdayFromArabic(l.day);
        if (weekday == null) continue;
        final kid = kids.where((k) => k.id == l.kidId).toList();
        final kidName = kid.isEmpty ? '' : kid.first.name;
        final now = tz.TZDateTime.now(tz.local);
        var when = tz.TZDateTime(tz.local, now.year, now.month, now.day, l.hour, l.minute);
        while (when.weekday != weekday || !when.isAfter(now)) {
          when = when.add(const Duration(days: 1));
        }
        final lead = when.subtract(const Duration(minutes: 30));
        final fireAt = lead.isAfter(now) ? lead : when;
        final where = [l.teacher, l.place].where((e) => e.trim().isNotEmpty).join(' • ');
        await _zonedScheduleWithExactFallback(
          id: baseId + i++,
          title: '📚 ${l.subject}${kidName.isEmpty ? '' : ' — $kidName'}',
          body: where.isEmpty ? 'الحصة بعد نص ساعة' : '$where، بعد نص ساعة',
          scheduledDate: fireAt,
          notificationDetails: _notifDetails,
          payload: 'kid_lesson:${l.id}',
          repeatWeekly: true,
        );
      }
    } catch (e) {
      debugPrint('syncKidLessons failed: $e');
    }
  }

  static Future<void> scheduleEventNotifications(ParsedEventItem event) async {
    // المستخدم بيعمل تنبيه دلوقتي: ده الوقت الطبيعي لطلب الصلاحيات
    // من النظام لو لسه ناقصة، مرة واحدة.
    unawaited(NotificationPermissions.ensure(isNewReminder: true));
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
        // Study/skill reminders are not urgent: focus mode may defer them.
        final urgent = event.category == 'appointment' || event.category == 'class_lesson';
        final tzBefore = adjustForFocus(tz.TZDateTime.from(beforeTime, tz.local), urgent: urgent);
        await _zonedScheduleWithExactFallback(
          id: notifId,
          title: '⏰ تذكير باقتراب الميعاد: ${event.title}',
          body: 'فاضل $lead دقيقة على ميعاد: ${event.title} ${event.subjectName != null ? "(${event.subjectName})" : ""}',
          scheduledDate: tzBefore,
          notificationDetails: NotificationDetails(
            android: AndroidNotificationDetails(
              AlertSoundService.notificationChannelId,
              AlertSoundService.notificationChannelName,
              channelDescription: channelDescription,
              importance: Importance.max,
              priority: Priority.high,
              playSound: true,
              sound: RawResourceAndroidNotificationSound(AlertSoundService.soundRaw),
            icon: 'ic_stat_mark',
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
          title: isVoiceCall ? '📞 مكالمة تذكير: ${event.title}' : '🔔 دلوقتي ميعاد: ${event.title}',
          body: 'الميعاد بدأ دلوقتي: ${event.title} ${event.instructorOrPlace != null ? "في ${event.instructorOrPlace}" : ""}',
          scheduledDate: tzStart,
          notificationDetails: NotificationDetails(
            android: AndroidNotificationDetails(
              AlertSoundService.notificationChannelId,
              AlertSoundService.notificationChannelName,
              channelDescription: channelDescription,
              importance: Importance.max,
              priority: Priority.high,
              fullScreenIntent: true,
              playSound: true,
              sound: RawResourceAndroidNotificationSound(AlertSoundService.soundRaw),
            icon: 'ic_stat_mark',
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

  // Focus mode: defer non-urgent notifications that would fire during work
  // hours to 30 minutes after work ends.
  static bool _workFocusEnabled = false;
  static int _workStartHour = 9;
  static int _workEndHour = 17;
  static List<String> _workDays = const [];

  static const _dayToWeekday = {
    'الإثنين': 1, 'الاثنين': 1,
    'الثلاثاء': 2,
    'الأربعاء': 3, 'الاربعاء': 3,
    'الخميس': 4,
    'الجمعة': 5,
    'السبت': 6,
    'الأحد': 7, 'الاحد': 7,
  };

  static void setWorkFocus({
    required bool enabled,
    required int workStartHour,
    required int workEndHour,
    required List<String> workDays,
  }) {
    _workFocusEnabled = enabled;
    _workStartHour = workStartHour;
    _workEndHour = workEndHour;
    _workDays = workDays;
  }

  /// When focus mode is on, a non-urgent notification scheduled inside work
  /// hours is moved to 30 minutes after work ends that day.
  static tz.TZDateTime adjustForFocus(tz.TZDateTime when, {bool urgent = false}) {
    if (!_workFocusEnabled || urgent) return when;
    final isWorkDay = _workDays.isEmpty ||
        _workDays.any((d) => _dayToWeekday[d] == when.weekday);
    if (!isWorkDay) return when;
    final inWorkHours = _workStartHour == _workEndHour
        ? false
        : (_workStartHour < _workEndHour
            ? when.hour >= _workStartHour && when.hour < _workEndHour
            : when.hour >= _workStartHour || when.hour < _workEndHour);
    if (inWorkHours) {
      return tz.TZDateTime(
          tz.local, when.year, when.month, when.day, _workEndHour, 30);
    }
    return when;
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
        notificationDetails: NotificationDetails(
          android: AndroidNotificationDetails(
            AlertSoundService.notificationChannelId,
            AlertSoundService.notificationChannelName,
            channelDescription: channelDescription,
            importance: Importance.max,
            priority: Priority.high,
            playSound: true,
            sound: RawResourceAndroidNotificationSound(AlertSoundService.soundRaw),
          icon: 'ic_stat_mark',
          ),
          iOS: DarwinNotificationDetails(sound: 'default'),
        ),
        payload: payload,
      );
    } catch (e) {
      debugPrint('showInstant failed: $e');
    }
  }

  static NotificationDetails get _notifDetails => NotificationDetails(
    android: AndroidNotificationDetails(
      AlertSoundService.notificationChannelId,
      AlertSoundService.notificationChannelName,
      channelDescription: channelDescription,
      importance: Importance.max,
      priority: Priority.high,
      playSound: true,
      sound: RawResourceAndroidNotificationSound(AlertSoundService.soundRaw),
    icon: 'ic_stat_mark',
    ),
    iOS: DarwinNotificationDetails(sound: 'default'),
  );

  /// Subscription radar: for each recurring subscription, notify [daysBefore]
  /// days before its next monthly renewal, at 10:00. Rebuilds the whole set
  /// on every call; pass enabled=false or an empty list to clear.
  static Future<void> syncSubscriptionRadar({
    required bool enabled,
    required int daysBefore,
    required List<({String id, String title, double amount, DateTime nextRenewal})> subs,
  }) async {
    if (kIsWeb) return;
    if (!_isInitialized) await initialize();
    const baseId = 60000;
    try {
      for (var i = 0; i < 20; i++) {
        await _notifications.cancel(id: baseId + i);
      }
      if (!enabled) return;
      final now = DateTime.now();
      var i = 0;
      for (final s in subs.take(20)) {
        final alert = DateTime(s.nextRenewal.year, s.nextRenewal.month,
                s.nextRenewal.day, 10, 0)
            .subtract(Duration(days: daysBefore));
        if (!alert.isAfter(now)) continue;
        await _zonedScheduleWithExactFallback(
          id: baseId + i++,
          title: '📡 رادار الاشتراكات: ${s.title}',
          body:
              'اشتراك ${s.title} (${s.amount.toStringAsFixed(0)} ج.م) هيتجدد بعد $daysBefore أيام. لسه محتاجه؟',
          scheduledDate:
              adjustForFocus(tz.TZDateTime.from(alert, tz.local)),
          notificationDetails: _notifDetails,
          payload: 'sub_radar',
        );
      }
    } catch (e) {
      debugPrint('syncSubscriptionRadar failed: $e');
    }
  }

  /// Monthly salary confirmation: on salaryDay at 12:00, ask whether the
  /// salary landed. Tapping the notification records the income.
  static Future<void> syncSalaryReminder({
    required bool enabled,
    required int salaryDay,
    required double monthlySalary,
    required String currency,
  }) async {
    if (kIsWeb) return;
    if (!_isInitialized) await initialize();
    const salaryNotifId = 61000;
    try {
      await _notifications.cancel(id: salaryNotifId);
      if (!enabled || salaryDay < 1 || monthlySalary <= 0) return;
      final now = DateTime.now();
      var when = DateTime(now.year, now.month, salaryDay.clamp(1, 28), 12, 0);
      if (!when.isAfter(now)) {
        when = DateTime(now.year, now.month + 1, salaryDay.clamp(1, 28), 12, 0);
      }
      await _zonedScheduleWithExactFallback(
        id: salaryNotifId,
        title: '💰 مرتب الشهر نزل؟',
        body:
            'اضغط لتأكيد نزول مرتب ${monthlySalary.toStringAsFixed(0)} $currency وتسجيله في المحفظة',
        scheduledDate: adjustForFocus(tz.TZDateTime.from(when, tz.local)),
        notificationDetails: _notifDetails,
        payload: 'salary_confirm',
      );
    } catch (e) {
      debugPrint('syncSalaryReminder failed: $e');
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
      await NotificationLedger.forget(reviewNotifId);
      if (!enabled) return;
      final now = tz.TZDateTime.now(tz.local);
      var scheduledDate = tz.TZDateTime(tz.local, now.year, now.month, now.day, hour.clamp(0, 23), 0);
      if (!scheduledDate.isAfter(now)) {
        scheduledDate = scheduledDate.add(const Duration(days: 1));
      }
      await _notifications.zonedSchedule(
        id: reviewNotifId,
        title: '🌙 مراجعة اليوم في فكرة',
        body: 'هل سجلت جلساتك ومواعيد مذاكرتك ومصاريف النهاردة؟ اضغط للتسجيل الصوتي السريع',
        scheduledDate: adjustForFocus(scheduledDate),
        notificationDetails: NotificationDetails(
          android: AndroidNotificationDetails(
            AlertSoundService.notificationChannelId,
            AlertSoundService.notificationChannelName,
            channelDescription: channelDescription,
            importance: Importance.high,
            priority: Priority.high,
            playSound: true,
            sound: RawResourceAndroidNotificationSound(AlertSoundService.soundRaw),
          icon: 'ic_stat_mark',
          ),
          iOS: DarwinNotificationDetails(sound: 'default'),
        ),
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        matchDateTimeComponents: DateTimeComponents.time,
        payload: 'open_voice_quick_add',
      );
      await NotificationLedger.record(
        id: reviewNotifId,
        title: 'مراجعة اليوم',
        at: scheduledDate,
      );
    } catch (e) {
      debugPrint('Error scheduling nightly review notification: $e');
      await NotificationLedger.forget(reviewNotifId);
      await NotificationLedger.recordError(where: 'جدولة المراجعة الليلية', error: e);
    }
  }

  /// ورد القرآن: تنبيه يومي واحد في الساعة اللي المستخدم اختارها. الـid بره
  /// كل النطاقات التانية (المراجعة الليلية 99999، الشغل 90000+، الاقتراح 700001)
  /// عشان ما يمسحش تنبيه تاني بالغلط.
  static const int quranWirdNotificationId = 710001;

  static Future<void> syncQuranWirdReminder({
    required bool enabled,
    required int hour,
    required int minute,
    String? body,
  }) async {
    if (kIsWeb) return;
    if (!_isInitialized) await initialize();
    try {
      await _notifications.cancel(id: quranWirdNotificationId);
      await NotificationLedger.forget(quranWirdNotificationId);
      if (!enabled) return;
      final now = tz.TZDateTime.now(tz.local);
      var scheduledDate = tz.TZDateTime(
          tz.local, now.year, now.month, now.day, hour.clamp(0, 23), minute.clamp(0, 59));
      if (!scheduledDate.isAfter(now)) {
        scheduledDate = scheduledDate.add(const Duration(days: 1));
      }
      await _notifications.zonedSchedule(
        id: quranWirdNotificationId,
        title: 'ورد القرآن',
        body: body ?? 'ورد النهاردة مستنيك',
        scheduledDate: adjustForFocus(scheduledDate),
        notificationDetails: NotificationDetails(
          android: AndroidNotificationDetails(
            AlertSoundService.notificationChannelId,
            AlertSoundService.notificationChannelName,
            channelDescription: channelDescription,
            importance: Importance.high,
            priority: Priority.high,
            playSound: true,
            sound: RawResourceAndroidNotificationSound(AlertSoundService.soundRaw),
          ),
          iOS: const DarwinNotificationDetails(sound: 'default'),
        ),
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        matchDateTimeComponents: DateTimeComponents.time,
        payload: 'open_quran_wird',
      );
      await NotificationLedger.record(
        id: quranWirdNotificationId,
        title: 'ورد القرآن',
        at: scheduledDate,
      );
    } catch (e) {
      debugPrint('Error scheduling quran wird notification: $e');
      await NotificationLedger.forget(quranWirdNotificationId);
      await NotificationLedger.recordError(where: 'جدولة ورد القرآن', error: e);
    }
  }

  /// منبه الدوا: تنبيه لكل جرعة، بملء الشاشة، في وقتها بالظبط ومن غير ما
  /// تزحزحه ساعات الهدوء. النطاق 720000+ لوحده عشان مايتعارضش مع أي تنبيه تاني.
  static const int medicationAlarmBaseId = 720000;

  static Future<void> syncMedicationAlarms(List<MedAlarmSpec> alarms) async {
    if (kIsWeb) return;
    if (!_isInitialized) await initialize();
    for (var i = 0; i < 200; i++) {
      final id = medicationAlarmBaseId + i;
      try {
        await _notifications.cancel(id: id);
        await NotificationLedger.forget(id);
      } catch (_) {}
    }
    var index = 0;
    for (final alarm in alarms) {
      if (index >= 200) break;
      final id = medicationAlarmBaseId + index;
      final parts = alarm.time.split(':');
      final hour = (int.tryParse(parts.first) ?? 8).clamp(0, 23);
      final minute = (parts.length > 1 ? int.tryParse(parts[1]) ?? 0 : 0).clamp(0, 59);
      final now = tz.TZDateTime.now(tz.local);
      var when = tz.TZDateTime(tz.local, now.year, now.month, now.day, hour, minute);
      if (!when.isAfter(now)) when = when.add(const Duration(days: 1));
      await _zonedScheduleWithExactFallback(
        id: id,
        title: 'وقت الدوا: ${alarm.name}',
        body: '${alarm.amount} — الساعة ${alarm.time}. اضغط عشان تسجل إنك خدته.',
        scheduledDate: when,
        keepExactTime: true,
        notificationDetails: NotificationDetails(
          android: AndroidNotificationDetails(
            AlertSoundService.notificationChannelId,
            AlertSoundService.notificationChannelName,
            channelDescription: channelDescription,
            importance: Importance.max,
            priority: Priority.max,
            fullScreenIntent: true,
            playSound: true,
            sound: RawResourceAndroidNotificationSound(AlertSoundService.soundRaw),
            icon: 'ic_stat_mark',
          ),
          iOS: const DarwinNotificationDetails(sound: 'default'),
        ),
        payload: 'med_alarm:${alarm.planId}:${alarm.time}',
      );
      index++;
    }
  }

  /// تأجيل جرعة واحدة: تنبيه كمان بعد دقايق محددة، بنفس شكل تنبيه الجرعة.
  static const int medicationSnoozeId = 720900;

  static Future<void> scheduleMedicationSnooze(MedAlarmSpec alarm,
      {int minutes = 10}) async {
    if (kIsWeb) return;
    if (!_isInitialized) await initialize();
    try {
      await _notifications.cancel(id: medicationSnoozeId);
      await NotificationLedger.forget(medicationSnoozeId);
      final now = tz.TZDateTime.now(tz.local);
      final when = now.add(Duration(minutes: minutes));
      await _zonedScheduleWithExactFallback(
        id: medicationSnoozeId,
        title: 'تأجيل دوا: ${alarm.name}',
        body: '${alarm.amount} — كان معاده ${alarm.time}. خده دلوقتي.',
        scheduledDate: when,
        keepExactTime: true,
        notificationDetails: NotificationDetails(
          android: AndroidNotificationDetails(
            AlertSoundService.notificationChannelId,
            AlertSoundService.notificationChannelName,
            channelDescription: channelDescription,
            importance: Importance.max,
            priority: Priority.max,
            fullScreenIntent: true,
            playSound: true,
            sound: RawResourceAndroidNotificationSound(AlertSoundService.soundRaw),
            icon: 'ic_stat_mark',
          ),
          iOS: const DarwinNotificationDetails(sound: 'default'),
        ),
        payload: 'med_alarm:${alarm.planId}:${alarm.time}',
      );
    } catch (e) {
      debugPrint('medication snooze failed: $e');
    }
  }

  /// فلوس النهاردة: تنبيه واحد الصبح بالرقم. الـid 730001 لوحده.
  static const int dailyMoneyAlertId = 730001;

  static Future<void> syncDailyMoneyAlert({
    required bool enabled,
    required int hour,
    required int minute,
    required String body,
  }) async {
    if (kIsWeb) return;
    if (!_isInitialized) await initialize();
    try {
      await _notifications.cancel(id: dailyMoneyAlertId);
      await NotificationLedger.forget(dailyMoneyAlertId);
      if (!enabled) return;
      final now = tz.TZDateTime.now(tz.local);
      var when = tz.TZDateTime(tz.local, now.year, now.month, now.day, hour.clamp(0, 23), minute.clamp(0, 59));
      if (!when.isAfter(now)) when = when.add(const Duration(days: 1));
      await _notifications.zonedSchedule(
        id: dailyMoneyAlertId,
        title: 'فلوس النهاردة',
        body: body,
        scheduledDate: adjustForFocus(when, urgent: true),
        notificationDetails: NotificationDetails(
          android: AndroidNotificationDetails(
            AlertSoundService.notificationChannelId,
            AlertSoundService.notificationChannelName,
            channelDescription: channelDescription,
            importance: Importance.high,
            priority: Priority.high,
            playSound: true,
            sound: RawResourceAndroidNotificationSound(AlertSoundService.soundRaw),
            icon: 'ic_stat_mark',
          ),
          iOS: const DarwinNotificationDetails(sound: 'default'),
        ),
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        matchDateTimeComponents: DateTimeComponents.time,
        payload: 'open_daily_money',
      );
      await NotificationLedger.record(id: dailyMoneyAlertId, title: 'فلوس النهاردة', at: when);
    } catch (e) {
      debugPrint('daily money alert failed: $e');
      await NotificationLedger.forget(dailyMoneyAlertId);
      await NotificationLedger.recordError(where: 'جدولة فلوس النهاردة', error: e);
    }
  }

  /// أذكار الصباح والمساء: تنبيهين في اليوم. النطاق 740001 و740002.
  static const int azkarMorningId = 740001;
  static const int azkarEveningId = 740002;

  static Future<void> syncAzkarReminders({
    required bool morningEnabled,
    required int morningHour,
    required int morningMinute,
    required bool eveningEnabled,
    required int eveningHour,
    required int eveningMinute,
  }) async {
    if (kIsWeb) return;
    if (!_isInitialized) await initialize();
    await _scheduleDaily(
      id: azkarMorningId,
      enabled: morningEnabled,
      hour: morningHour,
      minute: morningMinute,
      title: 'أذكار الصباح',
      body: 'ابدأ يومك بالأذكار، والعداد مستنيك.',
    );
    await _scheduleDaily(
      id: azkarEveningId,
      enabled: eveningEnabled,
      hour: eveningHour,
      minute: eveningMinute,
      title: 'أذكار المساء',
      body: 'وقت أذكار المساء، كمّل اللي فاضل.',
    );
  }

  static Future<void> _scheduleDaily({
    required int id,
    required bool enabled,
    required int hour,
    required int minute,
    required String title,
    required String body,
  }) async {
    try {
      await _notifications.cancel(id: id);
      await NotificationLedger.forget(id);
      if (!enabled) return;
      final now = tz.TZDateTime.now(tz.local);
      var when = tz.TZDateTime(
          tz.local, now.year, now.month, now.day, hour.clamp(0, 23), minute.clamp(0, 59));
      if (!when.isAfter(now)) when = when.add(const Duration(days: 1));
      await _notifications.zonedSchedule(
        id: id,
        title: title,
        body: body,
        scheduledDate: when,
        notificationDetails: NotificationDetails(
          android: AndroidNotificationDetails(
            AlertSoundService.notificationChannelId,
            AlertSoundService.notificationChannelName,
            channelDescription: channelDescription,
            importance: Importance.defaultImportance,
            priority: Priority.defaultPriority,
            playSound: true,
            sound: RawResourceAndroidNotificationSound(AlertSoundService.soundRaw),
            icon: 'ic_stat_mark',
          ),
          iOS: const DarwinNotificationDetails(sound: 'default'),
        ),
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        matchDateTimeComponents: DateTimeComponents.time,
        payload: 'open_azkar',
      );
      await NotificationLedger.record(id: id, title: title, at: when);
    } catch (e) {
      debugPrint('azkar reminder failed: $e');
      await NotificationLedger.forget(id);
      await NotificationLedger.recordError(where: 'جدولة $title', error: e);
    }
  }

  /// وقت الشاشة: تنبيه واحد بالليل بيفتح شاشة المقارنة. الـid 750001.
  static const int screenTimeAlertId = 750001;

  static Future<void> syncScreenTimeReminder({
    required bool enabled,
    required int hour,
  }) async {
    if (kIsWeb) return;
    if (!_isInitialized) await initialize();
    try {
      await _notifications.cancel(id: screenTimeAlertId);
      await NotificationLedger.forget(screenTimeAlertId);
      if (!enabled) return;
      final now = tz.TZDateTime.now(tz.local);
      var when = tz.TZDateTime(tz.local, now.year, now.month, now.day, hour.clamp(0, 23), 0);
      if (!when.isAfter(now)) when = when.add(const Duration(days: 1));
      await _notifications.zonedSchedule(
        id: screenTimeAlertId,
        title: 'وقت الشاشة',
        body: 'شوف قعدت كام على الموبايل النهاردة، وفاضل إيه من خطتك.',
        scheduledDate: when,
        notificationDetails: NotificationDetails(
          android: AndroidNotificationDetails(
            AlertSoundService.notificationChannelId,
            AlertSoundService.notificationChannelName,
            channelDescription: channelDescription,
            importance: Importance.defaultImportance,
            priority: Priority.defaultPriority,
            playSound: true,
            sound: RawResourceAndroidNotificationSound(AlertSoundService.soundRaw),
            icon: 'ic_stat_mark',
          ),
          iOS: const DarwinNotificationDetails(sound: 'default'),
        ),
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        matchDateTimeComponents: DateTimeComponents.time,
        payload: 'open_screen_time',
      );
      await NotificationLedger.record(id: screenTimeAlertId, title: 'وقت الشاشة', at: when);
    } catch (e) {
      debugPrint('screen time reminder failed: $e');
      await NotificationLedger.forget(screenTimeAlertId);
      await NotificationLedger.recordError(where: 'جدولة وقت الشاشة', error: e);
    }
  }

  /// تنبيهات الفواتير والأوراق والمناسبات: تنبيه واحد قبل الموعد بيومين،
  /// للنطاق 760000+.
  static const int datedReminderBaseId = 760000;

  static Future<void> syncDatedReminders(List<DatedItem> items) async {
    if (kIsWeb) return;
    if (!_isInitialized) await initialize();
    for (var i = 0; i < 100; i++) {
      try {
        await _notifications.cancel(id: datedReminderBaseId + i);
        await NotificationLedger.forget(datedReminderBaseId + i);
      } catch (_) {}
    }
    final now = DateTime.now();
    final upcoming = items
        .where((i) => !i.done && i.daysLeft(now) >= 0 && i.daysLeft(now) <= 60)
        .toList()
      ..sort((a, b) => a.date.compareTo(b.date));
    var index = 0;
    for (final item in upcoming) {
      if (index >= 100) break;
      final id = datedReminderBaseId + index;
      final at = DateTime(item.date.year, item.date.month, item.date.day, 9)
          .subtract(const Duration(days: 2));
      if (!at.isAfter(now)) continue;
      final when = tz.TZDateTime.from(at, tz.local);
      await _zonedScheduleWithExactFallback(
        id: id,
        title: 'قرب ميعاد: ${item.title}',
        body: 'باقي يومين على ${item.title}.',
        scheduledDate: when,
        notificationDetails: NotificationDetails(
          android: AndroidNotificationDetails(
            AlertSoundService.notificationChannelId,
            AlertSoundService.notificationChannelName,
            channelDescription: channelDescription,
            importance: Importance.high,
            priority: Priority.high,
            playSound: true,
            sound: RawResourceAndroidNotificationSound(AlertSoundService.soundRaw),
            icon: 'ic_stat_mark',
          ),
          iOS: const DarwinNotificationDetails(sound: 'default'),
        ),
        payload: 'open_dated',
      );
      index++;
    }
  }

  // Gap suggestion: one evening alert that names tomorrow's free stretch.
  // The body and the slot it offers are computed by GapSuggestionService from
  // work hours, appointments, quiet hours and prayer times, then handed here;
  // tapping it adds the session (see the gap_suggest payload in main).
  // Outside every other id space in the app: events use (hash % 100000) * 2,
  // voice calls * 3 + 7, radar 60000+, instant 70000+, work shifts 90000+ and
  // the nightly review 99999. A shared id would silently overwrite one alert
  // with another.
  static const int _gapSuggestId = 700001;

  static Future<void> syncGapSuggestion({
    required bool enabled,
    required DateTime fireAt,
    DateTime? sessionStart,
    DateTime? sessionEnd,
    String title = '📅 فراغ بكرة في فكرتك',
    String body = '',
    String sessionTitle = '',
  }) async {
    if (kIsWeb) return;
    if (!_isInitialized) await initialize();
    try {
      await _notifications.cancel(id: _gapSuggestId);
      if (!enabled || sessionStart == null || sessionEnd == null) return;
      final when = tz.TZDateTime.from(fireAt, tz.local);
      if (!when.isAfter(tz.TZDateTime.now(tz.local))) return;
      // Quiet hours are respected by not asking at all, not by moving the
      // question to the morning, where "tomorrow" would name the wrong day.
      if (inQuietHours(when.hour)) return;
      await _zonedScheduleWithExactFallback(
        id: _gapSuggestId,
        title: title,
        body: body,
        scheduledDate: when,
        notificationDetails: _notifDetails,
        payload: 'gap_suggest:${jsonEncode({
          's': sessionStart.toIso8601String(),
          'e': sessionEnd.toIso8601String(),
          't': sessionTitle,
        })}',
      );
    } catch (e) {
      debugPrint('syncGapSuggestion failed: $e');
    }
  }

  // ---------------------------------------------------------------------------
  // Notification health: the states that decide whether an alert can arrive
  // while the app is closed, plus a real background test.
  // ---------------------------------------------------------------------------

  static AndroidFlutterLocalNotificationsPlugin? _android() {
    if (kIsWeb) return null;
    try {
      return _notifications.resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin>();
    } catch (_) {
      return null;
    }
  }

  /// Whether the OS will show our notifications at all (Android 13+ permission).
  static Future<bool> notificationsAllowed() async {
    if (!_isInitialized) await initialize();
    final p = _android();
    if (p == null) return true;
    try {
      return await p.areNotificationsEnabled() ?? true;
    } catch (_) {
      return true;
    }
  }

  /// Whether reminders may use exact alarms. Without it they still fire, but
  /// the system is free to delay them.
  /// هل إشعارات التطبيق مفعّلة على مستوى النظام؟
  static Future<bool> notificationsEnabled() async {
    try {
      if (!_isInitialized) await initialize();
      final android = _notifications
          .resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();
      if (android == null) return true;
      return await android.areNotificationsEnabled() ?? false;
    } catch (e) {
      debugPrint('notificationsEnabled check failed: $e');
      return false;
    }
  }

  /// نافذة النظام لإذن الإشعارات.
  static Future<void> requestNotificationPermission() async {
    try {
      if (!_isInitialized) await initialize();
      final android = _notifications
          .resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();
      await android?.requestNotificationsPermission();
    } catch (e) {
      debugPrint('requestNotificationPermission failed: $e');
    }
  }

  static Future<bool> exactAlarmsAllowed() async {
    if (!_isInitialized) await initialize();
    final p = _android();
    if (p == null) return true;
    try {
      return await p.canScheduleExactNotifications() ?? true;
    } catch (_) {
      return true;
    }
  }

  /// How many alerts are actually armed with the system right now.
  static Future<int> pendingAlertCount() async {
    if (!_isInitialized) await initialize();
    try {
      return (await _notifications.pendingNotificationRequests()).length;
    } catch (_) {
      return 0;
    }
  }

  /// بيطلب إذن التنبيهات بس، من غير ما يفتح إعدادات المنبهات الدقيقة، عشان
  /// خطوات أول تشغيل تفضل بالترتيب اللي المستخدم شايفه.
  static Future<bool> requestNotificationsOnly() async {
    if (!_isInitialized) await initialize();
    final p = _android();
    if (p == null) return true;
    try {
      await p.requestNotificationsPermission();
    } catch (e) {
      debugPrint('requestNotificationsPermission failed: $e');
    }
    return notificationsAllowed();
  }

  /// Asks for the notification permission and exact alarms, then reports the
  /// state that matters: can a notification be shown at all.
  static Future<bool> requestAlertPermissions() async {
    await ensureExactAndFullScreenPermissions();
    return notificationsAllowed();
  }

  /// A real alarm [after] from now, posted by the system even if the app is
  /// killed in the meantime. This is the only honest test of background
  /// delivery: schedule it, close the app completely, wait, see if it lands.
  static Future<void> scheduleTestAlert({Duration after = const Duration(seconds: 60)}) async {
    if (kIsWeb) return;
    if (!_isInitialized) await initialize();
    final when = tz.TZDateTime.now(tz.local).add(after);
    await _zonedScheduleWithExactFallback(
      id: 990011,
      title: '🔔 تجربة إشعار فكرة',
      body: 'لو وصلك ده والتطبيق مقفول، يبقى الإشعارات شغالة بره التطبيق.',
      scheduledDate: when,
      notificationDetails: _notifDetails,
      payload: 'test_alert',
    );
  }

  /// Re-arms every upcoming event. Reminders are otherwise only scheduled at
  /// the moment they are created, so events made in an earlier install (or
  /// whose alarm the system dropped) would never ring again.
  /// [wallStartById] holds the start time each event shows in the app (local
  /// wall time). The database keeps absolute instants, which move by the zone
  /// offset after travel, so the app's own time wins when it has one.
  static Future<int> rescheduleUpcomingEvents(AppDatabase db,
      {Map<String, DateTime> wallStartById = const {}}) async {
    if (kIsWeb) return 0;
    if (!_isInitialized) await initialize();
    try {
      final all = await db.select(db.eventsTable).get();
      final now = DateTime.now();
      DateTime startOf(dynamic r) => wallStartById[r.id] ?? r.startTime;
      final rows = all
          .where((r) => !r.isCompleted && startOf(r).isAfter(now))
          .take(200)
          .toList();
      var armed = 0;
      for (final r in rows) {
        await scheduleEventNotifications(ParsedEventItem(
          id: r.id,
          title: r.title,
          category: r.category,
          subjectName: r.subjectName,
          instructorOrPlace: r.instructorOrPlace,
          startTime: startOf(r),
          durationMinutes: r.endTime.difference(r.startTime).inMinutes,
          reminderType: r.reminderType,
        ));
        armed++;
      }
      debugPrint('rescheduleUpcomingEvents armed $armed reminder(s)');
      return armed;
    } catch (e) {
      debugPrint('rescheduleUpcomingEvents failed: $e');
      return 0;
    }
  }
}
