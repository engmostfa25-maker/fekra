import '../../../core/services/device_timezone.dart';
import 'dart:convert';

import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/companion_message.dart';
import '../../../core/services/latency_probe.dart';

/// Monthly message allowance reported by the companion-chat function.
/// Null on [CompanionReply.quota] means the server did not report one
/// (unlimited / not metered), so the UI shows nothing.
class CompanionQuota {
  final int allowance;
  final int remaining;
  final bool warning;
  final bool exceeded;

  const CompanionQuota({
    required this.allowance,
    required this.remaining,
    required this.warning,
    required this.exceeded,
  });

  static CompanionQuota? fromJson(dynamic raw) {
    if (raw is! Map || raw['unlimited'] == true) return null;
    final allowance = (raw['allowance'] as num?)?.toInt();
    final remaining = (raw['remaining'] as num?)?.toInt();
    if (allowance == null || remaining == null) return null;
    return CompanionQuota(
      allowance: allowance,
      remaining: remaining < 0 ? 0 : remaining,
      warning: raw['warning'] == true,
      exceeded: raw['exceeded'] == true,
    );
  }
}

class CompanionReply {
  final String reply;
  final String memorySummary;
  final String? journalEntry;
  final String? progressNote;
  final String? nextStep;
  final String? actionText;
  final CompanionQuota? quota;

  const CompanionReply({
    required this.reply,
    required this.memorySummary,
    this.journalEntry,
    this.progressNote,
    this.nextStep,
    this.actionText,
    this.quota,
  });
}

class CompanionChatService {
  const CompanionChatService();

  Future<CompanionReply> sendTurn({
    required List<CompanionMessage> recentMessages,
    required String memorySummary,
    required Map<String, dynamic> appContext,
    String dialect = 'تلقائي',
  }) async {
    LatencyProbe.mark('request_sent');
    final response = await Supabase.instance.client.functions
        .invoke(
          'companion-chat',
          body: {
            'current_datetime': DateTime.now().toIso8601String(),
            'timezone': DeviceTimezone.name,
            'dialect': dialect,
            'history': recentMessages
                .map((message) {
                  final contextLines = <String>[
                    message.text,
                    if (message.journalEntry?.isNotEmpty == true) 'ملخص اليوميات: ${message.journalEntry}',
                    if (message.progressNote?.isNotEmpty == true) 'التقدم: ${message.progressNote}',
                    if (message.nextStep?.isNotEmpty == true) 'الخطوة المقترحة: ${message.nextStep}',
                  ];
                  return {
                    'role': message.role,
                    'content': contextLines.join('\n'),
                  };
                })
                .toList(),
            'memory_summary': memorySummary,
            'app_context': appContext,
          },
        )
        .timeout(const Duration(seconds: 35));

    dynamic decoded = response.data;
    if (decoded is String) decoded = jsonDecode(decoded);
    if (response.status < 200 || response.status >= 300 || decoded is! Map<String, dynamic>) {
      throw StateError('Companion returned an invalid response');
    }

    LatencyProbe.mark('reply_received');
    final reply = decoded['reply']?.toString().trim() ?? '';
    if (reply.isEmpty) throw const FormatException('Empty companion reply');
    final returnedMemory = decoded['memory_summary']?.toString().trim() ?? '';

    return CompanionReply(
      reply: reply,
      memorySummary: returnedMemory.isEmpty ? memorySummary : returnedMemory,
      journalEntry: _optionalString(decoded['journal_entry']),
      progressNote: _optionalString(decoded['progress_note']),
      nextStep: _optionalString(decoded['next_step']),
      actionText: _optionalString(decoded['action_text']),
      quota: CompanionQuota.fromJson(decoded['quota']),
    );
  }

  String? _optionalString(dynamic value) {
    final text = value?.toString().trim() ?? '';
    return text.isEmpty ? null : text;
  }
}
