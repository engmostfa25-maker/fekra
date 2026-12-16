import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/utils/platform_settings.dart';
import '../ai_router/services/smart_reminder_service.dart';

/// طلب صلاحيات التنبيهات من النظام نفسه، من غير أي شاشة من عندنا.
///
/// القاعدة: كل صلاحية تتطلب مرة واحدة في اللحظة اللي ليها معنى (أول تنبيه
/// بيعمله المستخدم أو أول فتح والتطبيق فيه تنبيهات). لو رفض، بنسأله مرة
/// تانية واحدة بس في تنبيه جديد، وبعدها مبنزنش عليه.
class NotificationPermissions {
  NotificationPermissions._();

  static const _askedExact = 'fekra_asked_exact_alarm_v1';
  static const _askedBattery = 'fekra_asked_battery_v1';
  static const _notifDenied = 'fekra_notif_denied_v1';

  /// هل المفروض نسأل دلوقتي؟ الحساب نقي عشان يتختبر.
  static bool shouldAsk({
    required bool alreadyAsked,
    required bool granted,
    required bool isNewReminder,
    required bool deniedBefore,
  }) {
    if (granted) return false;
    if (!alreadyAsked) return true;
    // اتسأل قبل كده ورفض: فرصة تانية واحدة بس، ولما يعمل تنبيه جديد.
    if (deniedBefore && isNewReminder) return true;
    return false;
  }

  /// بيتنادى من أي مكان بيعمل تنبيه (أو من فتح التطبيق لو فيه تنبيهات).
  /// [isNewReminder] بيفرق بين فتح عادي و«المستخدم لسه بيعمل تنبيه».
  static Future<void> ensure({required bool isNewReminder}) async {
    if (kIsWeb) return;
    if (Platform.environment['FLUTTER_TEST'] == 'true') return;
    try {
      final prefs = await SharedPreferences.getInstance();
      await SmartReminderService.initialize();

      // ١) إشعارات التطبيق: نافذة النظام، مرة عند أول تنبيه.
      final notified = await SmartReminderService.notificationsEnabled();
      final deniedBefore = prefs.getBool(_notifDenied) ?? false;
      final askedNotif = prefs.getBool('fekra_asked_notif_v1') ?? false;
      if (shouldAsk(
        alreadyAsked: askedNotif,
        granted: notified,
        isNewReminder: isNewReminder,
        deniedBefore: deniedBefore,
      )) {
        await SmartReminderService.requestNotificationPermission();
        await prefs.setBool('fekra_asked_notif_v1', true);
        final nowEnabled = await SmartReminderService.notificationsEnabled();
        if (!nowEnabled) await prefs.setBool(_notifDenied, true);
      }

      // ٢) المنبهات الدقيقة: نافذة النظام، مرة واحدة وخلاص.
      final exact = await SmartReminderService.exactAlarmsAllowed();
      final askedExact = prefs.getBool(_askedExact) ?? false;
      if (!exact && !askedExact) {
        await prefs.setBool(_askedExact, true);
        await PlatformSettings.openExactAlarmSettings('com.fekra.app');
      }

      // ٣) استثناء البطارية: نافذة النظام، مرة واحدة وخلاص.
      final exempt = await PlatformSettings.isIgnoringBatteryOptimizations();
      final askedBattery = prefs.getBool(_askedBattery) ?? false;
      if (!exempt && !askedBattery) {
        await prefs.setBool(_askedBattery, true);
        await PlatformSettings.requestBatteryExemption('com.fekra.app');
      }
    } catch (e) {
      debugPrint('NotificationPermissions.ensure failed: $e');
    }
  }
}
