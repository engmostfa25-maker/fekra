import 'dart:async';
import 'dart:convert';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'state_merge.dart';

/// Master switch. TEST BUILD: on while the two-phone test runs.
const bool kEnableCloudSync = true;

/// Syncs the app state snapshot to `public.user_state` for the signed-in user.
class CloudSync {
  CloudSync._();

  static const _localAtKey = 'fekra_state_local_at';
  static const _uidKey = 'fekra_sync_uid';
  static const _backupKey = 'fekra_app_state_v1_prebackup';
  static Timer? _debounce;
  static bool _applying = false;
  static bool _pulled = false;

  /// Set from the app's wifiOnlySync setting. When true, pushes and pulls
  /// only happen on unmetered connections (wifi/ethernet).
  static bool wifiOnly = false;

  static Future<bool> _connectionAllowsSync() async {
    if (!wifiOnly || kIsWeb) return true;
    try {
      final results = await Connectivity().checkConnectivity();
      return results.contains(ConnectivityResult.wifi) ||
          results.contains(ConnectivityResult.ethernet);
    } catch (_) {
      return true; // cannot check: do not block sync
    }
  }

  static String? get _userId {
    if (!kEnableCloudSync) return null;
    try {
      return Supabase.instance.client.auth.currentUser?.id;
    } catch (_) {
      return null;
    }
  }

  /// Called by the notifier after every user-originated change.
  static void reset() {
    _debounce?.cancel();
    _pulled = false;
  }

  static Future<void> markLocalChange() async {
    if (_applying) return;
    final p = await SharedPreferences.getInstance();
    await p.setString(_localAtKey, DateTime.now().toUtc().toIso8601String());
  }

  static void schedulePush(Map<String, dynamic> Function() snapshot) {
    // Never push before the first pull finished, and never push an empty
    // state (that would wipe the cloud copy).
    if (_applying || !_pulled || _userId == null) return;
    _debounce?.cancel();
    _debounce = Timer(const Duration(seconds: 4), () {
      final s = snapshot();
      if (isEmptySnapshot(s)) return;
      _push(s);
    });
  }

  /// Push the current snapshot right now. Returns true on success, false
  /// when sync is unavailable (signed out, first pull not done, empty state)
  /// or the request failed. Never throws.
  static Future<bool> pushNow(Map<String, dynamic> Function() snapshot) async {
    if (_applying || !_pulled) return false;
    if (!await _connectionAllowsSync()) return false;
    final uid = _userId;
    if (uid == null) return false;
    final s = snapshot();
    if (isEmptySnapshot(s)) return false;
    try {
      final p = await SharedPreferences.getInstance();
      final at = DateTime.now().toUtc().toIso8601String();
      await p.setString(_localAtKey, at);
      await Supabase.instance.client.from('user_state').upsert({
        'user_id': uid,
        'state': stripForUpload(s),
        'updated_at': at,
      });
      return true;
    } catch (e) {
      debugPrint('CloudSync pushNow failed: $e');
      return false;
    }
  }

  static Future<void> _push(Map<String, dynamic> snapshot) async {
    final uid = _userId;
    if (uid == null) return;
    if (!await _connectionAllowsSync()) return;
    try {
      final p = await SharedPreferences.getInstance();
      final at = p.getString(_localAtKey) ?? DateTime.now().toUtc().toIso8601String();
      await Supabase.instance.client.from('user_state').upsert({
        'user_id': uid,
        'state': stripForUpload(snapshot),
        'updated_at': at,
      });
    } catch (e) {
      debugPrint('CloudSync push failed (will retry on next change): $e');
    }
  }

  /// Pulls, merges and returns the merged snapshot to apply, or null when
  /// nothing should change. Never throws.
  static Future<Map<String, dynamic>?> pullAndMerge(
    Map<String, dynamic> localSnapshot,
  ) async {
    final uid = _userId;
    if (uid == null) return null;
    if (!await _connectionAllowsSync()) return null;
    try {
      final p = await SharedPreferences.getInstance();
      _pulled = false;
      // A different account signed in on this device: its cloud copy must not
      // be mixed with the previous account's local data.
      final prevUid = p.getString(_uidKey);
      if (prevUid != null && prevUid != uid) {
        await p.setString('${_backupKey}_$prevUid', jsonEncode(localSnapshot));
        localSnapshot = <String, dynamic>{};
      }
      await p.setString(_uidKey, uid);
      final row = await Supabase.instance.client
          .from('user_state')
          .select('state, updated_at')
          .eq('user_id', uid)
          .maybeSingle();

      final localAt = DateTime.tryParse(p.getString(_localAtKey) ?? '') ??
          DateTime.fromMillisecondsSinceEpoch(0, isUtc: true);

      if (row == null) {
        // First device: upload what we have.
        _pulled = true;
        if (!isEmptySnapshot(localSnapshot)) await _push(localSnapshot);
        return null;
      }
      final remote = Map<String, dynamic>.from(row['state'] as Map);
      final remoteAt = DateTime.tryParse(row['updated_at'] as String? ?? '') ??
          DateTime.fromMillisecondsSinceEpoch(0, isUtc: true);

      // One-time safety copy of the local state before the first merge.
      if (p.getString(_backupKey) == null) {
        await p.setString(_backupKey, jsonEncode(localSnapshot));
      }

      final merged = mergeSnapshots(
        local: localSnapshot,
        remote: remote,
        localAt: localAt,
        remoteAt: remoteAt,
      );
      _pulled = true;
      if (jsonEncode(merged) == jsonEncode(localSnapshot)) {
        // Nothing new from the cloud; make sure the cloud has our changes.
        if (localAt.isAfter(remoteAt)) await _push(localSnapshot);
        return null;
      }
      return merged;
    } catch (e) {
      debugPrint('CloudSync pull failed: $e');
      return null;
    }
  }

  /// Wraps applying a merged snapshot so it is not echoed back as a local edit,
  /// then uploads the merged result.
  static Future<void> applyMerged(
    Map<String, dynamic> merged,
    FutureOr<void> Function(Map<String, dynamic>) apply,
  ) async {
    _applying = true;
    try {
      await apply(merged);
      final p = await SharedPreferences.getInstance();
      await p.setString(_localAtKey, DateTime.now().toUtc().toIso8601String());
    } finally {
      _applying = false;
    }
    _pulled = true;
    await _push(merged);
  }

  static Future<void> deleteRemote() async {
    final uid = _userId;
    if (uid == null) return;
    try {
      await Supabase.instance.client.from('user_state').delete().eq('user_id', uid);
    } catch (_) {}
  }
}
