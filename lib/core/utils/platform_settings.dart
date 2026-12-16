import 'package:android_intent_plus/android_intent.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

/// Opens the closest system settings screen on each platform.
/// Android: the exact settings page. iOS: the app's own page in Settings
/// (iOS does not allow deep links to other system pages).
class PlatformSettings {
  PlatformSettings._();

  static bool get _isAndroid =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;
  static bool get _isIOS =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.iOS;

  static Future<void> openSecuritySettings() async {
    try {
      if (_isAndroid) {
        await const AndroidIntent(action: 'android.settings.SECURITY_SETTINGS').launch();
      } else if (_isIOS) {
        await launchUrl(Uri.parse('app-settings:'));
      }
    } catch (e) {
      debugPrint('openSecuritySettings failed: $e');
    }
  }

  /// هل التطبيق مستثنى من تحسين البطارية فعلًا؟ (قراءة مش فتح إعدادات)
  static Future<bool> isIgnoringBatteryOptimizations() async {
    if (!_isAndroid) return true;
    try {
      const MethodChannel _ch = MethodChannel('fekra/power');
      final v = await _ch.invokeMethod<bool>('isIgnoringBatteryOptimizations');
      return v ?? false;
    } catch (e) {
      debugPrint('isIgnoringBatteryOptimizations failed: $e');
      return false;
    }
  }

  static Future<void> openBatterySettings() async {
    try {
      if (_isAndroid) {
        await const AndroidIntent(action: 'android.settings.IGNORE_BATTERY_OPTIMIZATION_SETTINGS').launch();
      } else if (_isIOS) {
        await launchUrl(Uri.parse('app-settings:'));
      }
    } catch (e) {
      debugPrint('openBatterySettings failed: $e');
    }
  }

  /// The app's own notification settings page (channel list, on/off).
  static Future<void> openNotificationSettings(String packageId) async {
    try {
      if (_isAndroid) {
        await AndroidIntent(
          action: 'android.settings.APP_NOTIFICATION_SETTINGS',
          arguments: {'android.provider.extra.APP_PACKAGE': packageId},
        ).launch();
      } else if (_isIOS) {
        await launchUrl(Uri.parse('app-settings:'));
      }
    } catch (e) {
      debugPrint('openNotificationSettings failed: $e');
    }
  }

  /// The exact-alarm permission page for this app (Android 12+).
  static Future<void> openExactAlarmSettings(String packageId) async {
    try {
      if (_isAndroid) {
        await AndroidIntent(
          action: 'android.settings.REQUEST_SCHEDULE_EXACT_ALARM',
          data: 'package:$packageId',
        ).launch();
      }
    } catch (e) {
      debugPrint('openExactAlarmSettings failed: $e');
    }
  }

  /// Asks the system to exempt this app from battery optimisation, with the
  /// system's own explanation dialog.
  static Future<void> requestBatteryExemption(String packageId) async {
    try {
      if (_isAndroid) {
        await AndroidIntent(
          action: 'android.settings.REQUEST_IGNORE_BATTERY_OPTIMIZATIONS',
          data: 'package:$packageId',
        ).launch();
      } else if (_isIOS) {
        await launchUrl(Uri.parse('app-settings:'));
      }
    } catch (e) {
      debugPrint('requestBatteryExemption failed: $e');
    }
  }
}
