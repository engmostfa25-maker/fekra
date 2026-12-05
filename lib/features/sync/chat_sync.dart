import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'chat_merge.dart';
import 'cloud_sync.dart' show kEnableCloudSync;

/// Syncs companion chat history and memory summary to `public.user_chat`.
/// Local keys already use the signed-in user id as scope.
class ChatSync {
  ChatSync._();

  static const _historyPrefix = 'fekra_companion_history_v1';
  static const _memoryPrefix = 'fekra_companion_memory_v1';
  static const _atPrefix = 'fekra_companion_synced_at_v1';
  static Timer? _debounce;

  static String? get _uid {
    if (!kEnableCloudSync) return null;
    try {
      return Supabase.instance.client.auth.currentUser?.id;
    } catch (_) {
      return null;
    }
  }

  /// Merge the cloud copy into local prefs. Safe to call often. Never throws.
  static Future<void> pull() async {
    final uid = _uid;
    if (uid == null) return;
    try {
      final p = await SharedPreferences.getInstance();
      await p.reload();
      final row = await Supabase.instance.client
          .from('user_chat')
          .select('messages, memory, updated_at')
          .eq('user_id', uid)
          .maybeSingle();
      if (row == null) {
        await _push(uid);
        return;
      }
      final localRaw = p.getString('${_historyPrefix}_$uid');
      final localMsgs = localRaw == null ? <dynamic>[] : (jsonDecode(localRaw) as List);
      final remoteMsgs = (row['messages'] as List?) ?? const [];
      final merged = mergeChatMessages(localMsgs, remoteMsgs);
      final remoteAt = DateTime.tryParse(row['updated_at'] as String? ?? '') ??
          DateTime.fromMillisecondsSinceEpoch(0, isUtc: true);
      final localAt = DateTime.tryParse(p.getString('${_atPrefix}_$uid') ?? '') ??
          DateTime.fromMillisecondsSinceEpoch(0, isUtc: true);
      final memory = mergeChatMemory(
        local: p.getString('${_memoryPrefix}_$uid') ?? '',
        remote: (row['memory'] as String?) ?? '',
        localAt: localAt,
        remoteAt: remoteAt,
      );
      final changed = jsonEncode(merged) != jsonEncode(localMsgs) ||
          memory != (p.getString('${_memoryPrefix}_$uid') ?? '');
      if (changed) {
        await p.setString('${_historyPrefix}_$uid', jsonEncode(merged));
        await p.setString('${_memoryPrefix}_$uid', memory);
      }
      await p.setString('${_atPrefix}_$uid', remoteAt.toIso8601String());
      if (jsonEncode(merged) != jsonEncode(remoteMsgs)) await _push(uid);
    } catch (e) {
      debugPrint('ChatSync pull failed: $e');
    }
  }

  /// Call after local history/memory were saved.
  static void schedulePush() {
    final uid = _uid;
    if (uid == null) return;
    _debounce?.cancel();
    _debounce = Timer(const Duration(seconds: 3), () => _push(uid));
  }

  static Future<void> _push(String uid) async {
    try {
      final p = await SharedPreferences.getInstance();
      await p.reload();
      final raw = p.getString('${_historyPrefix}_$uid');
      final msgs = raw == null ? <dynamic>[] : (jsonDecode(raw) as List);
      final memory = p.getString('${_memoryPrefix}_$uid') ?? '';
      if (msgs.isEmpty && memory.isEmpty) return; // never upload an empty chat
      final now = DateTime.now().toUtc().toIso8601String();
      await Supabase.instance.client.from('user_chat').upsert({
        'user_id': uid,
        'messages': msgs,
        'memory': memory,
        'updated_at': now,
      });
      await p.setString('${_atPrefix}_$uid', now);
    } catch (e) {
      debugPrint('ChatSync push failed (retry on next message): $e');
    }
  }

  /// The user cleared the chat on purpose: remove the cloud copy too so it
  /// does not come back.
  static Future<void> clearRemote() async {
    final uid = _uid;
    if (uid == null) return;
    try {
      await Supabase.instance.client.from('user_chat').delete().eq('user_id', uid);
    } catch (_) {}
  }
}
