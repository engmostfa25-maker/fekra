/// قايمة مشتريات مشتركة بين حسابين أو أكتر.
class SharedList {
  final String id;
  final String name;
  final String joinCode;
  final bool isOwner;

  const SharedList({
    required this.id,
    required this.name,
    required this.joinCode,
    this.isOwner = false,
  });

  factory SharedList.fromRow(Map<String, dynamic> row, {String? myId}) => SharedList(
        id: row['id'].toString(),
        name: (row['name'] ?? 'قايمة المشتريات').toString(),
        joinCode: (row['join_code'] ?? '').toString(),
        isOwner: myId != null && row['owner_id']?.toString() == myId,
      );
}

/// عنصر واحد في القايمة.
class SharedListItem {
  final String id;
  final String title;
  final bool done;

  const SharedListItem({required this.id, required this.title, this.done = false});

  factory SharedListItem.fromRow(Map<String, dynamic> row) => SharedListItem(
        id: row['id'].toString(),
        title: (row['title'] ?? '').toString(),
        done: row['done'] == true,
      );
}

/// خطأ بيوصل للمستخدم برسالة عربي مفهومة.
class SharedListException implements Exception {
  final String message;
  const SharedListException(this.message);

  @override
  String toString() => message;
}
