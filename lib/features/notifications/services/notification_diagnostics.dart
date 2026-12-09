import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

import '../../../core/services/device_timezone.dart';
import '../../ai_router/services/smart_reminder_service.dart';
import 'notification_ledger.dart';

/// حالة قناة تنبيهات واحدة زي ما النظام شايفها.
class NotificationChannelState {
  final String id;
  final String label;
  final bool exists;
  final int importance;
  final String importanceLabel;
  final bool hasSound;

  /// القناة دي المفروض يبقى ليها صوت (زي قناة الأذان). القناة الصامتة اللي
  /// المفروض صوتها شغال بتتحسب عطل، مش علامة خضرا.
  final bool expectsSound;
  final bool vibrates;

  const NotificationChannelState({
    required this.id,
    required this.label,
    required this.exists,
    required this.importance,
    required this.importanceLabel,
    required this.hasSound,
    this.expectsSound = false,
    required this.vibrates,
  });

  /// القناة موجودة ومقفولة من إعدادات الموبايل.
  bool get blocked => exists && importance == 0;

  bool get ok => exists && importance > 0 && (!expectsSound || hasSound);

  factory NotificationChannelState.fromMap(Map<dynamic, dynamic> m) {
    return NotificationChannelState(
      id: m['id']?.toString() ?? '',
      label: m['label']?.toString() ?? '',
      exists: m['exists'] == true,
      importance: (m['importance'] as num?)?.toInt() ?? -1,
      importanceLabel: m['importanceLabel']?.toString() ?? '',
      hasSound: m['hasSound'] == true,
      expectsSound: m['expectsSound'] == true,
      vibrates: m['vibrates'] == true,
    );
  }
}

/// صورة كاملة لحالة التنبيهات على الجهاز دلوقتي.
///
/// مفيش حاجة هنا متخمّنة: كل سطر بيتقري من النظام (إذن التنبيهات، المنبهات
/// الدقيقة، البطارية، القنوات وصوتها) أو من دفتر فكرة (كام تنبيه اتظبط فعلاً
/// وأقرب واحد إمتى وآخر خطأ). الغرض إن أي حد يفتح الشاشة على موبايل بيشتكي
/// يعرف السبب من غير ما نفتح لوج.
class NotificationDiagnostics {
  /// إذن POST_NOTIFICATIONS نفسه (أندرويد 13+).
  final bool permissionGranted;

  /// هل النظام هيعرض تنبيهات التطبيق أصلاً (بالإذن وبمفتاح التطبيق).
  final bool notificationsEnabled;

  /// هل مسموح بمنبهات دقيقة (أندرويد 12+).
  final bool exactAlarmsAllowed;

  /// هل التطبيق مستثنى من تحسين البطارية.
  final bool batteryIgnored;

  /// هل مسموح للأذان يطلع شاشة كاملة فوق القفل (أندرويد ١٤+ بيطلبه صريح).
  final bool fullScreenAllowed;
  final bool powerSaveMode;
  final bool deviceIdle;

  /// اللي flutter_local_notifications شايفه متظبط في النظام.
  final int pendingCount;

  /// اللي دفتر فكرة سجله كمتظبط ولسه جاي.
  final int ledgerCount;
  final DateTime? nextAlertAt;
  final String? nextAlertTitle;

  /// الأذان من الجزء الأصلي في أندرويد.
  final int adhanArmed;
  final int adhanPending;
  final DateTime? adhanNextAt;
  final String? adhanLastError;

  /// آخر مرة إشعار أذان اتنشر فعلاً من الـreceiver (التطبيق ممكن يكون مقفول).
  /// ده الدليل اللي بيثبت إن المنبه ضرب، مش إنه متسجل بس.
  final DateTime? adhanLastNotifiedAt;
  final String? adhanLastNotifiedName;

  /// الطريقة اللي صوت الأذان اشتغل بيها آخر مرة: خدمة الأذان، أو التشغيل جوه
  /// التطبيق لما النظام يرفض الخدمة. null يعني لسه مفيش أذان اتشغّل.
  final String? adhanLastPlayMode;

