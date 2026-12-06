import 'package:flutter/foundation.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:timezone/data/latest_all.dart' as tz;
import 'package:timezone/timezone.dart' as tz;

/// Keeps the `timezone` package's local zone equal to the phone's real zone.
///
/// Without this, tz.local is UTC (the package never reads the device), which
/// is why the app used to pin Africa/Cairo. Call [sync] at start and when the
/// app returns to the foreground: it reports true when the zone changed
/// (travel, or the user changed it), so reminders can be armed again.
class DeviceTimezone {
  static String? current;
  static bool _dbReady = false;

  static void _ensureDb() {
    if (_dbReady) return;
    tz.initializeTimeZones();
    _dbReady = true;
  }

  /// IANA name currently used for scheduling.
  static String get name => current ?? tz.local.name;

  static Future<bool> sync() async {
    _ensureDb();
    tz.Location? loc;
    try {
      final id = (await FlutterTimezone.getLocalTimezone()).identifier;
      loc = tz.getLocation(id);
    } catch (e) {
      debugPrint('Device timezone name unavailable: $e');
    }
    // Fallback: a zone whose current offset equals the phone's offset.
    loc ??= _byOffset(DateTime.now().timeZoneOffset);
    final changed = current != null && current != loc.name;
    tz.setLocalLocation(loc);
    current = loc.name;
    return changed;
  }

  static tz.Location _byOffset(Duration offset) {
    final nowUtc = DateTime.now().toUtc().millisecondsSinceEpoch;
    for (final l in tz.timeZoneDatabase.locations.values) {
      if (l.name.contains('/') && !l.name.startsWith('Etc/') &&
          l.timeZone(nowUtc).offset == offset.inMilliseconds) {
        return l;
      }
    }
    return tz.UTC;
  }
}
