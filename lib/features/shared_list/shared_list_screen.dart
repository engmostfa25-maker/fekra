import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'shared_list_api.dart';
import 'shared_list_models.dart';

/// قايمة مشتريات مشتركة: تعمل قايمة، تبعت الكود، واللي معاك يضيف فيها.
class SharedListScreen extends StatefulWidget {
  const SharedListScreen({super.key, this.api});

  /// للاختبار: تنفيذ وهمي بدل Supabase.
  final SharedListApi? api;

  @override
  State<SharedListScreen> createState() => _SharedListScreenState();
}

class _SharedListScreenState extends State<SharedListScreen> {
  SharedListApi? _api;
  List<SharedList> _lists = const [];
  SharedList? _current;
  List<SharedListItem> _items = const [];
  bool _loading = true;
  bool _busy = false;
  String? _error;
  StreamSubscription<void>? _changes;
  final TextEditingController _addCtrl = TextEditingController();
  final TextEditingController _codeCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _changes?.cancel();
    _addCtrl.dispose();
    _codeCtrl.dispose();
    super.dispose();
  }

  String _message(Object e) {
    if (e is SharedListException) return e.message;
    return 'مش قادر أوصل للسيرفر دلوقتي. جرّب تاني لما النت يرجع.';
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final api = widget.api ?? SupabaseSharedListApi();
      _api = api;
      final lists = await api.myLists();
      if (!mounted) return;
      setState(() {
        _lists = lists;
        _loading = false;
        _current = lists.isEmpty ? null : (_current ?? lists.first);
      });
      if (_current != null) {
        _watch(_current!);
        await _loadItems();
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = _message(e);
      });
    }
  }

  /// بيسمع لتغييرات القايمة من الأجهزة التانية ويحدّث لوحده.
  void _watch(SharedList list) {
    _changes?.cancel();
    final api = _api;
    if (api == null) return;
    try {
      _changes = api.itemChanges(list.id).listen((_) => _loadItems());
    } catch (_) {
      // لو الـRealtime مش متاح، التحديث اليدوي بيقوم بالواجب.
    }
  }

  Future<void> _loadItems() async {
    final list = _current;
    final api = _api;
    if (list == null || api == null) return;
    try {
      final items = await api.items(list.id);
      if (!mounted) return;
      setState(() => _items = items);
    } catch (e) {
      if (mounted) setState(() => _error = _message(e));
    }
  }

  Future<void> _run(Future<void> Function() action) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await action();
    } catch (e) {
      if (mounted) setState(() => _error = _message(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _create() => _run(() async {
        final api = _api!;
        final list = await api.createList('قايمة المشتريات');
        if (!mounted) return;
        setState(() {
          _lists = [..._lists, list];
          _current = list;
          _items = const [];
        });
        _watch(list);
      });

  Future<void> _join(String code) => _run(() async {
        final api = _api!;
        final list = await api.joinList(code);
        if (!mounted) return;
        setState(() {
          if (!_lists.any((l) => l.id == list.id)) _lists = [..._lists, list];
          _current = list;
          _items = const [];
        });
        _watch(list);
        await _loadItems();
      });

  Future<void> _add() async {
    final text = _addCtrl.text.trim();
    final list = _current;
    final api = _api;
    if (text.isEmpty || list == null || api == null) return;
    _addCtrl.clear();
    await _run(() async {
      await api.addItem(list.id, text);
      await _loadItems();
    });
  }

  void _select(SharedList list) {
    setState(() {
      _current = list;
      _items = const [];
    });
    _watch(list);
    _loadItems();
  }

  Future<void> _askCode() async {
    _codeCtrl.clear();
    final code = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('انضم بكود'),
        content: TextField(
          controller: _codeCtrl,
          autofocus: true,
          textCapitalization: TextCapitalization.characters,
          decoration: const InputDecoration(hintText: 'الكود اللي وصلك'),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('إلغاء')),
          FilledButton(
            onPressed: () => Navigator.pop(context, _codeCtrl.text.trim()),
            child: const Text('انضم'),
          ),
        ],
      ),
    );
    if (code != null && code.isNotEmpty) await _join(code);
  }

  void _copyCode(String code) {
    Clipboard.setData(ClipboardData(text: code));
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text('الكود $code اتنسخ')));
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    Widget card({required Widget child}) => Container(
          margin: const EdgeInsets.only(bottom: 12),
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: theme.colorScheme.surface,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: theme.colorScheme.outlineVariant),
          ),
          child: child,
        );

    final current = _current;
    final doneCount = _items.where((i) => i.done).length;

    return Scaffold(
      appBar: AppBar(
        title: const Text('قايمة المشتريات'),
        actions: [
          IconButton(
            tooltip: 'تحديث',
            onPressed: _busy ? null : _load,
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
              children: [
                if (_error != null)
                  card(
                    child: Text(_error!,
                        style: TextStyle(color: theme.colorScheme.error, fontSize: 13)),
                  ),
                card(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const Text('قوايمك',
                          style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                      const SizedBox(height: 10),
                      if (_lists.isEmpty)
                        Text('مفيش قايمة لسه. اعمل واحدة وابعت الكود للي معاك.',
                            style: TextStyle(
                                fontSize: 13, color: theme.colorScheme.onSurfaceVariant))
                      else
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            for (final list in _lists)
                              ChoiceChip(
                                label: Text(list.name),
                                selected: current?.id == list.id,
                                onSelected: (_) => _select(list),
                              ),
                          ],
                        ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Expanded(
                            child: OutlinedButton.icon(
                              onPressed: _busy ? null : _create,
                              icon: const Icon(Icons.add, size: 18),
                              label: const Text('قايمة جديدة'),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: OutlinedButton.icon(
                              onPressed: _busy ? null : _askCode,
                              icon: const Icon(Icons.group_add_outlined, size: 18),
                              label: const Text('انضم بكود'),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                if (current != null)
                  card(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(current.name,
                                  style: const TextStyle(
                                      fontSize: 18, fontWeight: FontWeight.bold)),
                            ),
                            Text('$doneCount من ${_items.length}',
                                style: TextStyle(
                                    fontSize: 13, color: theme.colorScheme.onSurfaceVariant)),
                          ],
                        ),
                        const SizedBox(height: 6),
                        Row(
                          children: [
                            Text('كود المشاركة: ${current.joinCode}',
                                style: TextStyle(
                                    fontSize: 13,
                                    color: theme.colorScheme.onSurfaceVariant,
                                    // حروف الكود لاتينية، وخط الواجهة عربي، فالـ fallback
                                    // بيضمن إن الحروف تترسم على أي جهاز.
                                    fontFamilyFallback: const ['Roboto'])),
                            IconButton(
                              tooltip: 'انسخ الكود',
                              visualDensity: VisualDensity.compact,
                              onPressed: () => _copyCode(current.joinCode),
                              icon: const Icon(Icons.copy, size: 16),
                            ),
                          ],
                        ),
                        Divider(height: 16, color: theme.colorScheme.outlineVariant),
                        if (_items.isEmpty)
                          Padding(
                            padding: const EdgeInsets.symmetric(vertical: 8),
                            child: Text('القايمة فاضية. ضيف أول حاجة.',
                                style: TextStyle(
                                    fontSize: 13,
                                    color: theme.colorScheme.onSurfaceVariant)),
                          )
                        else
                          for (final item in _items)
                            Row(
                              children: [
                                Checkbox(
                                  value: item.done,
                                  onChanged: _busy
                                      ? null
                                      : (v) => _run(() async {
                                            await _api!.setDone(item.id, v ?? false);
                                            await _loadItems();
                                          }),
                                ),
                                Expanded(
                                  child: Text(
                                    item.title,
                                    style: TextStyle(
                                      fontSize: 15,
                                      decoration:
                                          item.done ? TextDecoration.lineThrough : null,
                                      color: item.done
                                          ? theme.colorScheme.onSurfaceVariant
                                          : theme.colorScheme.onSurface,
                                    ),
                                  ),
                                ),
                                IconButton(
                                  tooltip: 'شيل',
                                  visualDensity: VisualDensity.compact,
                                  onPressed: _busy
                                      ? null
                                      : () => _run(() async {
                                            await _api!.deleteItem(item.id);
                                            await _loadItems();
                                          }),
                                  icon: const Icon(Icons.close, size: 16),
                                ),
                              ],
                            ),
                        const SizedBox(height: 8),
                        Row(
                          children: [
                            Expanded(
                              child: TextField(
                                controller: _addCtrl,
                                textInputAction: TextInputAction.done,
                                onSubmitted: (_) => _add(),
                                decoration: const InputDecoration(
                                  hintText: 'ضيف حاجة للقايمة',
                                  isDense: true,
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            IconButton.filled(
                              onPressed: _busy ? null : _add,
                              icon: const Icon(Icons.send, size: 18),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
              ],
            ),
    );
  }
}
