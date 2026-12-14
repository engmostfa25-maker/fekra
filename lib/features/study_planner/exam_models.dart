/// امتحان مسجل: المادة ويوم الامتحان (من غير ساعة).
///
/// بيتخزن مع الحالة المتزامنة عشان العد التنازلي يفضل صح بعد إعادة التثبيت،
/// ومفيش فيه أي حساب على السيرفر.
class ExamEntry {
  final String id;
  final String subject;
  final DateTime date;

  const ExamEntry({required this.id, required this.subject, required this.date});

  /// الأيام الباقية: النهاردة = ٠، بكرة = ١، واللي فات بيبقى سالب.
  int daysLeft(DateTime now) {
    final today = DateTime(now.year, now.month, now.day);
    final exam = DateTime(date.year, date.month, date.day);
    return exam.difference(today).inDays;
  }

  bool get isValid => subject.trim().isNotEmpty;

  Map<String, dynamic> toJson() => {
        'id': id,
        'subject': subject,
        'date': date.toIso8601String(),
      };

  static ExamEntry fromJson(Map<String, dynamic> json) => ExamEntry(
        id: (json['id'] ?? '').toString(),
        subject: (json['subject'] ?? '').toString(),
        date: DateTime.tryParse((json['date'] ?? '').toString()) ?? DateTime(2000),
      );

  static List<ExamEntry> listFromJson(dynamic raw) {
    if (raw is! List) return const [];
    return raw
        .whereType<Map>()
        .map((e) => ExamEntry.fromJson(Map<String, dynamic>.from(e)))
        .where((e) => e.id.isNotEmpty && e.isValid)
        .toList();
  }
}
