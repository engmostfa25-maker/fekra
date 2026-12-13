import 'package:adhan/adhan.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:geolocator/geolocator.dart';
import '../../../core/services/device_timezone.dart';
import 'package:timezone/timezone.dart' as tz;
import '../models/muslim_settings_model.dart';
import '../../../core/services/alert_sound_service.dart';
import 'adhan_service.dart';
import '../../notifications/services/notification_ledger.dart';
import '../../ai_router/services/smart_reminder_service.dart';

class PrayerTimeService {
  static final FlutterLocalNotificationsPlugin _notifications = FlutterLocalNotificationsPlugin();

  static const String prayerChannelId = 'fekra_prayer_times_channel_v2';
  static const String prayerChannelName = 'مواقيت الصلاة والأذان (فكرة)';
  static const String prayerChannelDesc = 'تنبيهات ومواقيت الصلوات الخمس في تطبيق فكرة';

  /// Calculate prayer times for any given date offline
  static DailyPrayerTimes calculateForDate(DateTime date, MuslimSettings settings) {
    final coordinates = Coordinates(settings.latitude, settings.longitude);
    final methodOption = CalculationMethodOption.getByKey(settings.calculationMethodKey);
    final params = methodOption.method.getParameters();

    if (settings.madhab == 'hanafi') {
      params.madhab = Madhab.hanafi;
    } else {
      params.madhab = Madhab.shafi;
    }

    final dateComponents = DateComponents.from(date);
    final prayerTimes = PrayerTimes(coordinates, dateComponents, params);

    return DailyPrayerTimes(
      date: date,
      fajr: prayerTimes.fajr.toLocal(),
      sunrise: prayerTimes.sunrise.toLocal(),
      dhuhr: prayerTimes.dhuhr.toLocal(),
      asr: prayerTimes.asr.toLocal(),
      maghrib: prayerTimes.maghrib.toLocal(),
      isha: prayerTimes.isha.toLocal(),
    );
  }

  /// Calculate today's prayer times offline
  static DailyPrayerTimes calculateToday(MuslimSettings settings) {
    return calculateForDate(DateTime.now(), settings);
  }

  /// Request GPS Location and detect closest city or coordinates
  static Future<MuslimSettings?> detectLocation(MuslimSettings currentSettings) async {
    try {
      bool serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) {
        debugPrint('Location services are disabled.');
        return null;
      }

      LocationPermission permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
        if (permission == LocationPermission.denied) {
          debugPrint('Location permission denied.');
          return null;
        }
      }

      if (permission == LocationPermission.deniedForever) {
        debugPrint('Location permission permanently denied.');
        return null;
      }

