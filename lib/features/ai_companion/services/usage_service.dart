import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

class UsageSnapshot {
  final int totalMinutes;
  final List<({String name, int minutes})> topApps;
  const UsageSnapshot({required this.totalMinutes, required this.topApps});
}

/// Android-only phone usage (Usage access). Reads today's foreground total and
/// the top apps. Nothing is read unless the user both agreed in-app and turned
/// on Usage access in system Settings. On any other platform or failure it
/// returns null and the companion simply gets no usage.
class UsageService {
  static const _channel = MethodChannel('com.example.fekra/usage_stats');
  static const consentKey = 'usage_context_consent_v1';

  static Future<bool> hasConsent() async =>
      (await SharedPreferences.getInstance()).getBool(consentKey) ?? false;

  static Future<void> setConsent(bool value) async =>
      (await SharedPreferences.getInstance()).setBool(consentKey, value);

  static Future<bool> hasAccess() async {
    try {
      return await _channel.invokeMethod<bool>('hasUsageAccess') ?? false;
    } on PlatformException {
      return false;
    } on MissingPluginException {
      return false;
    }
  }

  static Future<bool> openSettings() async {
    try {
      return await _channel.invokeMethod<bool>('openUsageAccessSettings') ?? false;
    } on PlatformException {
      return false;
    } on MissingPluginException {
      return false;
    }
  }

  /// Null when not agreed, not granted, unsupported or on error.
  static Future<UsageSnapshot?> today() async {
    try {
      if (!await hasConsent()) return null;
      final raw = await _channel.invokeMethod<Map<Object?, Object?>>('getTodayUsage');
      return parseUsage(raw);
    } on PlatformException {
      return null;
    } on MissingPluginException {
      return null;
    }
  }

  static UsageSnapshot? parseUsage(Map<Object?, Object?>? raw) {
    if (raw == null) return null;
    final total = (raw['totalMinutes'] as num?)?.toInt();
    if (total == null) return null;
    final apps = <({String name, int minutes})>[];
    for (final a in (raw['topApps'] as List?) ?? const []) {
      if (a is Map) {
        apps.add((name: '${a['name']}', minutes: (a['minutes'] as num?)?.toInt() ?? 0));
      }
    }
    return UsageSnapshot(totalMinutes: total, topApps: apps);
  }
}
