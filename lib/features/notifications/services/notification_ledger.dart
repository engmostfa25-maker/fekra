import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// تنبيه متسجل في دفتر فكرة: الأيدي، والعنوان، والمعاد اللي اتظبط عليه.
class LedgerEntry {
  final int id;
  final String title;
  final DateTime at;

  const LedgerEntry({required this.id, required this.title, required this.at});
}

/// آخر خطأ حصل وقت الجدولة، عشان يبان في شاشة التشخيص بدل ما يضيع في اللوج.
class LedgerError {
  final DateTime at;
  final String where;
  final String message;

  const LedgerError({required this.at, required this.where, required this.message});
}

/// دفتر محلي لكل تنبيه اتظبط في النظام.
///
/// النظام بيرجّع الأيديهات المتظبطة بس، مش مواعيدها، فالسجل ده هو اللي بيخلي
/// شاشة التشخيص تقول «متظبط كام واحد فعلاً، وأقرب واحد إمتى» من غير تخمين.
/// كل حاجة هنا في SharedPreferences: مفيش شبكة ولا حساب.
class NotificationLedger {
  NotificationLedger._();

  static const String _scheduledKey = 'notif_ledger_v1';
  static const String _errorKey = 'notif_last_error_v1';
  static const String _blockedKey = 'notif_blocked_reason_v1';
  static const String _historyKey = 'notif_history_v1';

