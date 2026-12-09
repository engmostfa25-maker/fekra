/// مدخل واحد في الخزنة: اسم، يوزر، باسورد، وملاحظة.
/// الباسورد بيفضل في الذاكرة بس وقت ما الخزنة مفتوحة، وبيتخزن مشفّر على الجهاز.
class VaultEntry {
  final String id;
  final String name;
  final String username;
  final String password;
  final String note;
  final DateTime createdAt;
  final DateTime updatedAt;

  const VaultEntry({
    required this.id,
    required this.name,
    this.username = '',
    this.password = '',
    this.note = '',
    required this.createdAt,
    required this.updatedAt,
  });

  VaultEntry copyWith({
    String? name,
    String? username,
    String? password,
    String? note,
    DateTime? updatedAt,
  }) =>
      VaultEntry(
        id: id,
        name: name ?? this.name,
        username: username ?? this.username,
        password: password ?? this.password,
        note: note ?? this.note,
        createdAt: createdAt,
        updatedAt: updatedAt ?? this.updatedAt,
      );

  /// أول حرف من الاسم، للدايرة اللي جنب المدخل.
  String get initial {
    final n = name.trim();
    return n.isEmpty ? '؟' : n.substring(0, 1);
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'username': username,
        'password': password,
        'note': note,
        'createdAt': createdAt.toIso8601String(),
        'updatedAt': updatedAt.toIso8601String(),
      };

  factory VaultEntry.fromJson(Map<String, dynamic> json) => VaultEntry(
        id: json['id']?.toString() ?? '',
        name: json['name']?.toString() ?? '',
        username: json['username']?.toString() ?? '',
        password: json['password']?.toString() ?? '',
        note: json['note']?.toString() ?? '',
        createdAt: DateTime.tryParse(json['createdAt']?.toString() ?? '') ?? DateTime.now(),
        updatedAt: DateTime.tryParse(json['updatedAt']?.toString() ?? '') ?? DateTime.now(),
      );

  static List<VaultEntry> listFromJson(dynamic raw) {
    if (raw is! List) return const [];
    return raw
        .whereType<Map>()
        .map((m) => VaultEntry.fromJson(Map<String, dynamic>.from(m)))
        .where((e) => e.id.isNotEmpty)
        .toList();
  }
}
