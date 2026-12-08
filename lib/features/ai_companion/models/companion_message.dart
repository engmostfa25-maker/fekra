import '../../../core/utils/iso_time.dart';
class CompanionMessage {
  final String role;
  final String text;
  final DateTime createdAt;
  final String? journalEntry;
  final String? progressNote;
  final String? nextStep;

  const CompanionMessage({
    required this.role,
    required this.text,
    required this.createdAt,
    this.journalEntry,
    this.progressNote,
    this.nextStep,
  });

  factory CompanionMessage.fromJson(Map<String, dynamic> json) {
    return CompanionMessage(
      role: json['role']?.toString() == 'assistant' ? 'assistant' : 'user',
      text: json['text']?.toString() ?? '',
      createdAt: parseIsoLocal(json['created_at']) ?? DateTime.now(),
      journalEntry: json['journal_entry']?.toString(),
      progressNote: json['progress_note']?.toString(),
      nextStep: json['next_step']?.toString(),
    );
  }

  Map<String, dynamic> toJson() => {
        'role': role,
        'text': text,
        'created_at': createdAt.toIso8601String(),
        if (journalEntry?.isNotEmpty == true) 'journal_entry': journalEntry,
        if (progressNote?.isNotEmpty == true) 'progress_note': progressNote,
        if (nextStep?.isNotEmpty == true) 'next_step': nextStep,
      };
}
