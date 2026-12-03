/// Pure merge rules for the cloud state snapshot. No Flutter or Supabase
/// imports so they can be unit tested.
///
/// Rules (chosen so a merge never loses user data):
/// * Lists (events, transactions, people, commitments, goals) are united by
///   `id`. An item that exists on only one side is kept. When both sides have
///   the same id, the version from the newer snapshot wins.
/// * Sections (profile, settings, vault, flags) come from the newer snapshot,
///   except device-local keys, which always keep the local value.
/// * An empty side never wipes a non-empty one.
library;

const List<String> kSyncedLists = [
  'events',
  'transactions',
  'people',
  'commitments',
  'goals',
];

/// Keys that belong to this device and must not be overwritten by the cloud.
const Map<String, List<String>> kDeviceLocalKeys = {
  'settings': [
    'isPro',
    'appLockEnabled',
    'appLockMethod',
    'smsPermissionActive',
    'smsAutoSync',
    'lastSyncTime',
    'wifiOnlySync',
    'linkedGoogle',
    'linkedFacebook',
    'linkedPhone',
  ],
};

const List<String> kDeviceLocalTop = ['isGuest', 'authProviderName'];

bool isEmptySnapshot(Map<String, dynamic> m) => _isEmptyState(m);

bool _isEmptyState(Map<String, dynamic> m) {
  for (final k in kSyncedLists) {
    final v = m[k];
    if (v is List && v.isNotEmpty) return false;
  }
  final p = m['profile'];
  if (p is Map && (p['fullName'] as String? ?? '').isNotEmpty) return false;
  return true;
}

Map<String, dynamic> _copy(Map<String, dynamic> m) =>
    Map<String, dynamic>.from(m);

/// Removes device-local keys before a snapshot is uploaded.
Map<String, dynamic> stripForUpload(Map<String, dynamic> snapshot) {
  final out = _copy(snapshot);
  for (final k in kDeviceLocalTop) {
    out.remove(k);
  }
  kDeviceLocalKeys.forEach((section, keys) {
    final s = out[section];
    if (s is Map) {
      final c = Map<String, dynamic>.from(s);
      for (final k in keys) {
        c.remove(k);
      }
      out[section] = c;
    }
  });
  return out;
}

List<dynamic> _mergeList(
  List<dynamic> local,
  List<dynamic> remote,
  bool remoteIsNewer,
) {
  final byId = <String, dynamic>{};
  final order = <String>[];
  void put(dynamic item, bool overwrite) {
    if (item is! Map) return;
    final id = item['id']?.toString();
    if (id == null || id.isEmpty) return;
    if (!byId.containsKey(id)) {
      order.add(id);
      byId[id] = item;
    } else if (overwrite) {
      byId[id] = item;
    }
  }

  for (final i in local) {
    put(i, false);
  }
  for (final i in remote) {
    put(i, remoteIsNewer);
  }
  return [for (final id in order) byId[id]];
}

/// Returns the merged snapshot to keep on this device (and upload).
Map<String, dynamic> mergeSnapshots({
  required Map<String, dynamic> local,
  required Map<String, dynamic> remote,
  required DateTime localAt,
  required DateTime remoteAt,
}) {
  if (_isEmptyState(remote)) return _copy(local);
  if (_isEmptyState(local)) {
    final out = _copy(remote);
    // Keep this device's own device-local values.
    for (final k in kDeviceLocalTop) {
      if (local.containsKey(k)) out[k] = local[k];
    }
    kDeviceLocalKeys.forEach((section, keys) {
      final ls = local[section];
      final rs = out[section];
      if (ls is Map && rs is Map) {
        final c = Map<String, dynamic>.from(rs);
        for (final k in keys) {
          if (ls.containsKey(k)) c[k] = ls[k];
        }
        out[section] = c;
      }
    });
    return out;
  }

  final remoteIsNewer = remoteAt.isAfter(localAt);
  final base = _copy(remoteIsNewer ? remote : local);

  for (final k in kSyncedLists) {
    final l = (local[k] as List?) ?? const [];
    final r = (remote[k] as List?) ?? const [];
    base[k] = _mergeList(l, r, remoteIsNewer);
  }
  for (final k in kDeviceLocalTop) {
    if (local.containsKey(k)) {
      base[k] = local[k];
    } else {
      base.remove(k);
    }
  }
  kDeviceLocalKeys.forEach((section, keys) {
    final ls = local[section];
    final bs = base[section];
    if (bs is Map) {
      final c = Map<String, dynamic>.from(bs);
      for (final k in keys) {
        if (ls is Map && ls.containsKey(k)) {
          c[k] = ls[k];
        } else {
          c.remove(k);
        }
      }
      base[section] = c;
    }
  });
  return base;
}
