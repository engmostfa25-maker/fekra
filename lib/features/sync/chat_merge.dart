/// Pure merge for companion chat history (JSON message maps with `role`,
/// `text`, `created_at`). Messages are united by role+time+text, sorted by
/// time, and the newest [limit] are kept. Nothing is dropped except by the
/// limit.
List<Map<String, dynamic>> mergeChatMessages(
  List<dynamic> local,
  List<dynamic> remote, {
  int limit = 80,
}) {
  final seen = <String>{};
  final out = <Map<String, dynamic>>[];
  for (final item in [...local, ...remote]) {
    if (item is! Map) continue;
    final text = item['text']?.toString() ?? '';
    if (text.isEmpty) continue;
    final key = '${item['role']}|${item['created_at']}|$text';
    if (seen.add(key)) out.add(Map<String, dynamic>.from(item));
  }
  out.sort((a, b) {
    final da = DateTime.tryParse(a['created_at']?.toString() ?? '') ??
        DateTime.fromMillisecondsSinceEpoch(0, isUtc: true);
    final db = DateTime.tryParse(b['created_at']?.toString() ?? '') ??
        DateTime.fromMillisecondsSinceEpoch(0, isUtc: true);
    return da.compareTo(db);
  });
  return out.length > limit ? out.sublist(out.length - limit) : out;
}

/// Memory summary: the newer side wins; an empty side never wipes a
/// non-empty one.
String mergeChatMemory({
  required String local,
  required String remote,
  required DateTime localAt,
  required DateTime remoteAt,
}) {
  if (remote.isEmpty) return local;
  if (local.isEmpty) return remote;
  return remoteAt.isAfter(localAt) ? remote : local;
}
