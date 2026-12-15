/// Pure merge rules for the cloud state snapshot. No Flutter or Supabase
/// imports so they can be unit tested.
///
/// The rule that matters most: a device that has nothing of its own must never
/// replace what the account already holds. So the merge is three-way when a
/// baseline exists (the last snapshot this device and the server agreed on),
/// and server-first when it does not:
///
/// * Sections (profile, settings, vault, muslim) are merged field by field.
///   A whole section is never replaced, so one missing number on the device
///   cannot wipe the account's copy of it.
/// * Lists (events, transactions, people, commitments, goals, projects,
///   offlineVoiceLogs, skills, skillSteps) are united by `id`. An item that exists on one
///   side only is kept. When both sides have the same id, the side that
///   actually changed it since the baseline wins.
/// * Deletions are recorded as tombstones so a deleted item does not come back
///   from the other phone.
/// * An empty side never wipes a non-empty one, and a blank value never
///   overwrites a real one.
library;

import 'dart:convert';

/// Bumped when the snapshot shape changes.
const int kSnapshotVersion = 2;

/// Lists merged item by item, by id.
const List<String> kSyncedLists = [
  'events',
  'transactions',
  'people',
  'commitments',
  'goals',
  'projects',
  'offlineVoiceLogs',
  'skills',
  'skillSteps',
  'templates',
  'goalPlans',
  'kids',
  'habits',
  'habitDays',
  'kidLessons',
];

/// Map sections merged field by field.
const List<String> kSyncedSections = ['profile', 'settings', 'vault', 'muslim'];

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

/// مفاتيح بتفضل على الجهاز ومابتترفعش للسحابة خالص.
///
/// `medications` و`cycle` بيانات صحية (دوا، جرعات، دورة شهرية). القرار إنها
/// تفضل على الجهاز لحد ما المستخدم يقرر غير كده، فمابتتدخلش في الـsnapshot
/// المرفوع ولا في نسخة الأساس اللي بتتحفظ قبل الدمج. الدمج بيمسك القيمة
/// المحلية من [_keepDeviceLocal] ومن دمج الأقسام.
const List<String> kDeviceLocalTop = [
  'isGuest',
  'authProviderName',
  'medications',
  'cycle',
  'water',
  'weight',
];

/// مفاتيح الصفر فيها قيمة حقيقية مش "فاضي": الساعة 12 ص بتتخزن 0، وسنة
/// التخرج 0 معناها لسه، وسنوات الخبرة 0 معناها خريج جديد. isBlankValue بتعتبر
/// أي صفر "فاضي" عشان قيمة افتراضية ما تمسحش قيمة حقيقية، والقاعدة دي لو
/// وصلت للمفاتيح دي، الدمج بيرجّع قيمة الحساب القديمة وضربة المستخدم بتضيع.
const Map<String, List<String>> kZeroIsMeaningful = {
  'profile': ['workStartHour', 'workEndHour', 'yearsExperience', 'graduationYear'],
};

/// Tombstones older than this are dropped from the snapshot.
const Duration kTombstoneTtl = Duration(days: 90);

/// True for values that carry no information: null, an empty string, zero,
/// an empty list or map. Used so a default value never overwrites real data.
bool isBlankValue(dynamic v) {
  if (v == null) return true;
  if (v is String) return v.trim().isEmpty;
  if (v is num) return v == 0;
  if (v is List) return v.isEmpty;
  if (v is Map) return v.isEmpty;
  return false;
}

bool _same(dynamic a, dynamic b) {
  if (identical(a, b)) return true;
  try {
    return jsonEncode(a) == jsonEncode(b);
  } catch (_) {
    return a == b;
  }
}

bool _sameSnapshot(Map<String, dynamic> a, Map<String, dynamic> b) {
  try {
    return jsonEncode(stripForUpload(a)) == jsonEncode(stripForUpload(b));
  } catch (_) {
    return false;
  }
}

/// True when the snapshot holds something worth keeping for this account.
/// A display name alone does not count: Google fills that in on every fresh
/// install, and that was exactly what used to make an empty device look full.
bool hasUserData(Map<String, dynamic> m) {
  for (final k in kSyncedLists) {
    final v = m[k];
    if (v is List && v.isNotEmpty) return true;
  }
  final p = m['profile'];
  if (p is Map) {
    for (final k in ['profession', 'targetSkill', 'avatarUrl', 'specialization', 'cvPath']) {
      final v = p[k];
      if (v is String && v.trim().isNotEmpty) return true;
    }
    final salary = p['monthlySalary'];
    if (salary is num && salary != 0) return true;
  }
  final v = m['vault'];
  if (v is Map && (v['enabled'] == true || !isBlankValue(v['trustedName']))) {
    return true;
  }
  final muslim = m['muslim'];
  if (muslim is Map && muslim.isNotEmpty) return true;
  return false;
}

