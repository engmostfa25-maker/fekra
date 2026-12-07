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
}
