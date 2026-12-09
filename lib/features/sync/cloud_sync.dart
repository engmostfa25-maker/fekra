import 'dart:async';
import 'dart:convert';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'single_flight.dart';
import 'state_merge.dart';

/// Master switch. TEST BUILD: on while the two-phone test runs.
const bool kEnableCloudSync = true;

/// Syncs the app state snapshot to `public.user_state` for the signed-in user.
///
/// The only write path is: read the account copy, merge it with this device,
/// apply the result, then write it back guarded by the version that was read.
/// Nothing is ever pushed blind, and nothing is pushed before the account copy
/// has been read.
class CloudSync {
  CloudSync._();

  static const _uidKey = 'fekra_sync_uid';
  static const _baseKey = 'fekra_sync_base_v2';
  static const _tombKey = 'fekra_sync_tomb_v2';
  static const _backupKey = 'fekra_app_state_v1_prebackup';
  static const _localAtKey = 'fekra_state_local_at';

  /// عدّاد بيزيد مع كل حفظ محلي، وعلامة بقيمته أول ما التطبيق يفتح.
  ///
  /// الساعة على الموبايل مش دليل: جهاز ساعته متأخرة كان ممكن يخسر تعديل لسه
  /// حاصله لنسخة أقدم على السيرفر. المقارنة بقت بالعدّاد مش بالوقت.
  static const String localSeqKey = 'fekra_state_local_seq';
  static const String sessionStartSeqKey = 'fekra_state_session_start_seq';

  static Timer? _debounce;
  static bool _applying = false;
  static bool _pulled = false;
  static final SingleFlight<bool> _flight = SingleFlight<bool>();
  static bool _again = false;
  static int _conflicts = 0;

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

  /// True once this session has read the account copy at least once.
  static bool get hasPulled => _pulled;

  /// Called when the account changes or on sign-out.
  static void reset() {
    _debounce?.cancel();
    _pulled = false;
    _conflicts = 0;
  }

  /// Debounced sync after a local change. Safe to call on every edit.
  static void scheduleSync(
    Map<String, dynamic> Function() readLocal,
    FutureOr<void> Function(Map<String, dynamic>) apply,
  ) {
    if (_applying) return;
    _debounce?.cancel();
    _debounce = Timer(const Duration(seconds: 3), () {
      unawaited(syncNow(readLocal: readLocal, apply: apply));
    });
  }

  /// Pull, merge, apply, write. Returns true when the account copy was read
  /// (so the caller knows the device is in sync with the account). Never
  /// throws.
  /// One sync at a time. A call that arrives while a sync is running waits for
  /// that same sync and gets its real result, and asks for one more pass so a
  /// change made during the sync is not lost.
  static Future<bool> syncNow({
    required Map<String, dynamic> Function() readLocal,
    required FutureOr<void> Function(Map<String, dynamic>) apply,
  }) {
    if (_flight.isRunning) _again = true;
    return _flight.run(() => _runSync(readLocal: readLocal, apply: apply));
  }

  static Future<bool> _runSync({
    required Map<String, dynamic> Function() readLocal,
    required FutureOr<void> Function(Map<String, dynamic>) apply,
  }) async {
    var ok = false;
    try {
      var guard = 0;
      do {
        _again = false;
        ok = await _syncOnce(readLocal: readLocal, apply: apply);
        guard++;
      } while (_again && guard < 4);
    } catch (e) {
      debugPrint('CloudSync sync failed: $e');
    }
    return ok;
  }

  /// Kept for callers that only want the merged snapshot; prefer [syncNow].
  static Future<Map<String, dynamic>?> pullAndMerge(
    Map<String, dynamic> localSnapshot,
  ) async {
    final result = await _pull(localSnapshot);
    return result?.merged;
  }