bool isEmptySnapshot(Map<String, dynamic> m) => !hasUserData(m);

bool sameSnapshot(Map<String, dynamic> a, Map<String, dynamic> b) =>
    _sameSnapshot(a, b);

Map<String, dynamic> _copy(Map<String, dynamic> m) =>
    Map<String, dynamic>.from(m);

/// البروفايل فاضي: مفيش اسم ولا مهنة ولا تخصص ولا مهارة ولا صورة ولا سي في،
/// ومفيش مرتب. ده بروفايل جهاز لسه ما وصلوش حاجة، أو جهاز اتمسح.
bool isBlankProfile(Map<String, dynamic>? snapshot) {
  final p = snapshot?['profile'];
  if (p is! Map) return true;
  // الاسم لوحده مش بروفايل: جوجل بتحط اسم العرض في أي تثبيت جديد، وبروفايل
  // فيه "Mr Mostafa" بس مش دليل إن الجهاز عنده حاجة تستاهل تكتب فوق الحساب.
  for (final k in [
    'profession',
    'specialization',
    'targetSkill',
    'avatarUrl',
    'cvPath',
  ]) {
    final v = p[k];
    if (v is String && v.trim().isNotEmpty) return false;
  }
  final salary = p['monthlySalary'];
  if (salary is num && salary != 0) return false;
  return true;
}

/// بوابة أخيرة قبل الكتابة: ما ينفعش نرفع بروفايل فاضي على حساب عنده بروفايل.
/// بترجع true لما الكتابة لازم تتوقف.
bool wouldWipeProfile(
  Map<String, dynamic> merged,
  Map<String, dynamic>? remote,
) {
  if (remote == null) return false;
  return isBlankProfile(merged) && !isBlankProfile(remote);
}

/// Removes device-local keys and stale tombstones before a snapshot is
/// uploaded.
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
  final deleted = out['deleted'];
  if (deleted is Map) {
    out['deleted'] = _pruneTombstones(deleted);
  }
  return out;
}

Map<String, dynamic> _pruneTombstones(Map deleted) {
  final cutoff = DateTime.now().toUtc().subtract(kTombstoneTtl);
  final out = <String, dynamic>{};
  deleted.forEach((listName, ids) {
    if (ids is! Map) return;
    final kept = <String, dynamic>{};
    ids.forEach((id, at) {
      final t = DateTime.tryParse(at?.toString() ?? '');
      if (t != null && t.toUtc().isAfter(cutoff)) kept[id.toString()] = at;
    });
    if (kept.isNotEmpty) out[listName.toString()] = kept;
  });
  return out;
}

/// Tombstones from one side, as `{listName: {id: iso}}`.
Map<String, Map<String, String>> _readTombstones(Map<String, dynamic> m) {
  final out = <String, Map<String, String>>{};
  final deleted = m['deleted'];
  if (deleted is! Map) return out;
  deleted.forEach((listName, ids) {
    if (ids is! Map) return;
    final entry = <String, String>{};
    ids.forEach((id, at) => entry[id.toString()] = at?.toString() ?? '');
    if (entry.isNotEmpty) out[listName.toString()] = entry;
  });
  return out;
}

Map<String, dynamic> _writeTombstones(Map<String, Map<String, String>> t) {
  final out = <String, dynamic>{};
  t.forEach((listName, ids) {
    if (ids.isNotEmpty) out[listName] = Map<String, String>.from(ids);
  });
  return out;
}