      final position = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.medium,
          timeLimit: Duration(seconds: 8),
        ),
      );

      // Find closest city preset to give a human readable name
      CityPreset closestCity = CityPreset.presets.first;
      double minDistance = double.infinity;

      for (final preset in CityPreset.presets) {
        final dist = Geolocator.distanceBetween(
          position.latitude,
          position.longitude,
          preset.latitude,
          preset.longitude,
        );
        if (dist < minDistance) {
          minDistance = dist;
          closestCity = preset;
        }
      }

      String detectedName = closestCity.name;
      // If within 30km, use the preset name; otherwise display coordinates
      if (minDistance > 45000) {
        detectedName = 'موقعي الحالي (قرب ${closestCity.name})';
      }

      return currentSettings.copyWith(
        latitude: position.latitude,
        longitude: position.longitude,
        cityName: detectedName,
        calculationMethodKey: closestCity.defaultMethod,
        locationSource: 'gps',
      );
    } catch (e) {
      debugPrint('Error detecting location: $e');
      return null;
    }
  }

  /// Check if an event overlaps with a prayer time window (default 15 minutes buffer)
  static PrayerConflictResult? checkPrayerConflict({
    required DateTime startTime,
    required DateTime endTime,
    required MuslimSettings settings,
    int bufferMinutes = 15,
  }) {
    if (!settings.isEnabled || !settings.enableConflictProtection) return null;

    final prayers = calculateForDate(startTime, settings);

    for (final p in prayers.mandatoryPrayers) {
      final prayerWindowStart = p.time.subtract(Duration(minutes: bufferMinutes));
      final prayerWindowEnd = p.time.add(Duration(minutes: bufferMinutes));

      // Overlap condition: event start is before window end, and event end is after window start
      final isOverlapping = startTime.isBefore(prayerWindowEnd) && endTime.isAfter(prayerWindowStart);

      if (isOverlapping) {
        return PrayerConflictResult(
          prayerName: p.arabicName,
          prayerTime: p.time,
          message: 'تنبيه: الموعد يتعارض مع وقت ${p.arabicName} (${p.formattedTime})',
        );
      }
    }

    return null;
  }

  static bool _isInitialized = false;

  static Future<void> initialize() async {
    if (_isInitialized) return;
    try {
      try {
        await DeviceTimezone.sync();
      } catch (tzErr) {
        debugPrint('Timezone init notice: $tzErr');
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
      await _notifications.initialize(settings: initSettings);
      _isInitialized = true;
    } catch (e) {
      debugPrint('Prayer notification init warning: $e');
    }
  }

  /// أول id لتنبيهات الصلاة. كل صلاة بتاخد واحد، فالمدى كله
  /// [_prayerNotifBaseId, _prayerNotifBaseId + ٥ × أفق الأيام].
  static const int _prayerNotifBaseId = 50000;

  /// أفق التسليح: التنبيهات والأذان بيتظبطوا ٩٠ يوم قدام، فلو المستخدم قفل
  /// التطبيق شهور لسه في حاجة بتضرب. قبل كده كان ١٤ يوم.
  static const int _prayerHorizonDays = 90;

  /// سقف أندرويد: ٥٠٠ منبه لكل تطبيق. تجاوزه بيرمي استثناء من AlarmManager
  /// والمنبهات اللي بعده مب تتظبطش خالص، يعني الأذان نفسه هو اللي يقع. فكل
  /// نافذة جدولة هنا بتتحسب من السقف ده، مش رقم مخمّن.
  static const int _androidAlarmCap = 500;

  /// محجوز لباقي التطبيق: دروس ٦٠ (93000)، اشتراكات ٢٠ (60000)، تذكيرات
  /// ومواعيد تانية.
  static const int _otherAlarmsReserved = 100;

  /// منبهات الأذان في أندرويد: AdhanScheduler.MAX_ALARMS = ١٥٠ مزروعين،
  /// والباقي بيتزرع مع كل ضربة أذان، فالمدى الفعلي هو المخزّن (٩٠ يوم).
  static const int _adhanArmedSlots = 150;

  /// كام يوم تنبيهات عادية (flutter_local_notifications) ينفع يتظبطوا في
  /// النظام من غير ما نعدّي السقف. التنبيهات دي مبتتجدّدش والتطبيق مقفول،
  /// فمداها هو اللي بيتحسب؛ الأذان بيكمّل بالضربات.
  static int _notificationWindowDays(MuslimSettings settings) =>
      notificationWindowDays(adhanSound: settings.enableAdhanSound);

  /// نفس الحساب، مكشوف للاختبار: كام يوم تنبيهات عادية ينفعوا من غير ما
  /// نعدّي سقف المنبهات في أندرويد.
  static int notificationWindowDays({required bool adhanSound}) {
    final free =
        _androidAlarmCap - _otherAlarmsReserved - (adhanSound ? _adhanArmedSlots : 0);
    final days = free ~/ 5;
    return days < _prayerHorizonDays ? days : _prayerHorizonDays;
  }

  /// أعلى رقم id ممكن يكون مستخدم في تنبيهات الصلاة.
  static int get lastPrayerNotificationId =>
      _prayerNotifBaseId + _prayerHorizonDays * 5;

  /// أسباب "مفيش حاجة متظبطة" اللي بتتسجل في الدفتر عشان تبان في التشخيص.
  static const String _prayerOffReason = 'مواقيت الصلاة متوقفة من إعدادات التطبيق';
  static const String _prayerAlertsOffReason = 'تنبيهات الصلاة متوقفة من إعدادات التطبيق';

  /// لو آخر خطأ مسجل هو "متوقفة من الإعدادات" والتظبيط رجع شغال، بنشيله.
  static Future<void> _clearPrayerOffReason() async {
    try {
      final last = await NotificationLedger.lastError();
      if (last == null) return;
      if (last.message == _prayerOffReason ||
          last.message == _prayerAlertsOffReason) {
        await NotificationLedger.clearError();
      }
    } catch (e) {
      debugPrint('clearPrayerOffReason failed: $e');
    }
  }

  /// Schedule local notifications for today's prayers
  static Future<void> schedulePrayerNotifications(MuslimSettings settings) async {
    if (!settings.isEnabled || !settings.enablePrayerNotifications) {
      // القسم نفسه أو تنبيهاته مقفولة: مفيش تنبيهات صلاة ولا منبهات أذان
      // بتتظبط، والسبب كان مستخبي. بنسجله في الدفتر قبل الإلغاء.
      await NotificationLedger.recordError(
        where: 'مواقيت الصلاة',
        error: settings.isEnabled ? _prayerAlertsOffReason : _prayerOffReason,
      );
      await cancelPrayerNotifications();
      return;
    }
    await _clearPrayerOffReason();

    try {
      await initialize();
      await SmartReminderService.checkCanNotify(where: 'مواقيت الصلاة');
      final now = DateTime.now();
      final combinedList = <PrayerItem>[];
      for (var d = 0; d < _prayerHorizonDays; d++) {
        combinedList.addAll(
          calculateForDate(now.add(Duration(days: d)), settings).mandatoryPrayers,
        );
      }
      // تنبيهات flutter بتقعد في النظام لحد ما تضرب، وكل واحد منهم منبه في
      // AlarmManager. فبنسيب للأذان وللمهام مساحتهم، والباقي للتنبيهات.
      final notifDays = _notificationWindowDays(settings);
      final notifList = combinedList.take(notifDays * 5).toList();
      debugPrint('Prayer window: horizon $_prayerHorizonDays d, notifications $notifDays d');

      int baseId = _prayerNotifBaseId;
      var armedPrayers = 0;
      // إذن المنبهات الدقيقة بيتسأل مرة واحدة قبل الدفعة، مش ٧٠ مرة.
      final exactAllowed = await SmartReminderService.exactAlarmsAllowed();
      for (final p in notifList) {
        baseId++;
        final scheduledTime = p.time.subtract(Duration(minutes: settings.reminderMinutesBefore));

        if (!scheduledTime.isAfter(now)) continue;
        tz.Location loc;
        try {
          loc = tz.local;
        } catch (_) {
          loc = tz.UTC;
        }
        final tzTime = tz.TZDateTime.from(scheduledTime, loc);
        final title = settings.reminderMinutesBefore > 0
            ? '⏰ اقتراب موعد ${p.arabicName}'
            : '🕌 حان الآن موعد ${p.arabicName}';
        final body = settings.reminderMinutesBefore > 0
            ? 'متبقي ${settings.reminderMinutesBefore} دقائق على وقت ${p.arabicName} بتوقيت ${settings.cityName}'
            : 'الله أكبر الله أكبر.. حان الآن وقت ${p.arabicName} بتوقيت ${settings.cityName}';
        final details = NotificationDetails(
          android: AndroidNotificationDetails(
            AlertSoundService.prayerChannelId,
            AlertSoundService.prayerChannelName,
            channelDescription: prayerChannelDesc,
            importance: Importance.max,
            priority: Priority.high,
            enableVibration: true,
            sound: RawResourceAndroidNotificationSound(AlertSoundService.soundRaw),
            playSound: true,
          icon: 'ic_stat_mark',
          ),
          iOS: DarwinNotificationDetails(
            sound: 'default',
          ),
        );

        // كل صلاة لوحدها: فشل واحدة مكانش لازم يمنع الـ٦٩ اللي بعدها، ولا
        // يمنع منبهات الأذان اللي تحت خالص. ده كان السبب إن مفيش حاجة تتظبط.
        final mode = exactAllowed
            ? AndroidScheduleMode.exactAllowWhileIdle
            : AndroidScheduleMode.inexactAllowWhileIdle;
        try {
          await _notifications.zonedSchedule(
            id: baseId,
            title: title,
            body: body,
            scheduledDate: tzTime,
            notificationDetails: details,
            androidScheduleMode: mode,
            payload: 'prayer_time:${p.key}',
          );
          armedPrayers++;
          await NotificationLedger.record(id: baseId, title: title, at: tzTime);
        } catch (e) {
          if (!exactAllowed) {
            // مفيش إذن منبهات دقيقة، والجدولة غير الدقيقة نفسها فشلت.
            await NotificationLedger.forget(baseId);
            await NotificationLedger.recordError(
              where: 'جدولة صلاة ${p.arabicName}',
              error: e,
            );
          } else {
            try {
              await _notifications.zonedSchedule(
                id: baseId,
                title: title,
                body: body,
                scheduledDate: tzTime,
                notificationDetails: details,
                androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
                payload: 'prayer_time:${p.key}',
              );
              armedPrayers++;
              await NotificationLedger.record(id: baseId, title: title, at: tzTime);
              await NotificationLedger.recordError(
                where: 'جدولة صلاة ${p.arabicName} (مش دقيقة)',
                error: e,
              );
            } catch (e2) {
              await NotificationLedger.forget(baseId);
              await NotificationLedger.recordError(
                where: 'جدولة صلاة ${p.arabicName}',
                error: e2,
              );
            }
          }
        }
      }
      debugPrint('Prayer notifications armed: $armedPrayers of ${notifList.length}');
      // الأذان الصوتي الكامل: نفس المواعيد، بس منبه بيفتح خدمة الصوت عشان
      // التسجيل يشتغل والتطبيق مقفول. لو المستخدم قافله، بنشيل أي منبه قديم.
      // الأذان الصوتي بيحاول لوحده: أي فشل في الإشعارات فوق مينفعش يمنعه.
      try {
        if (settings.enableAdhanSound) {
          // إذن المنبهات الدقيقة بيتطلب في اللحظة اللي بيهم فيها: أول ما الأذان
          // يتفعّل وهو مش مسموح. قبل كده كان بيتطلب من مفتاح المكالمات أو من صف
          // في الإعدادات بس، فالمنبهات كانت بتتأجل من غير ما حد ياخد باله.
          if (!await SmartReminderService.exactAlarmsAllowed()) {
            await AdhanAudioService.requestExactAlarmPermission();
          }
          await AdhanAudioService.setRespectSilent(settings.adhanRespectSilent);
          final alarms = <AdhanAlarm>[
            for (final p in combinedList)
              if (p.time.isAfter(now)) AdhanAlarm(at: p.time, key: p.key, name: p.arabicName),
          ];
          final armed = await AdhanAudioService.schedule(alarms);
          debugPrint('Scheduled $armed adhan alarms for ${settings.cityName}');
          if (armed == 0 && alarms.isNotEmpty) {
            await NotificationLedger.recordError(
              where: 'منبهات الأذان',
              error: 'مفيش منبه اتظبط من ${alarms.length} ميعاد',
            );
          }
        } else {
          await AdhanAudioService.cancel();
        }
      } catch (e) {
        debugPrint('Adhan alarms failed: $e');
        await NotificationLedger.recordError(where: 'منبهات الأذان', error: e);
      }
      debugPrint('Scheduled prayer notifications successfully for ${settings.cityName}');
    } catch (e) {
      debugPrint('Failed to schedule prayer notifications: $e');
    }
  }

  /// Cancel all scheduled prayer notifications
  static Future<void> cancelPrayerNotifications() async {
    try {
      await initialize();
      // المدى كله اللي ممكن يكون اتظبط في أي وقت، مش ١٢٠ id بس: كان فيه
      // تنبيهات بتفضل متظبطة بعد الإلغاء لأن المدى مكانش بيغطيها.
      final last = _prayerNotifBaseId + _prayerHorizonDays * 5;
      for (int i = _prayerNotifBaseId; i <= last; i++) {
        await _notifications.cancel(id: i);
        await NotificationLedger.forget(i);
      }
      await AdhanAudioService.cancel();
    } catch (e) {
      debugPrint('Error canceling prayer notifications: $e');
    }
  }
}

class PrayerConflictResult {
  final String prayerName;
  final DateTime prayerTime;
  final String message;

  const PrayerConflictResult({
    required this.prayerName,
    required this.prayerTime,
    required this.message,
  });
}
