import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

import '../../core/utils/platform_settings.dart';
import '../ai_router/services/smart_reminder_service.dart';

/// حالات النظام اللي بتوقف التنبيهات والتطبيق مقفول.
enum NotifBlocker {
  /// إشعارات التطبيق نفسها مقفولة من إعدادات أندرويد.
  notificationsOff,

  /// إذن المنبهات الدقيقة مش متفعّل (أندرويد ١٢+): التنبيه بيتأخر أو مايجيش.
  exactAlarmsOff,

  /// التطبيق مستثنى من تحسين البطارية؟ لأ. ده اللي بيقتل التنبيهات على
  /// أجهزة Infinix/Tecno/Xiaomi.
  batteryOptimized,
}

/// نتيجة الفحص: إيه اللي ناقص فعلًا دلوقتي، مش المفروض.
@immutable
class NotificationReadiness {
  const NotificationReadiness({
    required this.notificationsEnabled,
    required this.exactAlarms,
    required this.batteryExempt,
  });

  final bool notificationsEnabled;
  final bool exactAlarms;
  final bool batteryExempt;

  /// الحالات الناقصة بالترتيب اللي المفروض المستخدم يمشي عليه.
  List<NotifBlocker> get blockers => blockersFor(
        notificationsEnabled: notificationsEnabled,
        exactAlarms: exactAlarms,
        batteryExempt: batteryExempt,
      );

  bool get ready => blockers.isEmpty;

  /// الحساب نفسه منفصل عن قراءة النظام عشان يتختبر من غير جهاز.
  static List<NotifBlocker> blockersFor({
    required bool notificationsEnabled,
    required bool exactAlarms,
    required bool batteryExempt,
  }) =>
      [
        if (!notificationsEnabled) NotifBlocker.notificationsOff,
        if (!exactAlarms) NotifBlocker.exactAlarmsOff,
        if (!batteryExempt) NotifBlocker.batteryOptimized,
      ];

  /// بيقرا الحالة الحقيقية من النظام. أي فشل في القراءة بيتحسب «ناقص»
  /// لأن التنبيه اللي مش متأكدين منه مايتوعدش بيه.
  static Future<NotificationReadiness> check() async {
    var notifications = false;
    var exact = false;
    var exempt = false;
    try {
      await SmartReminderService.initialize();
      final plugin = FlutterLocalNotificationsPlugin();
      final android = plugin.resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin>();
      if (android != null) {
        notifications = await android.areNotificationsEnabled() ?? false;
        exact = await android.canScheduleExactNotifications() ?? false;
      }
    } catch (e) {
      debugPrint('NotificationReadiness: notifications check failed: $e');
    }
    try {
      exempt = await PlatformSettings.isIgnoringBatteryOptimizations();
    } catch (e) {
      debugPrint('NotificationReadiness: battery check failed: $e');
    }
    return NotificationReadiness(
      notificationsEnabled: notifications,
      exactAlarms: exact,
      batteryExempt: exempt,
    );
  }
}