/// Keeps this device's own values for keys that must never come from the
/// cloud.
Map<String, dynamic> _keepDeviceLocal(
  Map<String, dynamic> winner,
  Map<String, dynamic> local,
) {
  final out = _copy(winner);
  for (final k in kDeviceLocalTop) {
    if (local.containsKey(k)) {
      out[k] = local[k];
    } else {
      out.remove(k);
    }
  }
  kDeviceLocalKeys.forEach((section, keys) {
    final ls = local[section];
    final ws = out[section];
    if (ws is Map) {
      final c = Map<String, dynamic>.from(ws);
      for (final k in keys) {
        if (ls is Map && ls.containsKey(k)) {
          c[k] = ls[k];
        } else {
          c.remove(k);
        }
      }
      out[section] = c;
    } else if (ls is Map) {
      final c = <String, dynamic>{};
      for (final k in keys) {
        if (ls.containsKey(k)) c[k] = ls[k];
      }
      out[section] = c;
    }
  });
  return out;
}

dynamic _mergeField(
  dynamic lv,
  dynamic rv,
  dynamic bv, {
  required bool hasBase,
  required bool remoteIsNewer,
  required bool localFirst,
  bool zeroIsMeaningful = false,
}) {
  // الصفر قيمة حقيقية في مفاتيح زي ساعات العمل (12 ص = 0)، فما ينفعش
  // يتحسب "فاضي" ويسيب الحساب يكسب بالقديم.
  final lBlank = zeroIsMeaningful ? lv == null : isBlankValue(lv);
  final rBlank = zeroIsMeaningful ? rv == null : isBlankValue(rv);
  if (!hasBase) {
    // No baseline: this device has never synced this account. The account's
    // copy is the authority; the device only fills what the account lacks.
    if (localFirst) {
      return lBlank ? rv : lv;
    }
    return rBlank ? lv : rv;
  }
  // الفاضي ما يكسبش الحقيقي في أي فرع، قبل أي مقارنة بالـbaseline.
  // ده اللي كان بيمسح البروفايل: جهاز رجع للقيم الافتراضية (يعني المحلي
  // اتغير) والسيرفر ما اتغيرش، فالقاعدة القديمة كانت بترجّع المحلي الفاضي
  // وتكتبه فوق نسخة الحساب. الثمن: مسح خانة من جهاز واحد مش هينتشر لوحده
  // والسيرفر عنده قيمة — بنعتمد على بوابة الكتابة تحت كمان.
  if (lBlank && !rBlank) return rv;
  if (rBlank && !lBlank) return lv;
  final localChanged = !_same(lv, bv);
  final remoteChanged = !_same(rv, bv);
  if (localChanged && !remoteChanged) return lv;
  if (remoteChanged && !localChanged) return rv;
  if (!localChanged && !remoteChanged) return rv ?? lv;
  return remoteIsNewer ? rv : lv;
}

Map<String, dynamic> _mergeSection(
  String section,
  Map<String, dynamic> local,
  Map<String, dynamic> remote,
  Map<String, dynamic>? base, {
  required bool remoteIsNewer,
  required bool localFirst,
}) {
  final keys = <String>{
    ...local.keys,
    ...remote.keys,
    ...?base?.keys,
  };
  final out = <String, dynamic>{};
  for (final k in keys) {
    final lv = local[k];
    final rv = remote[k];
    if (kDeviceLocalKeys[section]?.contains(k) == true) {
      if (local.containsKey(k)) out[k] = lv;
      continue;
    }
    out[k] = _mergeField(
      lv,
      rv,
      base?[k],
      hasBase: base != null,
      remoteIsNewer: remoteIsNewer,
      localFirst: localFirst,
      zeroIsMeaningful: kZeroIsMeaningful[section]?.contains(k) == true,
    );
  }
  return out;
}

/// بيشيل الـtombstones المحلية اللي الحساب نفسه مابقاش فاكرها وأقدم من آخر
/// تحديث ليه. ده اللي بيرجّع العناصر اللي اتمسحت غلط بعد ما الحساب يتصلّح:
/// لو السحابة مفيهاش tombstone للعنصر، يبقى مفيش حاجة تمنع رجوعه.
Map<String, Map<String, String>> pruneStaleTombstones({
  required Map<String, Map<String, String>> local,
  required Map<String, Map<String, String>> remoteDeleted,
  required DateTime? remoteUpdatedAt,
}) {
  if (local.isEmpty || remoteUpdatedAt == null) return local;
  final kept = <String, Map<String, String>>{};
  local.forEach((list, bucket) {
    final keep = <String, String>{};
    final accountDeleted = remoteDeleted[list] ?? const <String, String>{};
    bucket.forEach((id, at) {
      if (accountDeleted.containsKey(id)) {
        // الحساب نفسه لسه معتبره محذوف: نحترمه.
        keep[id] = at;
        return;
      }
      final when = DateTime.tryParse(at);
      if (when != null && when.isBefore(remoteUpdatedAt)) return; // قديم ومتنسي
      keep[id] = at;
    });
    if (keep.isNotEmpty) kept[list] = keep;
  });
  return kept;
}