  final List<NotificationChannelState> channels;

  final LedgerError? lastError;
  final String? blockedReason;

  final String timezone;
  final int sdkInt;
  final int targetSdk;
  final String device;
  final DateTime checkedAt;

  const NotificationDiagnostics({
    required this.permissionGranted,
    required this.notificationsEnabled,
    required this.exactAlarmsAllowed,
    required this.batteryIgnored,
    this.fullScreenAllowed = true,
    required this.powerSaveMode,
    required this.deviceIdle,
    required this.pendingCount,
    required this.ledgerCount,
    required this.nextAlertAt,
    required this.nextAlertTitle,
    required this.adhanArmed,
    required this.adhanPending,
    required this.adhanNextAt,
    required this.adhanLastError,
    required this.adhanLastNotifiedAt,
    required this.adhanLastNotifiedName,
    required this.adhanLastPlayMode,
    required this.channels,
    required this.lastError,
    required this.blockedReason,
    required this.timezone,
    required this.sdkInt,
    required this.targetSdk,
    required this.device,
    required this.checkedAt,
  });

  bool get canShowAnything => notificationsEnabled && permissionGranted;

  bool get healthy =>
      canShowAnything &&
      exactAlarmsAllowed &&
      channels.every((c) => !c.blocked) &&
      pendingCount > 0;

  /// أول سبب حقيقي بيمنع التنبيه إنه يوصل. null يعني مفيش مانع.
  String? get blocker {
    if (!notificationsEnabled) {
      return 'التنبيهات مقفولة للتطبيق من إعدادات الموبايل';
    }
    final blockedChannel = channels.where((c) => c.blocked).toList();
    if (blockedChannel.isNotEmpty) {
      return 'قناة «${blockedChannel.first.label}» مقفولة من إعدادات التنبيهات';
    }
    if (pendingCount == 0) {
      return 'مفيش ولا تنبيه متظبط في النظام دلوقتي';
    }
    return null;
  }

  /// تحذيرات مش موقفة التنبيه لكن بتأخره أو تخليه مش مضمون.
  List<String> get warnings {
    final out = <String>[];
    if (!exactAlarmsAllowed) {
      out.add('المنبهات الدقيقة مش مسموحة، فالتنبيه ممكن يتأخر');
    }
    if (!batteryIgnored) {
      out.add('التطبيق مش مستثنى من تحسين البطارية، فالنظام ممكن يوقفه');
    }
    if (pendingCount > 0 && ledgerCount > pendingCount) {
      out.add('دفتر فكرة فيه $ledgerCount تنبيه والنظام شايف $pendingCount بس');
    }
    if (adhanArmed == 0 && adhanPending > 0) {
      out.add('مواعيد الأذان متسجلة بس مفيش منبه متظبط');
    }
    for (final c in channels) {
      if (c.exists && c.importance > 0 && !c.hasSound) {
        out.add('قناة «${c.label}» من غير صوت');
      }
    }
    return out;
  }

  /// كل السطور اللي هتتعرض، مهمة الأول.
  List<String> get problems {
    final out = <String>[];
    final first = blocker;
    if (first != null) out.add(first);
    out.addAll(warnings);
    return out;
  }

  /// أيديهات التنبيهات اللي لسه في طابور النظام. دي أفضل إشارة عندنا على
  /// «ضربت ولا لأ»: النظام بيفضل شايلها لحد ما ينفّذها.
  static Future<Set<int>> pendingIds() async {
    try {
      final plugin = FlutterLocalNotificationsPlugin();
      final pending = await plugin.pendingNotificationRequests();
      return pending.map((p) => p.id).toSet();
    } catch (e) {
      debugPrint('pendingIds failed: $e');
      return <int>{};
    }
  }

