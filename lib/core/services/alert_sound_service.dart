import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// One selectable sound: a stable id, the Arabic label shown in Settings,
/// the asset played for the in-app preview, and the Android raw resource the
/// system plays for real notifications and calls.
class AlertSoundOption {
  final String id;
  final String label;
  final String hint;
  final String asset;
  final String raw;

  const AlertSoundOption({
    required this.id,
    required this.label,
    required this.hint,
    required this.asset,
    required this.raw,
  });
}

/// The app's own sounds, and the choice the user made between them.
///
/// Android freezes a notification channel's sound the moment the channel is
/// created: writing a new sound onto an existing channel changes nothing the
/// user can hear. So every notification sound gets its own channel id
/// ([channelIdFor]), and switching the choice simply posts the next
/// notification to the channel of the newly chosen sound.
class AlertSoundService {
  static const List<AlertSoundOption> ringtones = <AlertSoundOption>[
    AlertSoundOption(
      id: 'signature',
      label: 'فكرة',
      hint: 'نغمة فكرة الأساسية، دافية وواضحة',
      asset: 'assets/sounds/fekra_ringtone.ogg',
      raw: 'fekra_ringtone',
    ),
    AlertSoundOption(
      id: 'calm',
      label: 'هادي',
      hint: 'خفيفة وبطيئة، مناسبة لو الموبايل جانبك',
      asset: 'assets/sounds/fekra_ringtone_calm.ogg',
      raw: 'fekra_ringtone_calm',
    ),
    AlertSoundOption(
      id: 'bright',
      label: 'مبهج',
      hint: 'أسرع وأعلى شوية، صعب تفوتك',
      asset: 'assets/sounds/fekra_ringtone_bright.ogg',
      raw: 'fekra_ringtone_bright',
    ),
  ];

  static const List<AlertSoundOption> notifications = <AlertSoundOption>[
    AlertSoundOption(
      id: 'signature',
      label: 'تنبيه فكرة',
      hint: 'نغمتين قصار، واضحة وسريعة',
      asset: 'assets/sounds/fekra_notification.ogg',
      raw: 'fekra_notification',
    ),
    AlertSoundOption(
      id: 'knock',
      label: 'طرقة',
      hint: 'طرقتين خشب خفاف، مش مزعجة',
      asset: 'assets/sounds/fekra_notification_knock.ogg',
      raw: 'fekra_notification_knock',
    ),
    AlertSoundOption(
      id: 'bell',
      label: 'جرس',
      hint: 'جرس واحد بصوت ناعم',
      asset: 'assets/sounds/fekra_notification_bell.ogg',
      raw: 'fekra_notification_bell',
    ),
  ];

  static const String _ringtoneKey = 'fekra_ringtone_sound';
  static const String _notificationKey = 'fekra_notification_sound';

  static String _ringtoneId = 'signature';
  static String _notificationId = 'signature';
  static bool _loaded = false;

  static String get ringtoneId => _ringtoneId;
  static String get notificationId => _notificationId;

  static AlertSoundOption get ringtone => _option(ringtones, _ringtoneId);
  static AlertSoundOption get notification => _option(notifications, _notificationId);

  static String get ringtoneRaw => ringtone.raw;
  static String get notificationRaw => notification.raw;

  /// Channel ids carry the sound id, so a new choice means a new channel.
  static String channelIdFor(String notificationId) => 'fekra_alerts_$notificationId';
  static String prayerChannelIdFor(String notificationId) => 'fekra_prayer_$notificationId';

  static String get notificationChannelId => channelIdFor(_notificationId);
  static String get prayerChannelId => prayerChannelIdFor(_notificationId);

  static const String notificationChannelName = 'تنبيهات فكرة';
  static const String prayerChannelName = 'مواقيت الصلاة والأذان (فكرة)';

  static AlertSoundOption _option(List<AlertSoundOption> list, String id) {
    for (final o in list) {
      if (o.id == id) return o;
    }
    return list.first;
  }

  static Future<void> load() async {
    if (_loaded) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      _ringtoneId = prefs.getString(_ringtoneKey) ?? 'signature';
      _notificationId = prefs.getString(_notificationKey) ?? 'signature';
    } catch (_) {}
    _loaded = true;
  }

  static Future<void> setRingtone(String id) async {
    _ringtoneId = _option(ringtones, id).id;
    _loaded = true;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_ringtoneKey, _ringtoneId);
    } catch (_) {}
  }

  static Future<void> setNotification(String id) async {
    _notificationId = _option(notifications, id).id;
    _loaded = true;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_notificationKey, _notificationId);
    } catch (_) {}
  }

  /// Channel definition for a notification sound, used both to pre-create the
  /// channel and inside the notification details.
  static AndroidNotificationChannel channelFor(
    String notificationId, {
    bool prayer = false,
  }) {
    final opt = _option(notifications, notificationId);
    return AndroidNotificationChannel(
      prayer ? prayerChannelIdFor(opt.id) : channelIdFor(opt.id),
      prayer ? prayerChannelName : notificationChannelName,
      description: prayer
          ? 'تنبيهات ومواقيت الصلوات الخمس في تطبيق فكرة'
          : 'تنبيهات الحصص والمذاكرة والمراجعة اليومية',
      importance: Importance.max,
      playSound: true,
      enableVibration: true,
      sound: RawResourceAndroidNotificationSound(opt.raw),
    );
  }

  /// Creates the channels for the current choice. Called at startup and again
  /// whenever the user picks another sound, so the channel always exists
  /// before the first notification that points at it.
  static Future<void> ensureChannels(FlutterLocalNotificationsPlugin plugin) async {
    if (kIsWeb) return;
    try {
      final android = plugin.resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin>();
      if (android == null) return;
      await android.createNotificationChannel(channelFor(_notificationId));
      await android.createNotificationChannel(channelFor(_notificationId, prayer: true));
    } catch (e) {
      debugPrint('AlertSoundService.ensureChannels skipped: $e');
    }
  }
}