/// نسخة عامة من [_readTombstones] عشان المزامنة تقدر تقارن.
Map<String, Map<String, String>> readTombstones(Map<String, dynamic>? snapshot) =>
    _readTombstones(snapshot ?? const <String, dynamic>{});

/// وقت آخر تعديل للسجل زي ما هو مكتوب جواه. null لو السجل مش بيقول.
DateTime? _itemStamp(dynamic item) {
  if (item is! Map) return null;
  for (final k in ['updatedAt', 'updated_at', 'createdAt', 'created_at']) {
    final v = item[k];
    if (v == null) continue;
    if (v is num) {
      return DateTime.fromMillisecondsSinceEpoch(v.toInt(), isUtc: true);
    }
    final t = DateTime.tryParse(v.toString());
    if (t != null) return t.toUtc();
  }
  return null;
}

/// الـtombstone بيمسح اللي كان موجود وقت المسح. لو السجل نفسه أحدث من
/// الـtombstone، يبقى اتعمل أو اتعدّل بعده، ومينفعش يختفي بسببه. ولو السجل
/// مش بيقول وقته، بنحترم الـtombstone زي الأول لأننا مش قادرين نثبت العكس.
bool _survivesTombstone(
  String id,
  Map<String, dynamic> localById,
  Map<String, dynamic> remoteById,
  String? at,
) {
  final when = DateTime.tryParse(at ?? '');
  if (when == null) return false;
  final deletedAt = when.toUtc();
  final localStamp = _itemStamp(localById[id]);
  if (localStamp != null && localStamp.isAfter(deletedAt)) return true;
  final remoteStamp = _itemStamp(remoteById[id]);
  if (remoteStamp != null && remoteStamp.isAfter(deletedAt)) return true;
  return false;
}

/// نفس السجل لو المفتاح اتغيّر: العنوان + وقت البداية.
/// ده اللي بيمنع إن تغيير مفتاح يتحسب مسح.
String? _recordIdentity(dynamic item) {
  if (item is! Map) return null;
  final title = item['title']?.toString().trim() ?? '';
  final start = item['startTime']?.toString().trim() ?? '';
  if (title.isEmpty || start.isEmpty) return null;
  return '$title|$start';
}

/// السجل اللي في [items] وهو نفس [item] بس بمفتاح تاني.
dynamic _twinOf(dynamic item, Iterable<dynamic> items) {
  final identity = _recordIdentity(item);
  if (identity == null) return null;
  for (final other in items) {
    if (identical(other, item)) continue;
    if (_recordIdentity(other) == identity) return other;
  }
  return null;
}

/// بيكمّل نسخة السحابة بالحقول الناقصة من النسخة المحلية، من غير ما يكتب فوق
/// أي حاجة السحابة بتقولها.
Map<String, dynamic> _carryOver(Map<String, dynamic> remote, Map local) {
  final out = Map<String, dynamic>.from(remote);
  local.forEach((key, value) {
    final k = key.toString();
    if (value == null) return;
    if (value is String && value.trim().isEmpty) return;
    if (!out.containsKey(k) || out[k] == null) out[k] = value;
  });
  return out;
}

