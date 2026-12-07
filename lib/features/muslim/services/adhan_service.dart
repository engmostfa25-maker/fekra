import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// منبه أذان واحد: وقت الصلاة، ومفتاحها، واسمها بالعربي.
class AdhanAlarm {
  final DateTime at;
  final String key;
  final String name;

  const AdhanAlarm({required this.at, required this.key, required this.name});

  Map<String, dynamic> toMap() => {
        'at': at.millisecondsSinceEpoch,
        'key': key,
        'name': name,
      };
}

/// الأذان الصوتي.
///
/// المنبهات نفسها بتتظبط في أندرويد (AlarmManager + خدمة أمامية بتشغّل
/// assets/sounds/adhan.mp3)، عشان الصوت يشتغل والتطبيق مقفول والشاشة مقفولة.
/// فلاتر بيتكلم مع الجزء ده من خلال قناة واحدة، ولو حصل أي خطأ (منصة تانية،
/// أو إذن منبهات مش مظبوط) التطبيق بيكمّل عادي والإشعار الهادي هو اللي بيشتغل.
class AdhanAudioService {
  static const MethodChannel _channel = MethodChannel('com.fekra.app/adhan');

  /// بيرجّع عدد المنبهات اللي اتظبطت فعلاً.
  static Future<int> schedule(List<AdhanAlarm> alarms) async {
    if (alarms.isEmpty) {
      await cancel();
      return 0;
    }
    try {
      final scheduled = await _channel.invokeMethod<int>(
        'schedule',
        alarms.map((a) => a.toMap()).toList(),
      );
      return scheduled ?? 0;
    } catch (e) {
      debugPrint('Adhan schedule failed: $e');
      return 0;
    }
  }

  static Future<void> cancel() async {
    try {
      await _channel.invokeMethod<bool>('cancel');
    } catch (e) {
      debugPrint('Adhan cancel failed: $e');
    }
  }

  /// وقف الأذان الشغال دلوقتي.
  static Future<void> stop() async {
    try {
      await _channel.invokeMethod<bool>('stop');
    } catch (e) {
      debugPrint('Adhan stop failed: $e');
    }
  }

  /// اسمع الأذان دلوقتي من غير ما تستنى ميعاد صلاة.
  static Future<bool> preview({String prayerName = 'الأذان'}) async {
    try {
      final ok = await _channel.invokeMethod<bool>('preview', {'name': prayerName});
      return ok ?? false;
    } catch (e) {
      debugPrint('Adhan preview failed: $e');
      return false;
    }
  }

  static Future<bool> isPlaying() async {
    try {
      final playing = await _channel.invokeMethod<bool>('isPlaying');
      return playing ?? false;
    } catch (_) {
      return false;
    }
  }

  /// السايلنت: افتراضيًا الأذان بيشتغل حتى لو الموبايل سايلنت (مسار صوت المنبه).
  static Future<void> setRespectSilent(bool respect) async {
    try {
      await _channel.invokeMethod<bool>('setRespectSilent', respect);
    } catch (e) {
      debugPrint('Adhan silent setting failed: $e');
    }
  }

  /// لو التطبيق اتفتح من إشعار الأذان، بيرجّع اسم الصلاة.
  static Future<String?> consumeLaunch() async {
    try {
      return await _channel.invokeMethod<String>('consumeLaunch');
    } catch (_) {
      return null;
    }
  }

  /// حالة الأذان على الجهاز: هل المنبهات الدقيقة مسموحة، هل التنبيهات شغالة،
  /// هل البطارية مقيّدة، وكام منبه متظبط فعلاً. بترجع null لو مش أندرويد.
  static Future<AdhanHealth?> diagnose() async {
    try {
      final raw = await _channel.invokeMapMethod<String, dynamic>('diagnose');
      if (raw == null) return null;
      return AdhanHealth.fromMap(raw);
    } catch (_) {
      return null;
    }
  }

  static Future<void> requestExactAlarmPermission() async {
    try {
      await _channel.invokeMethod<bool>('requestExactAlarm');
    } catch (_) {}
  }

  static Future<void> openBatterySettings() async {
    try {
      await _channel.invokeMethod<bool>('openBatterySettings');
    } catch (_) {}
  }

  static Future<void> openNotificationSettings() async {
    try {
      await _channel.invokeMethod<bool>('openNotificationSettings');
    } catch (_) {}
  }
}

/// ليه الأذان ممكن مبيشتغلش: كل سبب هنا ليه زرار إصلاح في الإعدادات.
class AdhanHealth {
  final bool canExactAlarm;
  final bool notificationsEnabled;
  final bool batteryIgnored;
  final int armedCount;
  final int pendingCount;
  final DateTime? nextAlarmAt;
  final String? lastError;

  const AdhanHealth({
    required this.canExactAlarm,
    required this.notificationsEnabled,
    required this.batteryIgnored,
    required this.armedCount,
    required this.pendingCount,
    this.nextAlarmAt,
    this.lastError,
  });

  bool get isHealthy =>
      canExactAlarm && notificationsEnabled && armedCount > 0;

  factory AdhanHealth.fromMap(Map<String, dynamic> m) {
    final next = (m['nextAlarmAt'] as num?)?.toInt() ?? 0;
    return AdhanHealth(
      canExactAlarm: m['canExact'] == true,
      notificationsEnabled: m['notificationsEnabled'] == true,
      batteryIgnored: m['batteryIgnored'] == true,
      armedCount: (m['armedCount'] as num?)?.toInt() ?? 0,
      pendingCount: (m['pendingCount'] as num?)?.toInt() ?? 0,
      nextAlarmAt: next > 0 ? DateTime.fromMillisecondsSinceEpoch(next) : null,
      lastError: m['lastError']?.toString(),
    );
  }
}
