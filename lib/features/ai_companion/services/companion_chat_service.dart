import '../../../core/services/device_timezone.dart';
import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/companion_message.dart';
import '../../../core/services/latency_probe.dart';
import 'local_usage_counter.dart';
import 'offline_layer0.dart';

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

/// طلب أداة من الموديل: اسم الأداة والوسايط اللي طلبها.
class CompanionToolCall {
  final String name;
  final Map<String, dynamic> args;

  const CompanionToolCall({required this.name, required this.args});

  static CompanionToolCall? fromJson(dynamic raw) {
    if (raw is! Map) return null;
    final name = raw['name']?.toString().trim() ?? '';
    if (name.isEmpty) return null;
    final args = raw['args'];
    return CompanionToolCall(
      name: name,
      args: args is Map ? Map<String, dynamic>.from(args) : <String, dynamic>{},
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

  /// لو الموديل طلب بيانات بدل ما يرد: الأداة اللي عايزها.
  final CompanionToolCall? toolCall;

  /// اللي رد: layer0، layer1، layer2، busy، quota، daily_cap، capped، blocked،
  /// error. null لو السيرفر مقلش.
  final String? layer;

  /// رقم سطر الاستخدام اللي السيرفر كتبه للتيرن ده. التوقيت بيتربط بيه عشان
  /// يتكتب على نفس السطر، مش على سطر جديد.
  final String? usageId;

  const CompanionReply({
    required this.reply,
    required this.memorySummary,
    this.journalEntry,
    this.progressNote,
    this.nextStep,
    this.actionText,
    this.quota,
    this.toolCall,
    this.layer,
    this.usageId,
  });

  /// كل محاولات الموديل رجعت 503/429، يعني مفيش رد حقيقي. دي الحالة الوحيدة
  /// اللي بتستاهل محاولة تانية ساكتة.
  bool get busy => layer == 'busy';

  /// مفيش رد خالص: مشغول، أو السيرفر رفض الطلب. وقتها بنعرض سطر الفشل الودود.
  bool get failed =>
      layer == 'busy' || layer == 'unavailable' || layer == 'error';
}

class CompanionChatService {
  const CompanionChatService();

  /// بيتعرض بس لو المحاولة الساكتة كمان فشلت. بيطمنه إن رسالته مش ضاعت،
  /// وده صح فعلاً: رسالته لسه في الشات.
  static const busyLine =
      'معلش، الخدمة عليها ضغط دلوقتي ومقدرتش أرد عليك. رسالتك محفوظة عندي في الشات ومش ضاعت، ابعتلي تاني كمان شوية وأنا هرد. والمصاريف والمواعيد بتتسجل عادي.';

  /// دور واحد مع المساعد. لو الموديل كان مشغول، بنعمل محاولة تانية ساكتة بعد
  /// ثانية ونص؛ المستخدم مبيشوفش سطر فشل غير لو الاتنين فشلوا.

  static String? _buildCache;
  static Future<String?> _appBuildNumber() async {
    if (_buildCache != null) return _buildCache;
    try {
      final info = await PackageInfo.fromPlatform();
      _buildCache = info.buildNumber.isEmpty ? info.version : info.buildNumber;
      return _buildCache;
    } catch (_) {
      return null;
    }
  }

  Future<CompanionReply> sendTurn({
    required List<CompanionMessage> recentMessages,
    required String memorySummary,
    required Map<String, dynamic> appContext,
    String dialect = 'تلقائي',
    List<Map<String, String>>? tools,
    List<Map<String, dynamic>>? toolResults,
    /// صورة مرفوعة: النوع والـbase64. لو موجودة، المسار المحلي بيتشال
    /// بالكل عشان الصورة لازم تتقري، والسيرفر بيحولها للموديل.
    Map<String, String>? image,
  }) async {
    // المسار المحلي الأول، قبل أي شبكة: نفس قواعد layer0 اللي في الصوت
    // وبنفس بيانات المستخدم. الاستعلامات والأوامر اللي بتتطابق بتتجاوب من
    // غير توكن ومن غير إنترنت، وبتتسجل local_device بتكلفة صفر.
    LatencyProbe.mark('turn_start');
    final local = image == null ? _localTurn(recentMessages, appContext, memorySummary) : null;
    if (local != null) {
      LatencyProbe.mark('reply_received');
      LatencyProbe.bindReply(route: local.layer, usageId: local.usageId);
      if (!LatencyProbe.isVoiceTurn) {
        LatencyProbe.finish();
        unawaited(LatencyProbe.ship());
      }
      return local;
    }
    LatencyProbe.mark('request_sent');
    var reply = await _sendOnce(
      recentMessages: recentMessages,
      memorySummary: memorySummary,
      appContext: appContext,
      dialect: dialect,
      tools: tools,
      toolResults: toolResults,
      image: image,
    );

    if (reply.busy) {
      // 503 من المزوّد بتيجي في موجات قصيرة، فمحاولة تانية بعد ثانية ونص
      // بتنجح في أغلب الحالات من غير ما يشوف حاجة.
      debugPrint('Companion busy; one quiet retry');
      await Future.delayed(const Duration(milliseconds: 1500));
      try {
        final second = await _sendOnce(
          recentMessages: recentMessages,
          memorySummary: memorySummary,
          appContext: appContext,
          dialect: dialect,
          tools: tools,
          toolResults: toolResults,
          image: image,
        );
        if (!second.busy) reply = second;
      } catch (e) {
        // نسيب الرد المشغول اللي في إيدينا بدل ما نحوّله لخطأ اتصال.
        debugPrint('Quiet retry failed: $e');
      }
    }

    if (reply.failed) {
      reply = CompanionReply(
        reply: busyLine,
        memorySummary: reply.memorySummary,
        quota: reply.quota,
        layer: reply.layer,
      );
    }
    LatencyProbe.mark('reply_received');
    LatencyProbe.bindReply(route: reply.layer, usageId: reply.usageId);
    // تيرن صوتي بيكمّل لحد أول صوت، وساعتها بيتشحن من هناك. تيرن نصي بيخلص هنا.
    if (!LatencyProbe.isVoiceTurn) {
      LatencyProbe.finish();
      unawaited(LatencyProbe.ship());
    }
    return reply;
  }

  /// بيرد محلياً لو الرسالة الأخيرة اتطابقت مع قواعد layer0. أي حاجة مش
  /// متطابقة بترجع null وبتروح للموديل زي ما كانت.
  CompanionReply? _localTurn(
    List<CompanionMessage> recentMessages,
    Map<String, dynamic> appContext,
    String memorySummary,
  ) {
    if (recentMessages.isEmpty) return null;
    final last = recentMessages.last;
    if (last.role != 'user') return null;
    final text = last.text.trim();
    if (text.isEmpty) return null;
    final hit = offlineLayer0(text, appContext);
    if (hit == null) return null;
    unawaited(LocalUsageCounter.increment());
    return CompanionReply(
      reply: hit.reply,
      memorySummary: memorySummary,
      actionText: hit.actionText.isEmpty ? null : hit.actionText,
      layer: 'local_device',
    );
  }

  Future<CompanionReply> _sendOnce({
    required List<CompanionMessage> recentMessages,
    required String memorySummary,
    required Map<String, dynamic> appContext,
    String dialect = 'تلقائي',
    List<Map<String, String>>? tools,
    List<Map<String, dynamic>>? toolResults,
    Map<String, String>? image,
  }) async {
    final response = await Supabase.instance.client.functions
        .invoke(
          'companion-chat',
          body: {
            if (image != null) 'image': image,
            // نوع التيرن من نفس المصدر اللي بيقيسه، مش قيمة تانية.
            'is_voice': LatencyProbe.isVoiceTurn,
            // رقم النسخة اللي بتتكلم. من غيره الجدول مش بيفرّق بين نسخة
            // قديمة ونسخة جديدة، وكنا بنسأل السؤال ده ومفيش إجابة.
            'app_build': await _appBuildNumber(),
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
            // أرقام التيرن اللي معروفة قبل الطلب (stt في الصوت، والوقت اللي
            // قعد قبل ما نطلب). السيرفر بيكتبها على نفس سطر الاستخدام.
            if (LatencyProbe.hasMarks) 'client_timing': LatencyProbe.preRequestTiming(),
            'app_context': appContext,
            if (tools != null && tools.isNotEmpty) 'tools': tools,
            if (toolResults != null && toolResults.isNotEmpty)
              'tool_results': toolResults,
          },
        )
        .timeout(const Duration(seconds: 35));

    dynamic decoded = response.data;
    if (decoded is String) decoded = jsonDecode(decoded);
    if (response.status < 200 || response.status >= 300 || decoded is! Map<String, dynamic>) {
      throw StateError('Companion returned an invalid response');
    }

    LatencyProbe.bindReply(
      route: decoded['layer']?.toString(),
      usageId: decoded['usage_id']?.toString(),
    );
    final reply = decoded['reply']?.toString().trim() ?? '';
    final toolCall = CompanionToolCall.fromJson(decoded['tool_call']);
    if (reply.isEmpty && toolCall == null) {
      throw const FormatException('Empty companion reply');
    }
    final returnedMemory = decoded['memory_summary']?.toString().trim() ?? '';

    return CompanionReply(
      reply: reply,
      memorySummary: returnedMemory.isEmpty ? memorySummary : returnedMemory,
      journalEntry: _optionalString(decoded['journal_entry']),
      progressNote: _optionalString(decoded['progress_note']),
      nextStep: _optionalString(decoded['next_step']),
      actionText: _optionalString(decoded['action_text']),
      quota: CompanionQuota.fromJson(decoded['quota']),
      toolCall: toolCall,
      layer: _optionalString(decoded['layer']),
      usageId: _optionalString(decoded['usage_id']),
    );
  }

  String? _optionalString(dynamic value) {
    final text = value?.toString().trim() ?? '';
    return text.isEmpty ? null : text;
  }
}
