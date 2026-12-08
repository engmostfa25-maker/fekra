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
        changed = true;
      });
      if (changed) await prefs.setString(_scheduledKey, jsonEncode(kept));
      out.sort((a, b) => a.at.compareTo(b.at));
      return out;
    } catch (e) {
      debugPrint('NotificationLedger.upcoming failed: $e');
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