List<dynamic> _mergeList(
  String name,
  List<dynamic> local,
  List<dynamic> remote,
  List<dynamic>? base, {
  required bool remoteIsNewer,
  required bool localFirst,
  required Map<String, String> tombstones,
  required bool localHasData,
  required bool remoteHasData,
}) {
  final byId = <String, dynamic>{};
  final order = <String>[];
  final baseById = <String, dynamic>{};

  void index(List<dynamic> items, Map<String, dynamic> into, List<String>? order) {
    for (final item in items) {
      if (item is! Map) continue;
      final id = item['id']?.toString();
      if (id == null || id.isEmpty) continue;
      if (!into.containsKey(id)) {
        into[id] = item;
        order?.add(id);
      }
    }
  }

  final localById = <String, dynamic>{};
  index(local, localById, null);
  final remoteById = <String, dynamic>{};
  index(remote, remoteById, null);
  if (base != null) index(base, baseById, null);

  // السجلات المحلية اللي مالهاش مفتاح في السحابة: ممكن تكون نفس السجل بمفتاح
  // جديد، مش سجل متمسوح.
  final localOrphans = [
    for (final entry in localById.entries)
      if (!remoteById.containsKey(entry.key)) entry.value,
  ];

  final ids = <String>[];
  for (final item in [...local, ...remote]) {
    if (item is! Map) continue;
    final id = item['id']?.toString();
    if (id == null || id.isEmpty || ids.contains(id)) continue;
    ids.add(id);
  }

  for (final id in ids) {
    if (tombstones.containsKey(id) &&
        !_survivesTombstone(id, localById, remoteById, tombstones[id])) {
      continue;
    }
    final li = localById[id];
    final ri = remoteById[id];
    final bi = baseById[id];

    if (li != null && ri == null) {
      // Gone from the account: either this device never had the newer copy,
      // or the other side deleted it.
      // لو قايمة الحساب فاضية خالص، ده مش مسح مقصود بند واحد — دي نسخة ناقصة
      // وصلتنا (سحب فاضي بعد مسح أو كتابة ناقصة). بنسيب البيانات المحلية بدل
      // ما نحط tombstone على كل عنصر ونمسح الحساب.
      // الحكم على الجهاز كله مش على القايمة: جهاز فاضي خالص مش مسح، وجهاز
      // فيه داتا وقايمة فاضية يبقى المستخدم مسح آخر عناصرها.
      final remoteListEmpty = remoteById.isEmpty;
      if (base != null && bi != null && !remoteListEmpty) {
        // نفس السجل رجع بمفتاح جديد؟ يبقى المفتاح القديم اتغيّر، مش اتمسح.
        if (_twinOf(li, remoteById.values) != null) {
          continue;
        }
        // The account deleted it after the baseline: respect the deletion.
        tombstones[id] = DateTime.now().toUtc().toIso8601String();
        continue;
      }
      order.add(id);
      byId[id] = li;
      continue;
    }
    if (ri != null && li == null) {
      // نفس السجل موجود هنا بمفتاح قديم؟ يبقى المفتاح اتغيّر، مش اتمسح،
      // وبنكمّل نسخة السحابة بالحقول اللي عندنا.
      final twin = _twinOf(ri, localOrphans);
      if (twin is Map) {
        order.add(id);
        byId[id] = _carryOver(Map<String, dynamic>.from(ri), twin);
        continue;
      }
      // Gone from this device: a local deletion when the baseline had it.
      // ونفس الحكاية في الاتجاه التاني: جهاز فاضي مش معناه إنه مسح كل حاجة.
      if (base != null && bi != null && localHasData) {
        tombstones[id] = DateTime.now().toUtc().toIso8601String();
        continue;
      }
      order.add(id);
      byId[id] = ri;
      continue;
    }
    if (ri == null && li == null) continue;

    dynamic picked;
    if (base == null) {
      picked = localFirst ? (isBlankValue(li) ? ri : li) : ri;
    } else {
      final localChanged = !_same(li, bi);
      final remoteChanged = !_same(ri, bi);
      if (localChanged && !remoteChanged) {
        picked = li;
      } else if (remoteChanged && !localChanged) {
        picked = ri;
      } else if (!localChanged && !remoteChanged) {
        picked = ri;
      } else {
        picked = remoteIsNewer ? ri : li;
      }
    }
    order.add(id);
    byId[id] = picked;
  }

  // Items without an id cannot be matched; keep them from both sides once.
  final seen = <String>{};
  for (final item in [...local, ...remote]) {
    if (item is! Map) continue;
    final id = item['id']?.toString();
    if (id != null && id.isNotEmpty) continue;
    final key = jsonEncode(item);
    if (seen.add(key)) {
      order.add(key);
      byId[key] = item;
    }
  }

  return [for (final id in order) byId[id]];
}

