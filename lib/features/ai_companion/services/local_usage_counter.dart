import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Counts replies answered on the device (the scripted layer 0) so the admin
/// can see free local usage next to paid model usage.
///
/// These messages never reach the server, so the count is reported by the app.
/// It is an estimate by nature and is stored under its own route, never mixed
/// with paid usage.
class LocalUsageCounter {
  static const String _dayKey = 'fekra_local_usage_day';
  static const String _countKey = 'fekra_local_usage_count';
  static const String _sentKey = 'fekra_local_usage_sent';

  static String _today() => DateTime.now().toIso8601String().split('T').first;

  /// Call once per reply answered on the device.
  static Future<void> increment() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      if (prefs.getString(_dayKey) != _today()) {
        await prefs.setString(_dayKey, _today());
        await prefs.setInt(_countKey, 0);
        await prefs.setInt(_sentKey, 0);
      }
      await prefs.setInt(_countKey, (prefs.getInt(_countKey) ?? 0) + 1);
    } catch (_) {}
  }

  /// Reports the day's count to the server. Safe to call often: a repeat report
  /// for the same day replaces the previous total instead of adding to it.
  static Future<void> flush() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final day = prefs.getString(_dayKey);
      final count = prefs.getInt(_countKey) ?? 0;
      if (day == null || count <= 0) return;
      if ((prefs.getInt(_sentKey) ?? 0) >= count) return;
      final client = Supabase.instance.client;
      if (client.auth.currentUser == null) return;
      await client.rpc('log_local_usage', params: {'p_day': day, 'p_count': count});
      await prefs.setInt(_sentKey, count);
    } catch (_) {}
  }
}
