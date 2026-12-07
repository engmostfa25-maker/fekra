import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

/// Fekra's own notification sound.
///
/// Reminder calls keep the phone's own ringtone on purpose: he wants a Fekra
/// call to ring like a call, and only the notification to sound like Fekra.
///
/// Android freezes a notification channel's sound the moment the channel is
/// created, so the sound is carried by a channel whose id names it
/// ([notificationChannelId]). If a different sound is ever offered, it needs a
/// new channel id rather than a new sound on the old channel.
class AlertSoundService {
  /// The two-note chime he picked.
  static const String soundAsset = 'assets/sounds/fekra_notification.ogg';
  static const String soundRaw = 'fekra_notification';

  static const String notificationChannelId = 'fekra_alerts_signature';
  static const String prayerChannelId = 'fekra_prayer_signature';

  static const String notificationChannelName = 'تنبيهات فكرة';
  static const String prayerChannelName = 'مواقيت الصلاة والأذان (فكرة)';

  /// Channel definition, used both to pre-create the channel and inside the
  /// notification details.
  static AndroidNotificationChannel channelFor({bool prayer = false}) {
    return AndroidNotificationChannel(
      prayer ? prayerChannelId : notificationChannelId,
      prayer ? prayerChannelName : notificationChannelName,
      description: prayer
          ? 'تنبيهات ومواقيت الصلوات الخمس في تطبيق فكرة'
          : 'تنبيهات الجلسات والمذاكرة والمراجعة اليومية',
      importance: Importance.max,
      playSound: true,
      enableVibration: true,
      sound: const RawResourceAndroidNotificationSound(soundRaw),
    );
  }

  /// Creates the channels at startup, so they exist with Fekra's sound before
  /// the first notification points at them.
  static Future<void> ensureChannels(FlutterLocalNotificationsPlugin plugin) async {
    if (kIsWeb) return;
    try {
      final android = plugin.resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin>();
      if (android == null) return;
      await android.createNotificationChannel(channelFor());
      await android.createNotificationChannel(channelFor(prayer: true));
    } catch (e) {
      debugPrint('AlertSoundService.ensureChannels skipped: $e');
    }
  }
}