  static Map<String, dynamic> _read(SharedPreferences prefs) {
    final raw = prefs.getString(_scheduledKey);
    if (raw == null || raw.isEmpty) return <String, dynamic>{};
    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map) {
        return decoded.map((key, value) => MapEntry(key.toString(), value));
      }
    } catch (e) {
      debugPrint('NotificationLedger read failed: $e');
    }
    return <String, dynamic>{};
  }

  /// تنبيه اتظبط بنجاح.
  static Future<void> record({
    required int id,
    required String title,
    required DateTime at,
  }) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final map = _read(prefs);
      map['$id'] = {'t': title, 'at': at.millisecondsSinceEpoch};
      await prefs.setString(_scheduledKey, jsonEncode(map));
    } catch (e) {
      debugPrint('NotificationLedger.record failed: $e');
    }
  }

  /// تنبيه اتشال أو اتلغى.
  static Future<void> forget(int id) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final map = _read(prefs);
      if (map.remove('$id') == null) return;
      await prefs.setString(_scheduledKey, jsonEncode(map));
    } catch (e) {
      debugPrint('NotificationLedger.forget failed: $e');
    }
  }

  static Future<void> clear() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_scheduledKey);
    } catch (e) {
      debugPrint('NotificationLedger.clear failed: $e');
    }
  }

  /// اللي لسه جاي، مرتب بالأقرب. بيتنضف من اللي عدى في نفس القراءة.
  static Future<List<LedgerEntry>> upcoming() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final map = _read(prefs);
      final now = DateTime.now().millisecondsSinceEpoch;
      final kept = <String, dynamic>{};
      final past = <Map<String, dynamic>>[];
      final out = <LedgerEntry>[];
      var changed = false;
      map.forEach((key, value) {
        if (value is Map) {
          final at = (value['at'] as num?)?.toInt() ?? 0;
          if (at > now) {
            kept[key] = value;
            out.add(LedgerEntry(
              id: int.tryParse(key) ?? -1,
              title: value['t']?.toString() ?? '',
              at: DateTime.fromMillisecondsSinceEpoch(at),
            ));
            return;
          }
        }
        if (value is Map) {
          past.add(<String, dynamic>{
            'id': int.tryParse(key) ?? -1,
            't': value['t']?.toString() ?? '',
            'at': (value['at'] as num?)?.toInt() ?? 0,
          });
        }
        changed = true;
      });
      if (changed) {
        await prefs.setString(_scheduledKey, jsonEncode(kept));
        if (past.isNotEmpty) await _appendHistory(prefs, past);
      }
      out.sort((a, b) => a.at.compareTo(b.at));
      return out;
    } catch (e) {
      debugPrint('NotificationLedger.upcoming failed: $e');
      return const <LedgerEntry>[];
    }
  }

  /// بنحفظ اللي عدّى معاده في سجل صغير بدل ما نمسحه: الشاشة لازم تقدر
  /// تقول «التنبيه ده عدّى معاده وخرج من الطابور» ولا «لسه في الطابور».
  static Future<void> _appendHistory(
      SharedPreferences prefs, List<Map<String, dynamic>> fresh) async {
    try {
      final raw = prefs.getString(_historyKey);
      final list = <dynamic>[];
      if (raw != null && raw.isNotEmpty) {
        final decoded = jsonDecode(raw);
        if (decoded is List) list.addAll(decoded);
      }
      list.addAll(fresh);
      final trimmed = list.length > 30 ? list.sublist(list.length - 30) : list;
      await prefs.setString(_historyKey, jsonEncode(trimmed));
    } catch (e) {
      debugPrint('NotificationLedger history failed: $e');
    }
  }

  /// آخر التنبيهات اللي عدّى معادها، الأحدث الأول.
  static Future<List<LedgerEntry>> history() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_historyKey);
      if (raw == null || raw.isEmpty) return const <LedgerEntry>[];
      final decoded = jsonDecode(raw);
      if (decoded is! List) return const <LedgerEntry>[];
      final out = <LedgerEntry>[];
      for (final item in decoded) {
        if (item is! Map) continue;
        out.add(LedgerEntry(
          id: (item['id'] as num?)?.toInt() ?? -1,
          title: item['t']?.toString() ?? '',
          at: DateTime.fromMillisecondsSinceEpoch((item['at'] as num?)?.toInt() ?? 0),
        ));
      }
      out.sort((a, b) => b.at.compareTo(a.at));
      return out;
    } catch (e) {
      debugPrint('NotificationLedger.history failed: $e');
      return const <LedgerEntry>[];
    }
  }

  /// فشل في الجدولة. بيتسجل بالكامل، مش مجرد debugPrint.
  static Future<void> recordError({required String where, required Object error}) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        _errorKey,
        jsonEncode({
          'at': DateTime.now().millisecondsSinceEpoch,
          'where': where,
          'message': error.toString(),
        }),
      );
    } catch (e) {
      debugPrint('NotificationLedger.recordError failed: $e');
    }
  }

  static Future<LedgerError?> lastError() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_errorKey);
      if (raw == null || raw.isEmpty) return null;
      final decoded = jsonDecode(raw);
      if (decoded is! Map) return null;
      return LedgerError(
        at: DateTime.fromMillisecondsSinceEpoch((decoded['at'] as num?)?.toInt() ?? 0),
        where: decoded['where']?.toString() ?? '',
        message: decoded['message']?.toString() ?? '',
      );
    } catch (e) {
      debugPrint('NotificationLedger.lastError failed: $e');
      return null;
    }
  }

  static Future<void> clearError() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_errorKey);
    } catch (e) {
      debugPrint('NotificationLedger.clearError failed: $e');
    }
  }

  /// سبب إن التنبيهات متقفلة، لو كان اتسجل آخر مرة.
  static Future<void> setBlockedReason(String? reason) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      if (reason == null || reason.isEmpty) {
        await prefs.remove(_blockedKey);
      } else {
        await prefs.setString(_blockedKey, reason);
      }
    } catch (e) {
      debugPrint('NotificationLedger.setBlockedReason failed: $e');
    }
  }

  static Future<String?> blockedReason() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final reason = prefs.getString(_blockedKey);
      return (reason == null || reason.isEmpty) ? null : reason;
    } catch (_) {
      return null;
    }
  }
}

/// حالة تنبيه واحد زي ما نقدر نعرفها من بره: النظام مش بيقولنا «ضربت»،
/// بس بيفضل شايلها في طابوره لحد ما ينفّذها. فالتفريق كده:
/// - لسه معادها مجاش -> upcoming
/// - عدّى معادها ومش في الطابور -> fired (النظام نفّذها أو شالها)
/// - عدّى معادها ولسه في الطابور -> stuck، ودي الحالة اللي بتوجع المستخدم
enum AlertOutcome { upcoming, fired, stuck }

AlertOutcome alertOutcome({
  required DateTime at,
  required bool stillPending,
  required DateTime now,
}) {
  if (at.isAfter(now)) return AlertOutcome.upcoming;
  return stillPending ? AlertOutcome.stuck : AlertOutcome.fired;
}