/// Returns the merged snapshot to keep on this device (and upload).
///
/// [base] is the last snapshot this device and the server agreed on. When it
/// is null the device has never synced this account, so the account copy wins
/// and the device only fills gaps.
Map<String, dynamic> mergeSnapshots({
  required Map<String, dynamic> local,
  required Map<String, dynamic> remote,
  Map<String, dynamic>? base,
  required DateTime localAt,
  required DateTime remoteAt,
  bool localWrittenThisSession = false,
}) {
  final remoteIsNewer = remoteAt.isAfter(localAt);
  final localHasData = hasUserData(local);
  final remoteHasData = hasUserData(remote);

  if (!remoteHasData && localHasData) return _keepDeviceLocal(local, local);
  if (!localHasData && remoteHasData) return _keepDeviceLocal(remote, local);

  // No baseline yet (first sync on this device after an upgrade). A guest
  // using the app before signing in owns the local data on this phone, and so
  // does a device whose own real data is newer than the account copy. A
  // device with nothing of its own never gets this: that was the bug.
  //
  // [localWrittenThisSession] comes from a counter that goes up with every
  // save, not from the phone clock: a device whose clock runs behind used to
  // lose an edit it had just made to an older account copy. A snapshot
  // written after the app started is newer than anything the account holds.
  final localFirst = base == null &&
      (local['isGuest'] == true ||
          (localHasData &&
              (localWrittenThisSession || localAt.isAfter(remoteAt))));

  final out = <String, dynamic>{};
  out.addAll(remote);

  final sectionNames = <String>{
    ...kSyncedSections,
    ...local.keys.where((k) => local[k] is Map),
    ...remote.keys.where((k) => remote[k] is Map),
  };
  for (final section in sectionNames) {
    final l = local[section];
    final r = remote[section];
    final b = base?[section];
    if (l is! Map && r is! Map) continue;
    out[section] = _mergeSection(
      section,
      l is Map ? Map<String, dynamic>.from(l) : <String, dynamic>{},
      r is Map ? Map<String, dynamic>.from(r) : <String, dynamic>{},
      b is Map ? Map<String, dynamic>.from(b) : null,
      remoteIsNewer: remoteIsNewer,
      localFirst: localFirst,
    );
  }

  // Top-level scalars (hideBalances and anything added later).
  final scalarKeys = <String>{
    ...local.keys.where((k) => local[k] is! Map && local[k] is! List),
    ...remote.keys.where((k) => remote[k] is! Map && remote[k] is! List),
  }..removeAll([...kDeviceLocalTop, 'deleted', '_v', '_savedAt']);
  for (final k in scalarKeys) {
    out[k] = _mergeField(
      local[k],
      remote[k],
      base?[k],
      hasBase: base != null,
      remoteIsNewer: remoteIsNewer,
      localFirst: localFirst,
    );
  }

  final tombstones = <String, Map<String, String>>{};
  void addTombstones(Map<String, Map<String, String>> from) {
    from.forEach((listName, ids) {
      final bucket = tombstones.putIfAbsent(listName, () => <String, String>{});
      ids.forEach((id, at) {
        final prev = bucket[id];
        if (prev == null || prev.compareTo(at) < 0) bucket[id] = at;
      });
    });
  }

  addTombstones(_readTombstones(remote));
  addTombstones(_readTombstones(local));

  final listNames = <String>{
    ...kSyncedLists,
    ...local.keys.where((k) => local[k] is List),
    ...remote.keys.where((k) => remote[k] is List),
  }..remove('deleted');
  for (final name in listNames) {
    final l = (local[name] as List?) ?? const [];
    final r = (remote[name] as List?) ?? const [];
    final b = base?[name];
    final bucket = tombstones.putIfAbsent(name, () => <String, String>{});
    final merged = _mergeList(
      name,
      l,
      r,
      b is List ? b : null,
      remoteIsNewer: remoteIsNewer,
      localFirst: localFirst,
      tombstones: bucket,
      localHasData: localHasData,
      remoteHasData: remoteHasData,
    );
    out[name] = merged;
  }

  // Anything back in the list is not deleted any more.
  for (final name in listNames) {
    final bucket = tombstones[name];
    if (bucket == null || bucket.isEmpty) continue;
    final liveIds = <String>{
      for (final item in (out[name] as List? ?? const []))
        if (item is Map) item['id']?.toString() ?? '',
    };
    bucket.removeWhere((id, _) => liveIds.contains(id));
  }
  final pruned = <String, Map<String, String>>{};
  tombstones.forEach((k, v) {
    if (v.isNotEmpty) pruned[k] = v;
  });
  out['deleted'] = _writeTombstones(pruned);

  for (final k in kDeviceLocalTop) {
    if (local.containsKey(k)) {
      out[k] = local[k];
    } else {
      out.remove(k);
    }
  }
  out['_v'] = kSnapshotVersion;
  return out;
}