  static Future<bool> _syncOnce({
    required Map<String, dynamic> Function() readLocal,
    required FutureOr<void> Function(Map<String, dynamic>) apply,
  }) async {
    final uid = _userId;
    if (uid == null) return false;
    if (!await _connectionAllowsSync()) return false;

    final prefs = await SharedPreferences.getInstance();
    var local = readLocal();

    final prevUid = prefs.getString(_uidKey);
    if (prevUid != null && prevUid != uid) {
      // A different account is signed in on this device: its copy must not be
      // mixed with the previous account's local data.
      await prefs.setString('${_backupKey}_$prevUid', jsonEncode(local));
      local = <String, dynamic>{};
    }
    await prefs.setString(_uidKey, uid);

    final tombstones = _readJsonMap(prefs.getString('${_tombKey}_$uid'));
    if (tombstones.isNotEmpty) local = {...local, 'deleted': tombstones};

    final pulled = await _pull(local);
    _pulled = true;
    if (pulled == null) return false;

    var merged = pulled.merged;
    final remote = pulled.remote;
    final remoteAtRaw = pulled.updatedAt;

    // الـtombstones المحلية اللي الحساب مابقاش فاكرها وأقدم من آخر تحديث ليه
    // بتتشال، وبعدها بنعيد الدمج مرة واحدة. ده مسار الاسترجاع: بعد ما الحساب
    // يتصلّح، العناصر اللي على الجهاز بترجع بدل ما تفضل محجوبة للأبد.
    final typedTombstones = <String, Map<String, String>>{};
    tombstones.forEach((list, bucket) {
      if (bucket is Map) {
        typedTombstones[list] = {
          for (final e in bucket.entries) e.key.toString(): e.value.toString(),
        };
      }
    });
    final prunedTombstones = pruneStaleTombstones(
      local: typedTombstones,
      remoteDeleted: readTombstones(remote),
      remoteUpdatedAt: DateTime.tryParse(remoteAtRaw ?? ''),
    );
    if (jsonEncode(prunedTombstones) != jsonEncode(typedTombstones)) {
      if (prunedTombstones.isEmpty) {
        await prefs.remove('${_tombKey}_$uid');
      } else {
        await prefs.setString('${_tombKey}_$uid', jsonEncode(prunedTombstones));
      }
      _again = true;
      return false;
    }

    // بوابة أخيرة: لو نتيجة الدمج بروفايل فاضي والسيرفر عنده بروفايل مليان،
    // بناخد بروفايل السيرفر زي ما هو. مفيش كتابة بتمسح بروفايل حد.
    if (wouldWipeProfile(merged, remote)) {
      merged = {...merged, 'profile': remote!['profile']};
    }

    // One-time safety copy of the local state before the first merge.
    if (prefs.getString(_backupKey) == null) {
      await prefs.setString(_backupKey, jsonEncode(local));
    }

    final mergedTombstones = merged['deleted'];
    if (mergedTombstones is Map) {
      await prefs.setString('${_tombKey}_$uid', jsonEncode(mergedTombstones));
    }

    if (!sameSnapshot(merged, local)) {
      _applying = true;
      try {
        await apply(merged);
      } finally {
        _applying = false;
      }
    }

    if (remote == null) {
      if (isEmptySnapshot(merged)) return true;
      final wrote = await _write(uid, merged, expectedUpdatedAt: null);
      if (wrote) await _saveBase(uid, merged);
      return wrote;
    }

    if (sameSnapshot(merged, remote)) {
      await _saveBase(uid, merged);
      return true;
    }

    final wrote = await _write(uid, merged, expectedUpdatedAt: remoteAtRaw);
    if (wrote) {
      await _saveBase(uid, merged);
      _conflicts = 0;
      return true;
    }

    // Someone else wrote between our read and our write: read again, merge
    // again, write again.
    _conflicts++;
    if (_conflicts <= 3) _again = true;
    return true;
  }