  static Future<NotificationDiagnostics> collect() async {
    Map<dynamic, dynamic> native = <dynamic, dynamic>{};
    try {
      final raw = await const MethodChannel('com.fekra.app/adhan')
          .invokeMapMethod<String, dynamic>('diagnoseNotifications');
      if (raw != null) native = raw;
    } catch (e) {
      debugPrint('native notification diagnostics unavailable: $e');
    }

    final channels = <NotificationChannelState>[];
    final rawChannels = native['channels'];
    if (rawChannels is List) {
      for (final item in rawChannels) {
        if (item is Map) channels.add(NotificationChannelState.fromMap(item));
      }
    }

    int pending = 0;
    try {
      pending = await SmartReminderService.pendingAlertCount();
    } catch (e) {
      debugPrint('pendingAlertCount failed: $e');
    }

    final ledger = await NotificationLedger.upcoming();
    final lastError = await NotificationLedger.lastError();
    final blockedReason = await NotificationLedger.blockedReason();

    String tzName = 'غير معروف';
    try {
      tzName = DeviceTimezone.name;
    } catch (e) {
      debugPrint('timezone name unavailable: $e');
    }

    final nextAtMs = (native['nextSystemAlarmAt'] as num?)?.toInt() ?? 0;
    final adhanNextMs = (native['nextAlarmAt'] as num?)?.toInt() ?? 0;

    return NotificationDiagnostics(
      permissionGranted: native['permissionGranted'] != false,
      notificationsEnabled: native['notificationsEnabled'] != false,
      exactAlarmsAllowed: native['canExact'] != false,
      batteryIgnored: native['batteryIgnored'] == true,
      fullScreenAllowed: native['fullScreenAllowed'] != false,
      powerSaveMode: native['powerSaveMode'] == true,
      deviceIdle: native['deviceIdle'] == true,
      pendingCount: pending,
      ledgerCount: ledger.length,
      nextAlertAt: ledger.isNotEmpty ? ledger.first.at : null,
      nextAlertTitle: ledger.isNotEmpty ? ledger.first.title : null,
      adhanArmed: (native['armedCount'] as num?)?.toInt() ?? 0,
      adhanPending: (native['pendingCount'] as num?)?.toInt() ?? 0,
      adhanNextAt: adhanNextMs > 0
          ? DateTime.fromMillisecondsSinceEpoch(adhanNextMs)
          : null,
      adhanLastError: native['lastError']?.toString(),
      adhanLastNotifiedAt: ((native['lastNotifiedAt'] as num?)?.toInt() ?? 0) > 0
          ? DateTime.fromMillisecondsSinceEpoch(
              (native['lastNotifiedAt'] as num).toInt())
          : null,
      adhanLastNotifiedName: native['lastNotifiedName']?.toString(),
      adhanLastPlayMode: native['lastPlayMode']?.toString(),
      channels: channels,
      lastError: lastError,
      blockedReason: blockedReason,
      timezone: tzName,
      sdkInt: (native['sdkInt'] as num?)?.toInt() ?? 0,
      targetSdk: (native['targetSdk'] as num?)?.toInt() ?? 0,
      device: native['device']?.toString() ?? '',
      checkedAt: DateTime.now(),
    );
  }
}

/// وصف مقروء لآخر أذان اتنشر فعلاً، أو null لو لسه مفيش حاجة اتنشرت.
String? adhanNotifiedLabel(DateTime? at, String? name) {
  if (at == null) return null;
  final clock = '${at.hour.toString().padLeft(2, '0')}:${at.minute.toString().padLeft(2, '0')}';
  final who = (name ?? '').trim();
  return who.isEmpty ? clock : '$who — $clock';
}

/// وصف مقروء للطريقة اللي صوت الأذان اشتغل بيها آخر مرة، أو null لو لسه
/// مفيش تشغيل متسجل.
String? adhanPlaybackLabel(String? mode) {
  final value = (mode ?? '').trim();
  switch (value) {
    case '':
      return null;
    case 'service':
      return 'اتشغّل من خدمة الأذان';
    case 'in-process':
      return 'الخدمة اترفضت، والصوت اشتغل من التطبيق نفسه';
    case 'in-process-after-service':
      return 'الخدمة مااشتغلتش في وقتها، والصوت اشتغل من التطبيق نفسه';
    case 'in-process-failed':
      return 'الصوت مااشتغلش خالص';
    default:
      return value;
  }
}
