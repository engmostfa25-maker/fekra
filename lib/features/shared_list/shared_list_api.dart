import 'dart:async';

import 'package:supabase_flutter/supabase_flutter.dart';

import 'shared_list_models.dart';

/// العمليات اللي الشاشة محتاجاها. فيه تنفيذ على Supabase وتنفيذ وهمي للاختبار.
abstract class SharedListApi {
  Future<List<SharedList>> myLists();
  Future<SharedList> createList(String name);
  Future<SharedList> joinList(String code);
  Future<List<SharedListItem>> items(String listId);
  Future<void> addItem(String listId, String title);
  Future<void> setDone(String itemId, bool done);
  Future<void> deleteItem(String itemId);

  /// تغييرات القايمة لحظة بلحظة (Realtime). فاضي لو مش مدعوم.
  Stream<void> itemChanges(String listId);
}

/// التنفيذ الحقيقي: الجداول والدوال على Supabase.
class SupabaseSharedListApi implements SharedListApi {
  SupabaseSharedListApi([SupabaseClient? client])
      : supabase = client ?? Supabase.instance.client;

  final SupabaseClient supabase;

  String? get _uid => supabase.auth.currentUser?.id;

  @override
  Future<List<SharedList>> myLists() async {
    final rows = await supabase
        .from('shared_lists')
        .select('id, name, join_code, owner_id')
        .order('created_at');
    return (rows as List)
        .map((r) => SharedList.fromRow(Map<String, dynamic>.from(r as Map), myId: _uid))
        .toList();
  }

  @override
  Future<SharedList> createList(String name) async {
    final data = await supabase.rpc('create_shared_list', params: {'p_name': name});
    final row = data is List ? (data.first as Map) : (data as Map);
    return SharedList.fromRow(Map<String, dynamic>.from(row), myId: _uid);
  }

  @override
  Future<SharedList> joinList(String code) async {
    final trimmed = code.trim().toUpperCase();
    if (trimmed.isEmpty) throw const SharedListException('اكتب الكود الأول');
    try {
      final data = await supabase.rpc('join_shared_list', params: {'p_code': trimmed});
      final id = data is String ? data : (data is List ? data.first.toString() : '$data');
      final row = await supabase
          .from('shared_lists')
          .select('id, name, join_code, owner_id')
          .eq('id', id)
          .single();
      return SharedList.fromRow(Map<String, dynamic>.from(row), myId: _uid);
    } on PostgrestException catch (e) {
      if (e.message.contains('code_not_found')) {
        throw const SharedListException('الكود مش موجود، راجع الحروف');
      }
      rethrow;
    }
  }

  @override
  Future<List<SharedListItem>> items(String listId) async {
    final rows = await supabase
        .from('shared_list_items')
        .select('id, title, done')
        .eq('list_id', listId)
        .order('created_at');
    return (rows as List)
        .map((r) => SharedListItem.fromRow(Map<String, dynamic>.from(r as Map)))
        .toList();
  }

  @override
  Future<void> addItem(String listId, String title) async {
    final clean = title.trim();
    if (clean.isEmpty) return;
    await supabase.from('shared_list_items').insert({
      'list_id': listId,
      'title': clean,
      'created_by': _uid,
    });
  }

  @override
  Future<void> setDone(String itemId, bool done) async {
    await supabase.from('shared_list_items').update({
      'done': done,
      'updated_at': DateTime.now().toUtc().toIso8601String(),
    }).eq('id', itemId);
  }

  @override
  Future<void> deleteItem(String itemId) async {
    await supabase.from('shared_list_items').delete().eq('id', itemId);
  }

  @override
  Stream<void> itemChanges(String listId) {
    final controller = StreamController<void>();
    RealtimeChannel? channel;
    controller.onListen = () {
      channel = supabase.channel('shared_list_$listId');
      channel!
          .onPostgresChanges(
            event: PostgresChangeEvent.all,
            schema: 'public',
            table: 'shared_list_items',
            filter: PostgresChangeFilter(
              type: PostgresChangeFilterType.eq,
              column: 'list_id',
              value: listId,
            ),
            callback: (_) => controller.add(null),
          )
          .subscribe();
    };
    controller.onCancel = () async {
      final ch = channel;
      if (ch != null) await supabase.removeChannel(ch);
    };
    return controller.stream;
  }
}