  static Map<String, dynamic> _readJsonMap(String? raw) {
    if (raw == null || raw.isEmpty) return <String, dynamic>{};
    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map) return Map<String, dynamic>.from(decoded);
    } catch (_) {}
    return <String, dynamic>{};
  }

  static Future<void> _saveBase(String uid, Map<String, dynamic> snapshot) async {
    try {
      final p = await SharedPreferences.getInstance();
      await p.setString('${_baseKey}_$uid', jsonEncode(stripForUpload(snapshot)));
    } catch (_) {}
  }

  static Future<String?> _readBase(String uid) async {
    try {
      final p = await SharedPreferences.getInstance();
      return p.getString('${_baseKey}_$uid');
    } catch (_) {
      return null;
    }
  }

  static Future<_Pulled?> _pull(Map<String, dynamic> local) async {
    final uid = _userId;
    if (uid == null) return null;
    if (!await _connectionAllowsSync()) return null;
    try {
      final prefs = await SharedPreferences.getInstance();
      final row = await Supabase.instance.client
          .from('user_state')
          .select('state, updated_at')
          .eq('user_id', uid)
          .maybeSingle()
          .timeout(const Duration(seconds: 20));

      final localAt = DateTime.tryParse(prefs.getString(_localAtKey) ?? '') ??
          DateTime.fromMillisecondsSinceEpoch(0, isUtc: true);
      final localSeq = prefs.getInt(localSeqKey) ?? 0;
      final sessionStartSeq = prefs.getInt(sessionStartSeqKey) ?? 0;
      final localWrittenThisSession = localSeq > sessionStartSeq;

      if (row == null) {
        return _Pulled(
          merged: local,
          remote: null,
          updatedAt: null,
        );
      }

      final remote = Map<String, dynamic>.from(row['state'] as Map? ?? {});
      final remoteAt = DateTime.tryParse(row['updated_at'] as String? ?? '') ??
          DateTime.fromMillisecondsSinceEpoch(0, isUtc: true);

      Map<String, dynamic>? base;
      final rawBase = await _readBase(uid);
      if (rawBase != null && rawBase.isNotEmpty) {
        try {
          final decoded = jsonDecode(rawBase);
          if (decoded is Map) base = Map<String, dynamic>.from(decoded);
        } catch (_) {}
      }

      final merged = mergeSnapshots(
        local: local,
        remote: remote,
        base: base,
        localAt: localAt,
        remoteAt: remoteAt,
        localWrittenThisSession: localWrittenThisSession,
      );
      return _Pulled(
        merged: merged,
        remote: remote,
        updatedAt: row['updated_at'] as String?,
      );
    } catch (e) {
      debugPrint('CloudSync pull failed: $e');
      return null;
    }
  }

  /// Writes the snapshot. With [expectedUpdatedAt] the write only lands when
  /// the row still has that version; returns false when someone else wrote in
  /// the meantime.
  static Future<bool> _write(
    String uid,
    Map<String, dynamic> snapshot, {
    required String? expectedUpdatedAt,
  }) async {
    final payload = {
      'state': stripForUpload(snapshot),
      'updated_at': DateTime.now().toUtc().toIso8601String(),
    };
    final client = Supabase.instance.client;
    if (expectedUpdatedAt == null) {
      await client.from('user_state').upsert({'user_id': uid, ...payload});
      return true;
    }
    final res = await client
        .from('user_state')
        .update(payload)
        .eq('user_id', uid)
        .eq('updated_at', expectedUpdatedAt)
        .select('user_id')
        .timeout(const Duration(seconds: 20));
    return (res as List).isNotEmpty;
  }

  /// Real manual sync from Settings.
  static Future<bool> pushNow(
    Map<String, dynamic> Function() snapshot,
    FutureOr<void> Function(Map<String, dynamic>)? apply,
  ) async {
    return syncNow(
      readLocal: snapshot,
      apply: apply ?? (_) {},
    );
  }

  static Future<void> deleteRemote() async {
    final uid = _userId;
    if (uid == null) return;
    try {
      await Supabase.instance.client.from('user_state').delete().eq('user_id', uid);
      final p = await SharedPreferences.getInstance();
      await p.remove('${_baseKey}_$uid');
      await p.remove('${_tombKey}_$uid');
    } catch (_) {}
  }
}

class _Pulled {
  final Map<String, dynamic> merged;
  final Map<String, dynamic>? remote;
  final String? updatedAt;

  const _Pulled({
    required this.merged,
    required this.remote,
    required this.updatedAt,
  });
}
