import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../../providers/fekra_provider.dart';
import '../models/muslim_settings_model.dart';
import '../services/prayer_time_service.dart';

final muslimSettingsProvider = StateNotifierProvider<MuslimNotifier, MuslimSettings>((ref) {
  return MuslimNotifier(ref);
});

/// Provider for today's calculated prayer times
final todayPrayersProvider = Provider<DailyPrayerTimes>((ref) {
  final settings = ref.watch(muslimSettingsProvider);
  return PrayerTimeService.calculateToday(settings);
});

/// Provider for next upcoming prayer
final nextPrayerProvider = Provider<PrayerItem?>((ref) {
  final settings = ref.watch(muslimSettingsProvider);
  if (!settings.isEnabled) return null;
  final todayPrayers = ref.watch(todayPrayersProvider);
  return todayPrayers.getNextPrayer();
});

class MuslimNotifier extends StateNotifier<MuslimSettings> {
  static const String _storageKey = 'fekra_muslim_settings';

  final Ref _ref;
  bool _hadStored = false;

  /// The settings currently in use.
  MuslimSettings get current => state;

  MuslimNotifier(this._ref) : super(const MuslimSettings()) {
    _init();
  }

  Future<void> _init() async {
    await _loadFromStorage();
    // The account copy (inside the synced state) is the one that survives a
    // reinstall. Push this device's copy up when the account has none, and
    // adopt the account's copy whenever a sync brings a different one.
    final fekra = _ref.read(fekraProvider.notifier);
    final remote = _ref.read(fekraProvider).muslim;
    if (remote.isEmpty) {
      // Only a device that really has settings of its own pushes them up.
      if (_hadStored) fekra.setMuslim(state.toJson());
    } else {
      await _adopt(remote);
    }
    _ref.listen<Map<String, dynamic>>(fekraProvider.select((s) => s.muslim), (_, next) {
      if (next.isNotEmpty) _adopt(next);
    });
    // كل مرة التطبيق يفتح بنعيد تسليح مواعيد الصلاة، عشان قائمة المنبهات
    // متفضاش لو المستخدم عدّى أيام من غير ما يغيّر أي إعداد.
    if (state.isEnabled && state.enablePrayerNotifications) {
      try {
        await PrayerTimeService.schedulePrayerNotifications(state);
      } catch (_) {}
    }
  }

  Future<void> _adopt(Map<String, dynamic> map) async {
    final incoming = MuslimSettings.fromJson(map);
    if (jsonEncode(incoming.toJson()) == jsonEncode(state.toJson())) return;
    state = incoming;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_storageKey, jsonEncode(incoming.toJson()));
    } catch (_) {}
    if (incoming.isEnabled && incoming.enablePrayerNotifications) {
      await PrayerTimeService.schedulePrayerNotifications(incoming);
    }
  }

  Future<void> _loadFromStorage() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final jsonStr = prefs.getString(_storageKey);
      if (jsonStr != null) {
        final map = jsonDecode(jsonStr) as Map<String, dynamic>;
        state = MuslimSettings.fromJson(map);
        _hadStored = true;
        return;
      }
      // Fresh install or a second phone: the settings are also kept in the
      // account's user metadata, so bring them back instead of starting over.
      final meta = Supabase.instance.client.auth.currentUser?.userMetadata;
      final cloud = meta?['muslim_settings'];
      if (cloud is Map) {
        final map = Map<String, dynamic>.from(cloud);
        state = MuslimSettings.fromJson(map);
        await prefs.setString(_storageKey, jsonEncode(map));
        _hadStored = true;
      }
    } catch (e) {
      debugPrint('Error loading MuslimSettings from storage: $e');
    }
  }

  Future<void> _saveToStorage(MuslimSettings newSettings) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_storageKey, jsonEncode(newSettings.toJson()));
      _ref.read(fekraProvider.notifier).setMuslim(newSettings.toJson());

      // Try syncing to Supabase user metadata if logged in
      try {
        final user = Supabase.instance.client.auth.currentUser;
        if (user != null) {
          await Supabase.instance.client.auth.updateUser(
            UserAttributes(
              data: {
                'muslim_settings': newSettings.toJson(),
              },
            ),
          );
        }
      } catch (err) {
        debugPrint('Notice: Supabase metadata sync skipped: $err');
      }
    } catch (e) {
      debugPrint('Error saving MuslimSettings: $e');
    }
  }

  /// Master Toggle for Muslim Mode
  Future<void> toggleMuslimMode(bool enabled) async {
    final updated = state.copyWith(isEnabled: enabled);
    state = updated;
    await _saveToStorage(updated);

    try {
      if (enabled) {
        await PrayerTimeService.schedulePrayerNotifications(updated);
      } else {
        await PrayerTimeService.cancelPrayerNotifications();
      }
    } catch (e) {
      debugPrint('Notice: Prayer notification schedule failed: $e');
    }
  }

  /// Update any setting property
  Future<void> updateSettings(MuslimSettings newSettings) async {
    state = newSettings;
    await _saveToStorage(newSettings);

    if (newSettings.isEnabled && newSettings.enablePrayerNotifications) {
      await PrayerTimeService.schedulePrayerNotifications(newSettings);
    } else {
      await PrayerTimeService.cancelPrayerNotifications();
    }
  }

  /// Detect and apply GPS location
  Future<bool> detectAndApplyLocation() async {
    final detected = await PrayerTimeService.detectLocation(state);
    if (detected != null) {
      await updateSettings(detected);
      return true;
    }
    return false;
  }

  /// Select preset city (picked by hand, which also confirms the location).
  Future<void> selectCity(CityPreset preset) async {
    final updated = state.copyWith(
      cityName: '${preset.name}، ${preset.country}',
      latitude: preset.latitude,
      longitude: preset.longitude,
      calculationMethodKey: preset.defaultMethod,
      locationSource: 'manual',
      locationConfirmed: true,
    );
    await updateSettings(updated);
  }

  /// The user accepted the location currently in use.
  Future<void> confirmLocation() => updateSettings(state.copyWith(locationConfirmed: true));

  /// The phone's time zone changed (travel). A GPS location is read again so
  /// the prayer times follow the user; a city picked by hand stays, and only
  /// the alarms are armed again in the new zone.
  Future<void> onTimezoneChanged() async {
    if (state.isEnabled && state.locationSource == 'gps') {
      final detected = await PrayerTimeService.detectLocation(state);
      if (detected != null) {
        await updateSettings(detected.copyWith(locationConfirmed: true));
        return;
      }
    }
    if (state.isEnabled && state.enablePrayerNotifications) {
      await PrayerTimeService.schedulePrayerNotifications(state);
    }
  }

  /// بيعيد تسجيل التنبيهات بس، من غير ما يلمس الموقع. بيتنادى لما إذن
  /// المنبهات الدقيقة يتفتح، عشان المواعيد تتحجز دقيقة على طول.
  Future<void> reschedulePrayerNotifications() async {
    if (state.isEnabled && state.enablePrayerNotifications) {
      await PrayerTimeService.schedulePrayerNotifications(state);
    }
  }
}
