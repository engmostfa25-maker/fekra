import '../../../core/content/stage_vocabulary.dart';
import '../../../core/services/device_timezone.dart';
import 'dart:convert';
import 'dart:typed_data';
import 'package:drift/drift.dart';
import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:uuid/uuid.dart';
import '../../../database/app_database.dart';
import '../../../providers/fekra_provider.dart';
import '../../../core/utils/app_clock.dart';
import '../../../core/utils/arabic_numbers.dart';
import '../models/parsed_command_models.dart';
import 'local_context_builder.dart';
import 'smart_reminder_service.dart';
import 'confirmation_gate.dart';

const _uuid = Uuid();

class ExecutionReceipt {
  final List<String> insertedEventIds;
  final List<String> insertedTransactionIds;
  final List<String> insertedDebtRecordIds;
  final String? voiceLogId;

  const ExecutionReceipt({
    this.insertedEventIds = const [],
    this.insertedTransactionIds = const [],
    this.insertedDebtRecordIds = const [],
    this.voiceLogId,
  });
}

class VoiceTranscriptionUnavailable implements Exception {
  const VoiceTranscriptionUnavailable();
}

class CommandExecutionRouter {
  final SupabaseClient supabase;
  final AppDatabase db;

  CommandExecutionRouter({
    required this.supabase,
    required this.db,
  });

  /// Parse user input (audio or text) via Supabase Edge Function with offline fallback
  /// Always builds a privacy-safe local snapshot from Drift + [appState] for `query_summary` answers.
  Future<ParsedCommandResponse> parseInput({
    Uint8List? audioBytes,
    String? audioBase64,
    String? text,
    List<String> knownPeople = const [],
    List<String> categories = const [],
    Map<String, String>? prayerTimes,
    FekraState? appState,
    bool localOnly = false,
  }) async {
    final nowIso = AppClock.now().toIso8601String();
    final scopeHint = (text != null && text.trim().isNotEmpty)
        ? LocalContextBuilder.detectScope(text)
        : 'general';

    LocalAssistantSnapshot? snapshot;
    try {
      snapshot = await LocalContextBuilder.buildSnapshot(
        db: db,
        appState: appState,
        prayerTimes: prayerTimes,
      );
    } catch (e) {
      debugPrint('LocalContextBuilder snapshot warning: $e');
    }

    try {
      if (localOnly && text != null && text.trim().isNotEmpty) {
        throw const _LocalOnly();
      }
      // 1. Try calling the Supabase Edge Function 'parse-voice-command'
      final Map<String, dynamic> body = {
        'current_datetime': nowIso,
        'timezone': DeviceTimezone.name,
        'known_people': knownPeople,
        'categories': categories,
        if (prayerTimes != null) 'prayer_times': prayerTimes,
        if (snapshot != null)
          'local_context': snapshot.toCompactPayload(scopeHint),
      };

      if (text != null && text.trim().isNotEmpty) {
        body['text'] = text.trim();
      }

      if (audioBytes != null) {
        body['audio_base64'] = base64Encode(audioBytes);
        body['audio_mime_type'] = 'audio/mp4';
      } else if (audioBase64 != null) {
        body['audio_base64'] = audioBase64;
        body['audio_mime_type'] = 'audio/mp4';
      }

      final response = await supabase.functions
          .invoke(
            'parse-voice-command',
            body: body,
          )
          .timeout(const Duration(seconds: 20));

      if (response.status == 200 && response.data != null) {
        dynamic data = response.data;
        if (data is String) {
          data = jsonDecode(data);
        }
        if (data is Map<String, dynamic>) {
          var parsed = ParsedCommandResponse.fromJson(data);
          if (parsed.isQuerySummary && !parsed.hasReply && snapshot != null) {
            final resolvedScope = parsed.queryScope ?? scopeHint;
            parsed = parsed.copyWith(
              queryScope: resolvedScope,
              replyMessage: LocalContextBuilder.buildGroundedReply(
                scope: resolvedScope,
                snapshot: snapshot,
                rawQuery: parsed.transcribedText.isNotEmpty
                    ? parsed.transcribedText
                    : (text ?? ''),
              ),
            );
          }
          return parsed;
        }
      }
    } catch (e) {
      debugPrint(
          'Supabase Edge Function failed or offline, using robust local fallback: $e');
    }

    // Audio-only input has no transcript for the local text parser to use.
    // Do not silently parse a placeholder as if it were the user's command.
    if (text == null || text.trim().isEmpty) {
      throw const VoiceTranscriptionUnavailable();
    }

    // 2. Offline / Typo-Resilient Local Parser Fallback
    return _offlineFallbackParse(
      text,
      nowIso,
      prayerTimes,
      snapshot,
    );
  }

  /// Atomic Drift database execution of all extracted intents
  Future<ExecutionReceipt> executeTransaction({
    required ParsedCommandResponse response,
    required ConfirmationToken confirmation,
    String? userId,
  }) async {
    // البوابة: مفيش أي حفظ من غير تأكيد صريح على الأمر النهائي نفسه.
    ConfirmationGate.consume(confirmation, response);
    final insertedEventIds = <String>[];
    final insertedTransactionIds = <String>[];
    final insertedDebtRecordIds = <String>[];
    String? logId;

    await db.transaction(() async {
      // A. Insert Events & Schedule Reminders
      for (final event in response.events) {
        await db.into(db.eventsTable).insert(event.toCompanion(userId: userId));
        insertedEventIds.add(event.id);

        // Schedule 30-min and exact-time notifications
        SmartReminderService.scheduleEventNotifications(event);
      }

      // B. Insert Transactions
      for (final tx in response.transactions) {
        await db
            .into(db.transactionsTable)
            .insert(tx.toCompanion(userId: userId));
        insertedTransactionIds.add(tx.id);
      }

      // C. Insert Debts with Fuzzy Person Matching & Net Balance Update
      for (final debt in response.debts) {
        var person = await db.findPersonByNameFuzzy(debt.personName);

        if (person == null) {
          final newPersonId = _uuid.v4();
          await db.into(db.peopleTable).insert(
                PeopleTableCompanion.insert(
                  id: newPersonId,
                  userId: Value(userId),
                  fullName: debt.personName,
                  phone: const Value(null),
                  netBalance: const Value(0.0),
                ),
              );
          person = await (db.select(db.peopleTable)
                ..where((t) => t.id.equals(newPersonId)))
              .getSingle();
        }

        // Calculate Balance Delta:
        // lent_to_them: they owe user (+)
        // borrowed_from_them: user owes them (-)
        // repayment_received: they paid back (-)
        // repayment_paid: user paid them back (+)
        double balanceDelta = 0.0;
        switch (debt.direction) {
          case 'lent_to_them':
            balanceDelta = debt.amount;
            break;
          case 'borrowed_from_them':
            balanceDelta = -debt.amount;
            break;
          case 'repayment_received':
            balanceDelta = -debt.amount;
            break;
          case 'repayment_paid':
            balanceDelta = debt.amount;
            break;
          default:
            balanceDelta = debt.amount;
        }

        final activePerson = person;

        final debtRecordId = debt.id;
        await db.into(db.debtRecordsTable).insert(
              DebtRecordsTableCompanion.insert(
                id: debtRecordId,
                userId: Value(userId),
                personId: activePerson.id,
                direction: debt.direction,
                amount: debt.amount,
                dueDate: Value(debt.dueDate),
                note: Value(debt.note),
                createdAt: Value(DateTime.now()),
              ),
            );
        insertedDebtRecordIds.add(debtRecordId);

        // Update Person Net Balance
        final newBalance = activePerson.netBalance + balanceDelta;
        await (db.update(db.peopleTable)
              ..where((t) => t.id.equals(activePerson.id)))
            .write(
          PeopleTableCompanion(netBalance: Value(newBalance)),
        );
      }

      // D. Record in Voice Logs
      logId = _uuid.v4();
      await db.into(db.voiceLogsTable).insert(
            VoiceLogsTableCompanion.insert(
              id: logId!,
              userId: Value(userId),
              rawInput: response.transcribedText,
              parsedJson: Value(jsonEncode(response.toJson())),
              status: const Value('committed'),
              createdAt: Value(DateTime.now()),
            ),
          );
    });

    return ExecutionReceipt(
      insertedEventIds: insertedEventIds,
      insertedTransactionIds: insertedTransactionIds,
      insertedDebtRecordIds: insertedDebtRecordIds,
      voiceLogId: logId,
    );
  }

  /// Instant Undo Operation (Rollback of an execution)
  Future<void> undoExecution(ExecutionReceipt receipt) async {
    await db.transaction(() async {
      // 1. Delete events
      if (receipt.insertedEventIds.isNotEmpty) {
        await (db.delete(db.eventsTable)
              ..where((t) => t.id.isIn(receipt.insertedEventIds)))
            .go();
      }

      // 2. Delete transactions
      if (receipt.insertedTransactionIds.isNotEmpty) {
        await (db.delete(db.transactionsTable)
              ..where((t) => t.id.isIn(receipt.insertedTransactionIds)))
            .go();
      }

      // 3. Rollback debts & balances
      for (final debtId in receipt.insertedDebtRecordIds) {
        final record = await (db.select(db.debtRecordsTable)
              ..where((t) => t.id.equals(debtId)))
            .getSingleOrNull();
        if (record != null) {
          final person = await (db.select(db.peopleTable)
                ..where((t) => t.id.equals(record.personId)))
              .getSingleOrNull();
          if (person != null) {
            double reverseDelta = 0.0;
            switch (record.direction) {
              case 'lent_to_them':
                reverseDelta = -record.amount;
                break;
              case 'borrowed_from_them':
                reverseDelta = record.amount;
                break;
              case 'repayment_received':
                reverseDelta = record.amount;
                break;
              case 'repayment_paid':
                reverseDelta = -record.amount;
                break;
            }
            await (db.update(db.peopleTable)
                  ..where((t) => t.id.equals(person.id)))
                .write(
              PeopleTableCompanion(
                  netBalance: Value(person.netBalance + reverseDelta)),
            );
          }
          await (db.delete(db.debtRecordsTable)
                ..where((t) => t.id.equals(debtId)))
              .go();
        }
      }

      // 4. Update log status to undone
      if (receipt.voiceLogId != null) {
        await (db.update(db.voiceLogsTable)
              ..where((t) => t.id.equals(receipt.voiceLogId!)))
            .write(
          const VoiceLogsTableCompanion(status: Value('undone')),
        );
      }
    });
  }

  /// Direct offline multi-intent parser (useful as fallback and for unit testing)
  ParsedCommandResponse parseOffline(
    String text, {
    Map<String, String>? prayerTimes,
    LocalAssistantSnapshot? snapshot,
  }) {
    return _offlineFallbackParse(
      text,
      AppClock.now().toIso8601String(),
      prayerTimes,
      snapshot,
    );
  }

  /// Offline parser that automatically reads current local Drift + [appState] snapshot
  Future<ParsedCommandResponse> parseOfflineWithDb(
    String text, {
    FekraState? appState,
    Map<String, String>? prayerTimes,
  }) async {
    final snapshot = await LocalContextBuilder.buildSnapshot(
      db: db,
      appState: appState,
      prayerTimes: prayerTimes,
    );
    return _offlineFallbackParse(
      text,
      AppClock.now().toIso8601String(),
      prayerTimes,
      snapshot,
      educationStageFrom(appState?.profile.educationStage),
    );
  }

  // ---------------------------------------------------------------------------
  // Robust Egyptian Multi-Intent Offline NLU Parser
  // ---------------------------------------------------------------------------
  ParsedCommandResponse _offlineFallbackParse(
    String text,
    String nowIso, [
    Map<String, String>? prayerTimes,
    LocalAssistantSnapshot? snapshot,
    EducationStage stage = EducationStage.unknown,
  ]) {
    final effectiveSnapshot = snapshot;
    final normalizedRaw = _normalizeDigits(text.trim());
    final strippedBody = _stripWakeWord(normalizedRaw);
    final normalizedFull = strippedBody.isEmpty ? normalizedRaw : strippedBody;
    final events = <ParsedEventItem>[];
    final txs = <ParsedTransactionItem>[];
    final debts = <ParsedDebtItem>[];
    final commitments = <ParsedCommitmentItem>[];

    final now = AppClock.now();

    // 0. Conversational Wake / Query Intent ("هي فكرة هو أنا النهاردة عندي إيه؟", "صرفت كام النهاردة؟", "مين ليه فلوس عندي؟")
    // سؤال في آخر مونولوج ما ياكلش المواعيد والفلوس اللي قبله.
    final looksLikeAction = RegExp(r'\d').hasMatch(strippedBody) &&
        RegExp(r'(صرفت|دفعت|اشتريت|قبضت|دخل|خدت|أخدت|أديت|اديت|سلفت|استلفت|فكرني|ذكرني)')
            .hasMatch(strippedBody);
    final hasApptWord = RegExp(
            r'(موعد|ميعاد|دكتور|حجز|حقنة|حقنه|اجتماع|امتحان|مشوار|درس|حصة|حصه|تحليل|دواء)')
        .hasMatch(strippedBody);
    if (strippedBody.isEmpty ||
        ((_isConversationalQuery(strippedBody, normalizedRaw)) &&
            !looksLikeAction &&
            !hasApptWord)) {
      final scope = strippedBody.isEmpty
          ? 'general'
          : LocalContextBuilder.detectScope(strippedBody);
      final reply = effectiveSnapshot != null
          ? LocalContextBuilder.buildGroundedReply(
              scope: scope,
              snapshot: effectiveSnapshot,
              rawQuery: strippedBody,
            )
          : LocalContextBuilder.buildGroundedReply(
              scope: scope,
              snapshot: LocalAssistantSnapshot(
                  generatedAt: now, prayerTimes: prayerTimes),
              rawQuery: strippedBody,
            );

      return ParsedCommandResponse(
        transcribedText: text.trim(),
        intentType: 'query_summary',
        queryScope: scope,
        replyMessage: reply,
      );
    }

    // 1. Skill Learning Intent Detection ("عايز أتعلم", "عاوز خطة", "علمني")
    ParsedSkillPlanRequest? skillPlan;
    if (normalizedFull.contains('عايز أتعلم') ||
        normalizedFull.contains('عاوز اتعلم') ||
        normalizedFull.contains('عاوز أتعلم') ||
        normalizedFull.contains('عايز اتعلم') ||
        normalizedFull.contains('خطة أتعلم') ||
        normalizedFull.contains('خطة اتعلم') ||
        normalizedFull.contains('اعمل لي خطة') ||
        normalizedFull.contains('اعملي خطة') ||
        normalizedFull.contains('علمني') ||
        normalizedFull.contains('3ayez at3lem') ||
        RegExp(r'\blearn\b', caseSensitive: false).hasMatch(normalizedFull)) {
      String skill = 'مهارة تقنية';
      final match = RegExp(
        r'(?:عايز أتعلم|عاوز اتعلم|عاوز أتعلم|عايز اتعلم|خطة أتعلم|خطة اتعلم|اعمل لي خطة أتعلم فيها|اعملي خطة|علمني|learn)\s+([^\d\n،.]+)',
        caseSensitive: false,
      ).firstMatch(normalizedFull);
      if (match != null) {
        skill = match
                .group(1)
                ?.replaceAll(
                    RegExp(r'(?:ساعة|نص ساعة|ساعتين|كل يوم|يوميا).*'), '')
                .trim() ??
            skill;
        if (skill.isEmpty) skill = 'مهارة تقنية';
      }

      int dailyMin = 60;
      if (normalizedFull.contains('نص ساعة') ||
          normalizedFull.contains('30 دقيقة') ||
          normalizedFull.contains('30 د')) {
        dailyMin = 30;
      } else if (normalizedFull.contains('ساعتين') ||
          normalizedFull.contains('120 دقيقة')) {
        dailyMin = 120;
      } else if (normalizedFull.contains('ساعة')) {
        dailyMin = 60;
      }

      String? anchor;
      if (normalizedFull.contains('بعد العشاء')) {
        anchor = 'after_isha';
      } else if (normalizedFull.contains('بعد الفجر') ||
          normalizedFull.contains('الصبح')) {
        anchor = 'morning';
      } else if (normalizedFull.contains('بليل') ||
          normalizedFull.contains('المساء')) {
        anchor = 'evening';
      }

      skillPlan = ParsedSkillPlanRequest(
        skillTitle: skill,
        dailyMinutes: dailyMin,
        currentLevel: 'beginner',
        preferredAnchor: anchor ?? 'evening',
      );
    }

    // 1b. Freelance project hand-off ("أخدت مشروع من عميل ... هسلم بعد 3 أيام").
    final freelance = _tryParseFreelance(normalizedFull, now);
    if (freelance != null) return freelance;

    // 1c. جملة دين من غير مبلغ ("في حاجة بيني وبين محمود منصور"، "سلفته"،
    // "استلفت مني"): مش بنعمل جهة اتصال ومش بنسجّل صفر. بنسأل السؤال الوحيد
    // اللي بيحدد الاتجاه: هو اللي عليه فلوس لك، ولا أنت اللي عليه؟
    final debtQuestion = _tryParseDebtQuestion(normalizedFull);
    if (debtQuestion != null) return debtQuestion;

    // 2. Split into independent semantic clauses so each intent is analyzed cleanly
    final clauses = _splitIntoClauses(normalizedFull);
    DateTime? pendingDay;
    int? askReminderFor;
    String? cancelTitle;
    // تاريخ اتقال مرة في أول الكلام: بيسري على الالتزامات اللي بعده.
    DateTime? utteranceDay;
    if (RegExp(r'(آخر|اخر|أول|اول)\s+الشهر|الشهر\s+(?:ال)?(?:جاي|جاى|جي)|بعد\s+شهر|يوم\s+\d{1,2}')
        .hasMatch(normalizedFull)) {
      final t = _resolveClauseDateTime(normalizedFull, now, prayerTimes);
      utteranceDay = DateTime(t.at.year, t.at.month, t.at.day);
    }

    for (final clause in clauses) {
      if (clause.isEmpty) continue;
      // تصحيح جوّه نفس الكلام: "لأ خلّيها 9"، "لأ مش 200 خلّيها 250"،
      // "قصدي محمد". بيعدّل اللي قبله بدل ما يزوّد حاجة جديدة.
      if (_applyCorrectionClause(clause, events, txs, debts, now)) continue;
      // "الغيه" / "الغي ميعاد الدكتور": مفيش ميعاد جديد، وبنقول هنلغي إيه.
      // لو الميعاد اتقال في نفس النفس، بيتشال من اللي هيتسجل.
      final cancelMatch = RegExp(
              r'(?:الغيه|ألغيه|الغيه|ألغى|الغي|ألغي|بلاش|مش\s+هروح|مش\s+رايح|مش\s+هعمل)\s*(?:ميعاد|موعد)?\s*([\u0621-\u064A ]{2,25})?')
          .firstMatch(clause.trim());
      if (cancelMatch != null) {
        final subject = (cancelMatch.group(1) ?? '').trim();
        // نفس النفس: لو فيه ميعاد بيتكلم عن نفس الحاجة، بنشيله.
        final idx = events.lastIndexWhere((e) =>
            subject.isEmpty ||
            subject.split(' ').any((w) => w.length > 2 && e.title.contains(w)) ||
            RegExp(r'(دكتور|موعد|ميعاد)').hasMatch(e.title));
        if (idx >= 0 && subject.isNotEmpty) {
          events.removeAt(idx);
        } else if (idx >= 0 && events.length == 1) {
          events.removeAt(idx);
        }
        if (cancelTitle == null && subject.isNotEmpty) {
          cancelTitle = 'ميعاد $subject';
        }
        continue;
      }
      // "فكرني قبلها بأسبوع": تذكير مرتبط باللي قبله، مش ميعاد لوحده.
      if (RegExp(r'(?:قبلها|قبله|قبل\s+ميعادها|قبل\s+ما\s+ينزلوا)')
              .hasMatch(clause) &&
          RegExp(r'^(?:و)?\s*(?:فكرني|فكّرني|ذكرني|ذكّرني)')
              .hasMatch(clause.trim()) &&
          !RegExp(r'(عندي|ميعاد|موعد|تجديد|حجز|اجتماع|فرح)').hasMatch(clause)) {
        final offset = _reminderOffsetBefore(clause);
        if (offset != null && events.isNotEmpty) {
          final last = events.removeLast();
          events.add(last.copyWith(reminderOffsetsMinutes: [
            ...last.reminderOffsetsMinutes,
            offset,
          ]));
          continue;
        }
        if (offset != null) askReminderFor = offset;
        continue;
      }
      // "ميعاد الحجز بتاع القاعة، الساعة 5 العصر": الوقت جه في جملة لوحده،
      // بيروح للميعاد اللي قبله بدل ما يضيع.
      final onlyTime = RegExp(r'^(?:الساعة|الساعه)\s*\d{1,2}')
              .hasMatch(clause.trim()) &&
          !RegExp(r'(ميعاد|موعد|دكتور|حجز|درس|حصة|حصه|اجتماع|مشوار|فرح)')
              .hasMatch(clause);
      if (onlyTime &&
          events.isNotEmpty &&
          events.last.startTime.hour == 0 &&
          events.last.startTime.minute == 0) {
        final t = _resolveClauseDateTime(clause, now, prayerTimes);
        final last = events.removeLast();
        events.add(last.copyWith(startTime: t.at));
        continue;
      }
      final before = events.length;
      _parseSingleClause(
        rawClause: clause,
        now: now,
        prayerTimes: prayerTimes,
        stage: stage,
        events: events,
        txs: txs,
        debts: debts,
        commitments: commitments,
        contextDay: utteranceDay,
      );
      if (events.length > before) {
        // "كل يوم" / "كل شهر": الميعاد بيتكرر.
        final rule = _recurrenceRuleFromClause(clause, events.last.startTime);
        if (rule != null) {
          final e = events.removeLast();
          events.add(e.copyWith(recurrenceRule: rule));
        }
        // "وفكرني قبلها بأسبوع" في نفس الجملة: تذكير تاني على الميعاد ده.
        if (RegExp(r'(?:قبلها|قبله)').hasMatch(clause)) {
          final off = _reminderOffsetBefore(clause);
          if (off != null) {
            final e = events.removeLast();
            events.add(e.copyWith(
                reminderOffsetsMinutes: [...e.reminderOffsetsMinutes, off]));
          }
        }
        // التاريخ اللي جه في جملة لوحده بيروح للميعاد ده.
        if (pendingDay != null) {
          final e = events.removeLast();
          events.add(e.copyWith(
            startTime: DateTime(pendingDay.year, pendingDay.month,
                pendingDay.day, e.startTime.hour, e.startTime.minute),
          ));
          pendingDay = null;
        }
      } else {
        final dateOnly = RegExp(
                r'^(?:و)?(?:بكرة|بكره|بعد بكرة|بعد بكره|بعد أسبوع|بعد اسبوع|بعد أسبوعين|بعد اسبوعين|الأسبوع اللي جاي|الاسبوع الجاي|الشهر الجاي|بعد شهر|آخر الشهر|اخر الشهر|أول الشهر الجاي|اول الشهر الجاي|يوم \d{1,2}(?: الشهر الجاي)?|(?:الخميس|السبت|الجمعة|الجمعه|الأحد|الاحد|الاتنين|التلات|الأربع|الاربع) اللي (?:جاي|جاية|جاى))$')
            .hasMatch(clause.trim());
        if (dateOnly) {
          final t = _resolveClauseDateTime(clause, now, prayerTimes);
          pendingDay = DateTime(t.at.year, t.at.month, t.at.day);
        }
      }
    }

    // "فكرني قبلها بأسبوع" من غير ميعاد قبله: بنسأل.
    String? reminderQuestion;
    if (askReminderFor != null) {
      reminderQuestion =
          'التذكير قبل الميعاد ده بأسبوع يخص أنهي ميعاد؟ مفيش ميعاد بتاريخ قبله.';
    }
    // مبلغ على شكل مدى أو اختيار: مفيش تخمين، بنسأل.
    String? rangeQuestion;
    if (txs.isEmpty &&
        RegExp(r'\d+\s*(?:لـ|ل\b|الى|إلى|-)\s*\d+|\d+\s*أو\s*\d+')
            .hasMatch(normalizedFull)) {
      rangeQuestion = 'المبلغ مش واضح. قوللي الرقم بالظبط كام وأنا أسجله؟';
    }

    // نفس الحاجة مرتين في نفس الكلام بتتسجل مرة واحدة.
    final mergeNote = _mergeDuplicates(events, txs);
    return ParsedCommandResponse(
      transcribedText: text.trim(),
      intentType: skillPlan != null ? 'skill_plan_request' : 'general_command',
      skillPlanRequest: skillPlan,
      mergeNote: mergeNote,
      cancelTitle: cancelTitle,
      replyMessage: rangeQuestion ?? reminderQuestion,
      events: events,
      transactions: txs,
      debts: debts,
      commitments: commitments,
    );
  }

  /// العبارات اللي بتقول إن فيه فلوس بينك وبين حد، من غير رقم.
  static const List<String> _debtPhrases = [
    'بيني وبين',
    'بينى وبين',
    'في حاجه عندي',
    'في حاجة عندي',
    'في حاجه بيني',
    'في حاجة بيني',
    'سلفته',
    'سلفت ل',
    'سلفت لحد',
    'استلفت من',
    'استلفت مني',
    'استلفت منه',
    'خد مني',
    'خدت منه',
    'ليا عنده',
    'عليه فلوس',
    'ليه فلوس',
    'عليا فلوس',
    'فيه فلوس بينا',
    'فيه فلوس بيني',
  ];

  /// لو الجملة عن فلوس بينك وبين حد ومفيش مبلغ، بنرجّع سؤال بيحدد الاتجاه
  /// بدل ما الجملة تتحوّل لجهة اتصال أو مصروف بصفر.
  ParsedCommandResponse? _tryParseDebtQuestion(String text) {
    final t = text
        .replaceAll(RegExp(r'[\u064B-\u0652\u0640]'), '')
        .replaceAll(RegExp(r'[أإآ]'), 'ا')
        .replaceAll('ى', 'ي')
        .replaceAll('ة', 'ه');
    final hit = _debtPhrases.any(t.contains);
    if (!hit) return null;
    // لو فيه مبلغ، المسار العادي للديون بيتعامل معاه.
    if (_extractClauseAmount(t) > 0) return null;

    final name = _extractDebtPersonName(t);
    final who = name.isEmpty ? '' : ' $name';

    final heOwes = t.contains('سلفته') ||
        t.contains('سلفت ل') ||
        t.contains('خد مني') ||
        t.contains('ليا عنده') ||
        t.contains('عليه فلوس') ||
        t.contains('هو عليه');
    final youOwe = t.contains('استلفت من') ||
        t.contains('خدت منه') ||
        t.contains('عليا فلوس') ||
        t.contains('انا عليه');

    String reply;
    if (heOwes && !youOwe) {
      reply =
          'تمام،$who عليه فلوس لك. قوللي المبلغ كام وأنا أسجله في دفتر$who، '
          'وتقدر تسجله من تبويب "الناس" لو تحب.';
    } else if (youOwe && !heOwes) {
      reply =
          'تمام، أنت اللي عليك فلوس$who. قوللي المبلغ كام وأنا أسجله في دفتر$who.';
    } else {
      reply = 'تمام، فلوس بينك وبين$who. السؤال الوحيد اللي يحددها: '
          'هو اللي عليه فلوس لك، ولا أنت اللي عليه؟';
    }

    return ParsedCommandResponse(
      transcribedText: text.trim(),
      intentType: 'query_summary',
      queryScope: 'debts',
      replyMessage: reply,
    );
  }

  /// بيطلع اسم الشخص من جملة دين من غير مبلغ: الكلمات العربي اللي بعد آخر
  /// كلمة بتدل على العلاقة، من غير كلمات الحشو.
  String _extractDebtPersonName(String text) {
    const stop = {
      'في',
      'حاجه',
      'حاجة',
      'عندي',
      'عند',
      'بيني',
      'وبين',
      'بين',
      'مع',
      'عليه',
      'عليا',
      'ليا',
      'ليه',
      'هو',
      'انا',
      'أنا',
      'فلوس',
      'جنيه',
      'حساب',
      'شخص',
      'واحد',
      'حد',
      'اللي',
      'مش',
      'بس',
      'عايز',
      'اقصد',
      'أقصد',
      'لا',
      'ان',
      'إن',
      'سلفته',
      'سلفت',
      'استلفت',
      'من',
      'مني',
      'منه',
      'خد',
      'خدت',
    };
    final words = text.split(RegExp(r'\s+'));
    final tail = <String>[];
    for (final w in words.reversed) {
      final clean = w.replaceAll(RegExp(r'[^\u0621-\u064A]'), '');
      if (clean.isEmpty) continue;
      if (stop.contains(clean)) {
        if (tail.isNotEmpty) break;
        continue;
      }
      tail.insert(0, clean);
      if (tail.length == 2) break;
    }
    return tail.join(' ');
  }

  /// Freelance project: client, title, due date, deposit received and total.
  /// Returns null unless it clearly looks like a project with a delivery date.
  ParsedCommandResponse? _tryParseFreelance(String text, DateTime now) {
    if (!RegExp(r'(مشروع|شغلة|شغلانة|عميل)').hasMatch(text)) return null;
    if (!RegExp(r'(هسلم|هسلّم|أسلم|اسلم|تسليم)').hasMatch(text)) return null;

    // Delivery date.
    DateTime? due;
    String work = text;
    DateTime atTen(DateTime d) => DateTime(d.year, d.month, d.day, 10);
    final nDays = RegExp(r'بعد\s+(\d{1,3})\s*(يوم|ايام|أيام)').firstMatch(text);
    final nWeeks = RegExp(r'بعد\s+(\d{1,2})\s*(أسبوع|اسبوع|أسابيع|اسابيع)')
        .firstMatch(text);
    final nMonths = RegExp(r'بعد\s+(\d{1,2})\s*(شهر|شهور)').firstMatch(text);
    final word =
        RegExp(r'بعد\s+(يومين|يوم|أسبوعين|اسبوعين|أسبوع|اسبوع|شهرين|شهر)')
            .firstMatch(text);
    final dom = RegExp(r'يوم\s+(\d{1,2})(?!\d)').firstMatch(text);
    if (nDays != null) {
      due = atTen(now.add(Duration(days: int.parse(nDays.group(1)!))));
      work = work.replaceFirst(nDays.group(0)!, ' ');
    } else if (nWeeks != null) {
      due = atTen(now.add(Duration(days: 7 * int.parse(nWeeks.group(1)!))));
      work = work.replaceFirst(nWeeks.group(0)!, ' ');
    } else if (nMonths != null) {
      due = atTen(DateTime(
          now.year, now.month + int.parse(nMonths.group(1)!), now.day));
      work = work.replaceFirst(nMonths.group(0)!, ' ');
    } else if (word != null) {
      final w = word.group(1)!;
      final days = w == 'يومين'
          ? 2
          : (w == 'يوم'
              ? 1
              : (w.contains('أسبوعين') || w.contains('اسبوعين')
                  ? 14
                  : (w.contains('سبوع') ? 7 : (w == 'شهرين' ? 60 : 30))));
      due = atTen(now.add(Duration(days: days)));
      work = work.replaceFirst(word.group(0)!, ' ');
    } else if (RegExp(r'بعد\s+بكر[ةه]').hasMatch(text)) {
      due = atTen(now.add(const Duration(days: 2)));
      work = work.replaceFirst(RegExp(r'بعد\s+بكر[ةه]'), ' ');
    } else if (RegExp(r'بكر[ةه]').hasMatch(text)) {
      due = atTen(now.add(const Duration(days: 1)));
    } else if (dom != null) {
      final d = int.parse(dom.group(1)!);
      if (d >= 1 && d <= 31) {
        var cand = DateTime(now.year, now.month, d);
        if (cand.day != d ||
            cand.isBefore(DateTime(now.year, now.month, now.day))) {
          cand = DateTime(now.year, now.month + 1, d);
        }
        due = atTen(cand);
        work = work.replaceFirst(dom.group(0)!, ' ');
      }
    }
    if (due == null) return null;

    // Amounts (the duration number is already removed from [work]).
    double? received;
    double? total;
    final recM = RegExp(
            r'(?:استلمت|قبضت|خدت|أخدت|اخدت|دفعلي|دفع\s+لي|عربون|مقدم)\s*(?:عربون|مقدم|مبلغ)?\s*(\d+(?:\.\d+)?)')
        .firstMatch(work);
    if (recM != null) received = double.tryParse(recM.group(1)!);
    final totM = RegExp(
            r'(?:اتفقنا\s+(?:على|ب|بـ)|المبلغ(?:\s+الكلي)?|الإجمالي|اجمالي|السعر|قيمة\s+المشروع|بسعر|بـ|كله)\s*(?:على|الكلي|كله)?\s*(\d+(?:\.\d+)?)')
        .firstMatch(work);
    if (totM != null) total = double.tryParse(totM.group(1)!);
    if (received == null && total == null) {
      final any = RegExp(r'(\d+(?:\.\d+)?)').firstMatch(work);
      if (any != null) received = double.tryParse(any.group(1)!);
    }
    if (received != null && total != null && received > total) {
      final t = received;
      received = total;
      total = t;
    }

    // Client and title.
    const stop = {
      'عميل',
      'العميل',
      'النهارده',
      'النهاردة',
      'بكرة',
      'بكره',
      'مشروع',
      'شغلة',
      'شغلانة'
    };
    String client = '';
    final cM =
        RegExp(r'(?:العميل|عميل|الأستاذ|الاستاذ|المهندس|دكتور|الدكتور)\s+([\u0621-\u064A]{2,20})')
                .firstMatch(work) ??
            RegExp(r'(?:^|\s)من\s+([\u0621-\u064A]{2,20})').firstMatch(work);
    if (cM != null && !stop.contains(cM.group(1))) client = cM.group(1)!;
    String title = '';
    final tM = RegExp(
            r'(?:مشروع|شغلة|شغلانة)\s+(?!من\b|عند\b|للعميل|لعميل|مع\b)([\u0621-\u064A ]{2,30}?)(?=\s+(?:من|عند|للعميل|لعميل|لـ|و|هسلم|هسلّم|استلمت|بـ|ب|مع)(?:\s|$)|\s*\d|$)')
        .firstMatch(work);
    if (tM != null) title = tM.group(1)!.trim();
    if (title.isEmpty)
      title = client.isNotEmpty ? 'مشروع $client' : 'مشروع فريلانس';

    final project = ParsedProjectItem(
      client: client,
      title: title,
      startDate: DateTime(now.year, now.month, now.day),
      dueDate: due,
      totalAmount: total ?? 0,
      receivedAmount: received ?? 0,
    );
    final events = <ParsedEventItem>[
      if (due.difference(now).inHours > 30)
        ParsedEventItem(
          title: 'بكرة تسليم $title',
          category: 'appointment',
          startTime: due.subtract(const Duration(days: 1)),
          durationMinutes: 30,
          reminderType: 'notification',
        ),
      ParsedEventItem(
        title: 'تسليم $title${client.isNotEmpty ? ' ($client)' : ''}',
        category: 'appointment',
        startTime: due,
        durationMinutes: 30,
        reminderType: 'notification',
      ),
    ];
    final txs = <ParsedTransactionItem>[
      if ((received ?? 0) > 0)
        ParsedTransactionItem(
          type: 'income',
          amount: received!,
          category: 'فريلانس',
          note: 'دفعة مشروع $title${client.isNotEmpty ? ' ($client)' : ''}',
        ),
    ];
    return ParsedCommandResponse(
      transcribedText: text.trim(),
      events: events,
      transactions: txs,
      projects: [project],
    );
  }

  /// "جمعية 5000 جنيه 10 شهور [يوم 5]" -> monthly commitment (amount = monthly
  /// share). Paying an instalment ("دفعت جمعية") stays an expense.
  bool _tryParseGameyaCommitment(
      String clause, DateTime now, List<ParsedCommitmentItem> out) {
    if (!(clause.contains('جمعية') || clause.contains('جمعيه'))) return false;
    if (clause.contains('دفعت') || clause.contains('صرفت')) return false;
    final months =
        RegExp(r'(\d{1,3})\s*(?:شهر|شهور|أشهر|اشهر|شهرا)').firstMatch(clause);
    if (months == null) return false;
    final n = int.parse(months.group(1)!);
    if (n < 1 || n > 120) return false;
    final rest = clause.replaceFirst(months.group(0)!, ' ');
    final dayMatch = RegExp(r'يوم\s*(\d{1,2})').firstMatch(rest);
    final restNoDay =
        dayMatch == null ? rest : rest.replaceFirst(dayMatch.group(0)!, ' ');
    final amt = RegExp(r'(\d+(?:\.\d+)?)').firstMatch(restNoDay);
    if (amt == null) return false;
    final amount = double.tryParse(amt.group(1)!) ?? 0;
    if (amount <= 0) return false;
    var day = dayMatch != null ? int.parse(dayMatch.group(1)!) : now.day;
    if (day < 1) day = 1;
    if (day > 28) day = 28;
    out.add(ParsedCommitmentItem(
      title: 'جمعية',
      type: 'gameya',
      monthlyAmount: amount,
      totalMonths: n,
      dueDay: day,
    ));
    return true;
  }

  /// "دفعت تمن التليفون 12000 بالتقسيط على 12 شهر" -> التزام 1000 في الشهر
  /// لمدة 12 شهر، ومصروف النهاردة هو القسط (1000) مش الإجمالي (12000)،
  /// والباقي (11000) بيظهر كالتزام لسه عليه.
  /// لو مقلش على كام شهر، بنسأل "على كام شهر؟" بدل ما نفترض.
  bool _tryParseInstallmentCommitment(
    String clause,
    DateTime now,
    List<ParsedCommitmentItem> out,
    List<ParsedTransactionItem> txs,
  ) {
    final hasWord = clause.contains('تقسيط') ||
        clause.contains('بالقسط') ||
        clause.contains('أقساط') ||
        clause.contains('اقساط') ||
        RegExp(r'قسط\s*على').hasMatch(clause);
    if (!hasWord) return false;

    final monthsMatch =
        RegExp(r'(\d{1,3})\s*(?:شهر|شهور|أشهر|اشهر|شهرا)').firstMatch(clause);
    final months = monthsMatch == null ? 0 : int.parse(monthsMatch.group(1)!);
    final rest = monthsMatch == null
        ? clause
        : clause.replaceFirst(monthsMatch.group(0)!, ' ');
    final numbers = RegExp(r'(\d+(?:\.\d+)?)')
        .allMatches(rest)
        .map((m) => double.tryParse(m.group(1)!) ?? 0)
        .where((v) => v > 0)
        .toList();
    if (numbers.isEmpty) return false;
    final total = numbers.reduce((a, b) => a > b ? a : b);
    if (total <= 0) return false;

    final title = _installmentTitle(clause);
    var day = now.day;
    if (day < 1) day = 1;
    if (day > 28) day = 28;

    if (months < 1 || months > 120) {
      // مفيش عدد شهور: سؤال، ومفيش أي حاجة بتتحفظ قبل الجواب.
      out.add(ParsedCommitmentItem(
        title: title,
        type: 'installment',
        monthlyAmount: 0,
        totalMonths: 0,
        dueDay: day,
        totalAmount: total,
        needsMonths: true,
      ));
      return true;
    }

    final monthly = (total / months * 100).round() / 100;
    out.add(ParsedCommitmentItem(
      title: title,
      type: 'installment',
      monthlyAmount: monthly,
      totalMonths: months,
      dueDay: day,
      totalAmount: total,
    ));
    txs.add(ParsedTransactionItem(
      type: 'expense',
      amount: monthly,
      category: 'التزامات وجمعية',
      note: 'قسط $title (1 من $months)',
      transactionDate: DateTime(now.year, now.month, now.day),
    ));
    return true;
  }

  /// اسم الحاجة من كلامه نفسه: بعد "تمن/ثمن/سعر/حق"، وإلا بعد "دفعت".
  String _installmentTitle(String clause) {
    final m = RegExp(r'(?:تمن|ثمن|سعر|حق)\s+([\u0621-\u064A]{2,20})')
        .firstMatch(clause);
    if (m != null) return m.group(1)!;
    final d = RegExp(r'دفعت\s+([\u0621-\u064A]{2,20})').firstMatch(clause);
    if (d != null) return d.group(1)!;
    return 'تقسيط';
  }

  String _stripWakeWord(String normalized) {
    return normalized
        .replaceFirst(
          RegExp(
            r'^(?:هي\s+فكرة|هاي\s+فكرة|يا\s+فكرة|اهلا\s+يا\s+فكرة|أهلا\s+يا\s+فكرة|هلو\s+فكرة|فكرة|hey\s+fekra|hi\s+fekra|fekra)\b[\s،,:!؟-]*',
            caseSensitive: false,
          ),
          '',
        )
        .trim();
  }

  bool _isConversationalQuery(String body, String rawNormalized) {
    if (body.isEmpty) return true;

    // Never hijack skill creation requests ("عايز أتعلم...", "اعمل لي خطة")
    final isSkillCreation = body.contains('عايز أتعلم') ||
        body.contains('عاوز اتعلم') ||
        body.contains('عاوز أتعلم') ||
        body.contains('عايز اتعلم') ||
        body.contains('اعمل لي خطة') ||
        body.contains('اعملي خطة') ||
        body.contains('علمني');
    if (isSkillCreation) return false;

    // Never hijack commands with numeric money/time creation amounts (unless pure question like "صرفت كام النهاردة؟")
    final hasNumber = RegExp(r'\d').hasMatch(body);
    final hasQuestionWord = body.contains('؟') ||
        body.contains('?') ||
        RegExp(r'(?:^|\s)(?:كام|مين|إيه|ايه|فين|إمتى|امتى|قد إيه|قد ايه|كم|هل|قولي|قلي|عرفني|وريني|طمني|ملخص|أخبار|اخبار)(?:\s|$)')
            .hasMatch(body);

    if (hasNumber && !hasQuestionWord) {
      return false;
    }

    if (hasQuestionWord) {
      return true;
    }

    // Topic-only inquiry phrases without amounts/clock times (e.g. "جدولي النهاردة", "مصاريف الشهر", "ديوني")
    const summaryPhrases = [
      'جدولي',
      'مواعيدي',
      'مصاريفي',
      'ديوني',
      'حسابات الناس',
      'ميزانيتي',
      'رصيدي',
      'مهاراتي',
      'ملخص اليوم',
      'تقرير اليوم',
    ];
    for (final p in summaryPhrases) {
      if (body.contains(p) && !hasNumber) {
        return true;
      }
    }

    return false;
  }

  String _normalizeDigits(String input) {
    const arabicDigits = ['٠', '١', '٢', '٣', '٤', '٥', '٦', '٧', '٨', '٩'];
    var out = input;
    for (var i = 0; i < arabicDigits.length; i++) {
      out = out.replaceAll(arabicDigits[i], '$i');
    }
    return out.replaceAll(RegExp(r'\s+'), ' ').trim();
  }

  List<String> _splitIntoClauses(String text) {
    var s = text;
    // Normalize punctuation into explicit delimiter
    s = s.replaceAll(RegExp(r'[،,;؛\n+]+'), ' | ');
    // Common STT misrecognition: "هو <number>" instead of "و <number>"
    s = s.replaceAllMapped(
      RegExp(
          r'(?:^|\s)هو\s+(?=\d+|عندي|في|صرفت|دفعت|اشتريت|عليا|ليا|ميعاد|موعد)'),
      (m) => ' | ',
    );
    // Split on conjunctions before new intent triggers or numbers
    s = s.replaceAllMapped(
      RegExp(
        r'\s+(?:و\s*|w\s+)(?=(?:\d+|عندي|معايا|انا|أنا|في|بكرة|بكره|النهاردة|النهارده|بعد\s+بكر[ةه]|صرفت|دفعت|اشتريت|قبضت|جالي|خدت|اخدت|أخدت|عليا|ليا|سلفت|سددت|رجع|ميعاد|موعد|درس|حصة|حصه|محاضرة|محاضره|سكشن|كورس|دكتور|كشف|عيادة|عياده|شغل|مذاكرة|مذاكره|هذاكر|مشوار|مقابلة|مقابله|اجتماع|تمرين|حجزت|حقنة|حقنه|اصرف|أصرف|سجل|ضيف|احسب|فكرني|فكّرني|ذكرني|ذكّرني|عايز|عاوز|3ali|3leya|3alaya|3andi|sarft))',
        caseSensitive: false,
      ),
      (m) => ' | ',
    );
    // Also split when "عندي" starts a new mid-sentence event clause
    s = s.replaceAllMapped(
      RegExp(
          r'(?<=[^\s|])\s+(?=عندي\s+(?:ميعاد|موعد|درس|حصة|حصه|محاضرة|كشف|دكتور|شغل|اجتماع|مشوار|امتحان))'),
      (m) => ' | ',
    );

    return s
        .split('|')
        .map((c) => c.trim())
        .where((c) => c.isNotEmpty)
        .toList();
  }

  /// كلمات تاريخ لو جت ملزوقة في الرقم تبقى الرقم بتاعها مش بتاع الساعة
  /// ("يوم 9" مش الساعة 9). الحشو العادي زي "بالظبط" و"حوالي" مش هنا.
  static const List<String> _clockFillBreakers = <String>[
    'يوم',
    'بكرة',
    'بكره',
    'النهاردة',
    'النهارده',
    'بعد',
    'شهر',
    'شهور',
    'اسبوع',
    'أسبوع',
    'الاسبوع',
    'الأسبوع',
    'الجاي',
    'الجاية',
    'السنة',
    'السنه',
  ];

  /// بيقرا الساعة وبيسمح بكلمات حشو بين "الساعة" والرقم، عشان "الساعه
  /// بالظبط 11:49" متبقاش "مفيش وقت" وتسقط على وقت افتراضي.
  static RegExpMatch? _matchClock(String clause) {
    final re = RegExp(
      r'(?:الساع[ةه]|ساع[ةه]|el\s*sa3a|sa3a)((?:\s+[^\d\s]+){0,3}?)\s*(\d{1,2})(?:[:.](\d{2}))?',
      caseSensitive: false,
    );
    for (final m in re.allMatches(clause)) {
      // فيه دقايق (:49) يبقى ساعة مهما كان الحشو.
      if (m.group(3) != null) return m;
      final filler = (m.group(1) ?? '').trim();
      if (filler.isEmpty) return m;
      final words = filler.split(RegExp(r'\s+'));
      if (_clockFillBreakers.contains(words.last)) continue;
      return m;
    }
    // من غير "الساعة" خالص: "موعد دكتور أسنان 12:05". النقطتين بتخلّيه ساعة
    // أكيد، فمش منطقي نرميه ونقول مفيش وقت.
    // مجموعة أولى فاضية عشان نفس ترقيم المجموعات اللي فوق (1 حشو، 2 ساعة، 3 دقايق).
    final bare = RegExp(r'(?<![\d:])((?:))(\d{1,2}):(\d{2})(?![\d:])')
        .firstMatch(clause);
    if (bare != null) return bare;
    // من غير "الساعة" برضه: "5 العصر"، "10 الصبح"، "7 بليل". الكلمة اللي
    // بعد الرقم هي اللي بتقول الساعة دي إيه، من غيرها الرقم ممكن يكون فلوس.
    final meridiem = RegExp(
            r'(?<![\d.:])((?:))(\d{1,2})()\s*(?:ونص|ونصف|وربع)?\s*(?:الصبح|العصر|بالليل|باليل|بليل|الليل|الضهر|الظهر|بعد الضهر|بعد الظهر|الفجر|المغرب|العشا|العشاء|مساء|صباحا|صباحاً)')
        .firstMatch(clause);
    if (meridiem != null) return meridiem;
    // "7 ونص" / "7 وربع": نص ساعة أو ربع من غير كلمة وقت تانية.
    final half = RegExp(r'(?<![\d.:])((?:))(\d{1,2})()\s*(?:ونص|ونصف|وربع)(?![\d.])')
        .firstMatch(clause);
    if (half != null) return half;
    return null;
  }

  /// المدة اللي المستخدم قالها بنفسه، أو null لو مقلش.
  /// "نص ساعة" = 30، "ساعتين" = 120، "ساعة ونص" = 90، "45 دقيقة" = 45.
  /// "الساعة 9" مش مدة (الـ"ال" قبلها).
  static int? _durationFromClause(String clause) {
    if (clause.contains('نص ساعة') ||
        clause.contains('نصف ساعة') ||
        clause.contains('نص ساعه') ||
        clause.contains('نصف ساعه')) {
      return 30;
    }
    if (clause.contains('ساعتين') || clause.contains('ساعتان')) return 120;
    if (clause.contains('ساعة ونص') ||
        clause.contains('ساعه ونص') ||
        clause.contains('ساعة ونصف') ||
        clause.contains('ساعه ونصف')) {
      return 90;
    }
    final hours = RegExp(r'(\d{1,2})\s*(?:ساعات|ساعة|ساعه)').firstMatch(clause);
    if (hours != null) {
      final v = int.tryParse(hours.group(1) ?? '');
      if (v != null && v > 0 && v <= 24) return v * 60;
    }
    final mins =
        RegExp(r'(\d{1,3})\s*(?:دقيقة|دقيقه|دقايق|دقائق)').firstMatch(clause);
    if (mins != null) {
      final v = int.tryParse(mins.group(1) ?? '');
      if (v != null && v > 0 && v <= 600) return v;
    }
    if (RegExp(r'(?<!ال)ساع[ةه](?!\s*\d)').hasMatch(clause) &&
        !RegExp(r'الساع[ةه]').hasMatch(clause)) {
      return 60;
    }
    return null;
  }

  /// كلمات مش أسماء ناس لو جت بعد "دكتور".
  static const List<String> _nameStopWords = <String>[
    'عيادة',
    'عياده',
    'كشف',
    'بكرة',
    'بكره',
    'النهاردة',
    'النهارده',
    'يوم',
    'بعد',
    'الساعة',
    'الساعه',
    'الصبح',
    'بليل',
    'بالظبط',
    'بالضبط',
    'كمان',
    'حوالي',
    'تقريبا',
    'تقريباً',
    'تقريبًا',
    'في',
    'عند',
    'مع',
    'على',
    'علي',
    'اللي',
    'الجاي',
    'الجاية',
    'اسنان',
    'أسنان',
    'عيون',
    'باطنة',
    'باطنه',
    'عظام',
    'جلدية',
    'جلديه',
    'أطفال',
    'اطفال',
    'اسه',
    'الاسنان',
  ];

  /// المكان اللي المستخدم قاله بنفسه: "في شربين"، "في السنتر"، "في البيت".
  /// مفيش مكان مخترع: من غير "في" + كلمة مش وقت، بيرجع null والشاشة تقول
  /// "مش محدد" زي ما هي.
  String? _placeFromClause(String clause) {
    const stop = {
      'بكرة', 'بكره', 'النهارده', 'النهاردة', 'امبارح', 'الصبح', 'العصر',
      'المسا', 'المساء', 'الليل', 'بالليل', 'الاسبوع', 'الأسبوع', 'الشهر',
      'الساعة', 'الساعه', 'حاجة', 'حاجه', 'حال', 'حالة', 'الحقيقة', 'الواقع',
      'نفسه', 'نفسها', 'الباقي', 'الأول', 'الاول', 'جنيه', 'دقيقة', 'ساعة',
    };
    final re = RegExp(
        r'(?:^|[\s،,])(?:في|فى)\s+((?:[\u0600-\u06FF]{3,})(?:\s+[\u0600-\u06FF]{2,}){0,2})');
    for (final m in re.allMatches(clause)) {
      final words = m.group(1)!.trim().split(RegExp(r'\s+'));
      while (words.isNotEmpty && stop.contains(words.last)) {
        words.removeLast();
      }
      final place = words.join(' ').trim();
      if (place.isNotEmpty) return place;
    }
    return null;
  }

  /// اسم الدكتور من الجملة نفسها: "الدكتور محمود" -> محمود. التخصصات
  /// والكلمات الزمنية مش أسماء، ومحدش بيقول "الدكتور العيادة".
  static String _doctorName(String clause) {
    final m = RegExp(
      r'(?:الدكتور[ةه]?|دكتور[ةه]?|د\.)\s+((?:[\u0600-\u06FF]{2,}[ \t]*){1,2})',
      caseSensitive: false,
    ).firstMatch(clause);
    if (m == null) return '';
    final out = <String>[];
    for (final word in (m.group(1) ?? '').trim().split(RegExp(r'\s+'))) {
      if (word.isEmpty || _nameStopWords.contains(word)) break;
      out.add(word);
      if (out.length == 2) break;
    }
    return out.join(' ');
  }

  /// الوقت اللي طلع من الجملة، وهل هو فعلاً من كلام المستخدم (ساعة قالها أو
  /// وقت صلاة قاله) ولا مجرد مكان فاضي بيتحط في الشاشة عشان يختار.
  _ClauseTime _resolveClauseDateTime(
      String clause, DateTime now, Map<String, String>? prayerTimes) {
    // 0. "بعد ساعتين"، "بعد نص ساعة"، "بعد 20 دقيقة": مدة من دلوقتي،
    // مش ساعة على الساعة. الرقم والوحدة هما اللي بيحددوها.
    // "بعد 3 أيام" / "بعد أسبوعين" / "بعد شهر" مش مدة ساعات: دول تواريخ.
    final dayUnitAfter = RegExp(
            r'بعد\s*(?:\d{1,2}|نص|ربع)\s*(?:أيام|ايام|يوم|أسبوع|اسبوع|أسابيع|اسابيع|شهر|شهور)')
        .hasMatch(clause);
    final rel = dayUnitAfter
        ? null
        : RegExp(
                r'بعد\s+(نص|ربع|ساعتين|ساعه|ساعة|\d{1,2})\s*(ساعتين|ساعه|ساعة|ساعات|دقيقه|دقيقة|دقايق|دقائق)?')
            .firstMatch(clause);
    if (rel != null) {
      final qtyRaw = rel.group(1)!;
      final unit = rel.group(2) ?? 'ساعة';
      final qty = switch (qtyRaw) {
        'نص' => 0.5,
        'ربع' => 0.25,
        'ساعتين' => 2.0,
        'ساعه' || 'ساعة' => 1.0,
        _ => double.tryParse(qtyRaw) ?? 1.0,
      };
      final minutes = unit.contains('ساع')
          ? (qty * 60).round()
          : (unit.contains('نص') ? 30 : qty.round());
      return _ClauseTime(now.add(Duration(minutes: minutes)), true);
    }
    // "نص الليل" من غير رقم = 12 بالليل.
    if (clause.contains('نص الليل') || clause.contains('نصف الليل')) {
      final midnight = DateTime(now.year, now.month, now.day);
      final next = midnight.isAfter(now) ? midnight : midnight.add(const Duration(days: 1));
      return _ClauseTime(next, true);
    }

    // 1. Determine day offset
    var dayOffset = 0;
    // "يوم 15": يوم الشهر نفسه، الشهر ده لو لسه جاي وإلا اللي بعده.
    var dayOfMonth = 0;
    final domMatch = RegExp(r'(?:يوم|في يوم)\s*(\d{1,2})(?!\s*[:.])').firstMatch(clause);
    if (domMatch != null) {
      final d = int.tryParse(domMatch.group(1) ?? '') ?? 0;
      if (d >= 1 && d <= 31) dayOfMonth = d;
    }
    if (clause.contains('بعد بكرة') ||
        clause.contains('بعد بكره') ||
        clause.contains('ba3d bokra')) {
      dayOffset = 2;
    } else if (clause.contains('بكرة') ||
        clause.contains('بكره') ||
        clause.contains('غدا') ||
        clause.contains('غداً') ||
        clause.contains('bokra')) {
      dayOffset = 1;
    } else {
      // Check explicit Arabic weekday names
      final weekdays = <String, int>{
        'الاتنين': DateTime.monday,
        'الإثنين': DateTime.monday,
        'الاثنين': DateTime.monday,
        'التلات': DateTime.tuesday,
        'الثلاثاء': DateTime.tuesday,
        'الاربع': DateTime.wednesday,
        'الأربع': DateTime.wednesday,
        'الاربعاء': DateTime.wednesday,
        'الأربعاء': DateTime.wednesday,
        'الخميس': DateTime.thursday,
        'الجمعة': DateTime.friday,
        'الجمعه': DateTime.friday,
        'السبت': DateTime.saturday,
        'الحد': DateTime.sunday,
        'الأحد': DateTime.sunday,
        'الاحد': DateTime.sunday,
      };
      for (final entry in weekdays.entries) {
        if (clause.contains(entry.key)) {
          var diff = (entry.value - now.weekday) % 7;
          if (diff <= 0) diff += 7;
          dayOffset = diff;
          break;
        }
      }
    }

    // الشهر والأسبوع اللي جايين: "بعد أسبوع"، "الشهر الجاي"، "آخر الشهر"،
    // "أول الشهر الجاي"، "يوم 15 الشهر الجاي".
    final monthNext = RegExp(
            r'(?:الشهر\s+(?:ال)?(?:جاي|جاى|جي|قادم)|بعد\s+شهر|شهر\s+من\s+دلوقتي)')
        .hasMatch(clause);
    final weekTwo = RegExp(r'(?:بعد\s+(?:أسبوعين|اسبوعين)|أسبوعين|اسبوعين)')
        .hasMatch(clause);
    final daysAhead = RegExp(r'بعد\s*(\d{1,2})\s*(?:أيام|ايام|يوم)')
        .firstMatch(clause);
    final weekNext = RegExp(
            r'(?:بعد\s+(?:أسبوع|اسبوع)|(?:الأسبوع|الاسبوع)\s+(?:اللي\s+)?(?:جاي|جاى|جي)|كمان\s+أسبوع)')
        .hasMatch(clause);
    final monthEnd = RegExp(r'(?:آخر|اخر|نهاية|نهايه)\s+الشهر').hasMatch(clause);
    final monthStartNext = RegExp(
            r'(?:أول|اول)\s+الشهر\s+(?:ال)?(?:جاي|جاى|جي|قادم)')
        .hasMatch(clause);
    final today = DateTime(now.year, now.month, now.day);
    DateTime baseDay;
    if (monthEnd && monthNext) {
      baseDay = DateTime(now.year, now.month + 2, 0); // آخر يوم في الشهر الجاي
    } else if (monthStartNext) {
      baseDay = DateTime(now.year, now.month + 1, 1); // أول الشهر الجاي
    } else if (monthEnd) {
      baseDay = DateTime(now.year, now.month + 1, 0); // آخر الشهر ده
    } else if (monthNext && dayOffset == 0) {
      final lastNext = DateTime(now.year, now.month + 2, 0).day;
      final d = (dayOfMonth > 0 ? dayOfMonth : now.day).clamp(1, lastNext);
      baseDay = DateTime(now.year, now.month + 1, d);
    } else if (dayOfMonth > 0 && dayOffset == 0) {
      final thisMonth = DateTime(now.year, now.month,
          dayOfMonth.clamp(1, DateTime(now.year, now.month + 1, 0).day));
      baseDay = thisMonth.isBefore(today)
          ? DateTime(now.year, now.month + 1,
              dayOfMonth.clamp(1, DateTime(now.year, now.month + 2, 0).day))
          : thisMonth;
    } else if (weekTwo && dayOffset == 0) {
      baseDay = today.add(const Duration(days: 14));
    } else if (daysAhead != null && dayOffset == 0) {
      baseDay = today.add(Duration(days: int.parse(daysAhead.group(1)!)));
    } else if (weekNext && dayOffset == 0) {
      baseDay = today.add(const Duration(days: 7));
    } else {
      baseDay = today.add(Duration(days: dayOffset));
    }

    // 2. Check Prayer Time Anchor (use defaults if Muslim Mode is off)
    final effectivePrayers = prayerTimes ??
        const <String, String>{
          'fajr': '04:55',
          'dhuhr': '11:50',
          'asr': '14:40',
          'maghrib': '17:02',
          'isha': '18:22',
        };

    DateTime? parsePrayer(String key) {
      final raw = effectivePrayers[key];
      if (raw == null) return null;
      final parts = raw.split(':');
      final h = int.tryParse(parts[0]) ?? 12;
      final m = parts.length > 1 ? (int.tryParse(parts[1]) ?? 0) : 0;
      return DateTime(baseDay.year, baseDay.month, baseDay.day, h, m);
    }

    final prayerKeywords = <String, String>{
      'الفجر': 'fajr',
      'فجر': 'fajr',
      'الظهر': 'dhuhr',
      'الضهر': 'dhuhr',
      'ضهر': 'dhuhr',
      'العصر': 'asr',
      'عصر': 'asr',
      'المغرب': 'maghrib',
      'مغرب': 'maghrib',
      'العشاء': 'isha',
      'العشا': 'isha',
      'عشاء': 'isha',
    };

    // "الساعة 12:05 بعد الضهر" ساعة صريحة، مش "بعد الضهر" بس.
    final hasExplicitClock = _matchClock(clause) != null;
    for (final entry in prayerKeywords.entries) {
      if (!hasExplicitClock &&
          (clause.contains('قبل ${entry.key}') ||
              clause.contains('بعد ${entry.key}'))) {
        final pTime = parsePrayer(entry.value);
        if (pTime != null) {
          final isBefore = clause.contains('قبل ${entry.key}');
          var deltaMinutes =
              entry.value == 'fajr' ? 30 : (entry.value == 'maghrib' ? 15 : 20);
          if (clause.contains('بساعة') || clause.contains('بساعه')) {
            deltaMinutes = 60;
          } else if (clause.contains('بنص ساعة') ||
              clause.contains('بنصف ساعة')) {
            deltaMinutes = 30;
          }
          return _ClauseTime(
            isBefore
                ? pTime.subtract(Duration(minutes: deltaMinutes))
                : pTime.add(Duration(minutes: deltaMinutes)),
            true,
          );
        }
      }
    }

    // 3. Check Explicit Clock Time ("الساعة 8:00", "الساعه 5 ونص", "sa3a 5")
    final clockMatch = _matchClock(clause);

    if (clockMatch != null) {
      final rawH = int.tryParse(clockMatch.group(2) ?? '17') ?? 17;
      var minute = int.tryParse(clockMatch.group(3) ?? '0') ?? 0;

      if (clause.contains('ونص') || clause.contains('ونصف')) minute = 30;
      if (clause.contains('وربع')) minute = 15;

      final isMorning = clause.contains('الصبح') ||
          clause.contains('صباحا') ||
          clause.contains('صباحاً') ||
          clause.contains('الفجر') ||
          RegExp(r'\bam\b', caseSensitive: false).hasMatch(clause);
      final isExplicitNight = clause.contains('مساء') ||
          clause.contains('مساءً') ||
          clause.contains('بليل') ||
          clause.contains('بالليل') ||
          clause.contains('باليل') ||
          clause.contains('الليل') ||
          RegExp(r'\bpm\b', caseSensitive: false).hasMatch(clause);

      final isAfterNoon = clause.contains('بعد الضهر') ||
          clause.contains('بعد الظهر') ||
          clause.contains('بعد الضحى') ||
          clause.contains('بعد الضحي') ||
          // "الساعة 5 العصر" بعد ضهر، مش 5 الصبح.
          clause.contains('العصر') ||
          // "الساعة 12 الضهر" = 12 بالنهار.
          RegExp(r'(?:^|\s)(?:الضهر|الظهر)(?:\s|$)').hasMatch(clause);
      final hasMeridiem = isMorning || isExplicitNight || isAfterNoon;

      // "الساعة 5" من غير "الصبح" ولا "بالليل": مفيش حد بيقصد 5 الصبح،
      // فالساعات من 1 لـ 7 معناها بعد الضهر. من 8 لـ 11 بنميل للصبح لو
      // لسه وقتنا قبل الضهر، وإلا بالليل. وكلها بتتعلّم تخمين عشان تطلع
      // بالبرتقالي في الشاشة وتتغيّر بلمسة واحدة.
      DateTime bareHour(int rawHour) {
        final am =
            DateTime(baseDay.year, baseDay.month, baseDay.day, rawHour, minute);
        final pm = am.add(const Duration(hours: 12));
        if (rawHour >= 1 && rawHour <= 7) {
          if (pm.isAfter(now)) return pm;
          return pm.add(const Duration(days: 1));
        }
        // ٨–١١ من غير ص/م: لو لسه الصبح (قبل الظهر) بناخده صبح، وإلا أقرب
        // فرصة جاية. الحالتين متعلّمين كتخمين في شاشة المراجعة.
        if (now.hour < 12 && am.isAfter(now)) return am;
        if (pm.isAfter(now)) return pm;
        return am.add(const Duration(days: 1));
      }

      var hour = rawH;
      var guessed = false;
      if (rawH >= 1 && rawH <= 11 && !hasMeridiem) {
        return _ClauseTime(bareHour(rawH), true, guess: true);
      }
      if (rawH == 12 && !hasMeridiem) {
        final noon =
            DateTime(baseDay.year, baseDay.month, baseDay.day, 12, minute);
        final midnight =
            DateTime(baseDay.year, baseDay.month, baseDay.day, 0, minute);
        final nextMidnight = midnight.isAfter(now)
            ? midnight
            : midnight.add(const Duration(days: 1));
        return _ClauseTime(noon.isAfter(now) ? noon : nextMidnight, true,
            guess: true);
      }
      if (rawH >= 1 && rawH <= 11) {
        if (!isMorning || isExplicitNight) {
          hour = rawH + 12;
        }
      } else if (rawH == 12 && isMorning) {
        hour = 0;
      } else if (rawH == 12 && isExplicitNight) {
        hour = 0; // 12 بالليل = نص الليل
      }

      if (clause.contains('الا ربع') || clause.contains('إلا ربع')) {
        return _ClauseTime(
          DateTime(baseDay.year, baseDay.month, baseDay.day, hour, 0)
              .subtract(const Duration(minutes: 15)),
          true,
          guess: guessed,
        );
      }

      return _ClauseTime(
          DateTime(baseDay.year, baseDay.month, baseDay.day, hour % 24, minute),
          true,
          guess: guessed);
    }

    // 3.4 رقم لوحده بعد كلمة يوم = ساعة: "بكرة 8"، "النهاردة 6". تخمين،
    // والشاشة بتعرضه بالبرتقالي.
    final bareAfterDay = RegExp(
            r'(?:بكرة|بكره|النهاردة|النهارده)\s*(\d{1,2})(?![\d:.])')
        .firstMatch(clause);
    if (bareAfterDay != null) {
      final h = int.tryParse(bareAfterDay.group(1) ?? '') ?? 0;
      if (h >= 1 && h <= 23) {
        final am = DateTime(baseDay.year, baseDay.month, baseDay.day, h);
        final pm = am.add(const Duration(hours: 12));
        final at = h <= 7 ? pm : (pm.isAfter(now) ? pm : am);
        return _ClauseTime(at, true, guess: true);
      }
    }

    // 3.5 "ميعاد العصر" من غير ساعة: وقت الصلاة نفسه، مش وقت مخترع.
    for (final entry in prayerKeywords.entries) {
      if (clause.contains('بعد ${entry.key}') ||
          clause.contains('قبل ${entry.key}')) {
        continue;
      }
      if (clause.contains(entry.key)) {
        final pTime = parsePrayer(entry.value);
        if (pTime != null) return _ClauseTime(pTime, true);
      }
    }

    // 4. مفيش وقت في كلام المستخدم: بنرجّع مكان فاضي (بداية اليوم المستهدف)
    // ومش "وقت" — الشاشة بتقول "مش محدد" والمستخدم هو اللي يختار. مفيش
    // now + ساعتين ولا 18:00 ثابتة تتحسب كأنه قالها.
    return _ClauseTime(
        DateTime(baseDay.year, baseDay.month, baseDay.day), false);
  }

  /// قاعدة التكرار من الكلام: "كل يوم"، "كل أسبوع"، "كل شهر"، "كل سبت".
  String? _recurrenceRuleFromClause(String clause, DateTime start) {
    if (RegExp(r'(كل يوم|يوميا|يوميًا|كل يومين)').hasMatch(clause)) {
      return 'daily';
    }
    if (RegExp(r'(كل اسبوع|كل أسبوع|اسبوعيا|أسبوعيًا|كل جمعة|كل خميس)')
        .hasMatch(clause)) {
      return 'weekly';
    }
    if (RegExp(r'(كل شهر|شهريا|شهريًا|يوم\s+\d{1,2}\s+كل شهر)')
        .hasMatch(clause)) {
      return 'monthly';
    }
    return null;
  }

  /// "قبلها بأسبوع" -> 10080 دقيقة. بيرجع null لو الوحدة مش معروفة.
  int? _reminderOffsetBefore(String clause) {
    final m = RegExp(
            r'(?:بأسبوع|باسبوع|أسبوع|اسبوع|بيوم|يوم|بشهر|شهر|بساعة|بساعه|ساعتين)')
        .firstMatch(clause);
    final unit = m?.group(0) ?? '';
    if (unit.contains('أسبوع') || unit.contains('اسبوع')) return 7 * 24 * 60;
    if (unit.contains('شهر')) return 30 * 24 * 60;
    if (unit.contains('ساعتين')) return 120;
    if (unit.contains('ساعة') || unit.contains('ساعه')) return 60;
    if (unit.contains('يوم')) return 24 * 60;
    return null;
  }

  /// نفس الحاجة مرتين في نفس الكلام: بتتسجل مرة واحدة، والرد بيقول إيه
  /// اللي اتدمج، عشان لو دفع مرتين فعلاً يقول ونسجلها.
  String? _mergeDuplicates(
      List<ParsedEventItem> events, List<ParsedTransactionItem> txs) {
    final notes = <String>[];
    final seenEvents = <String>{};
    final keptEvents = <ParsedEventItem>[];
    for (final e in events) {
      final key = '${e.title}|${e.startTime.year}-${e.startTime.month}-${e.startTime.day} ${e.startTime.hour}:${e.startTime.minute}';
      if (seenEvents.add(key)) {
        keptEvents.add(e);
      } else {
        notes.add('سجلت ميعاد واحد "${e.title}" — قلت نفس الحاجة مرتين');
      }
    }
    events
      ..clear()
      ..addAll(keptEvents);

    final seenTx = <String>{};
    final keptTx = <ParsedTransactionItem>[];
    for (final t in txs) {
      final key =
          '${t.type}|${t.amount.toStringAsFixed(2)}|${t.transactionDate.year}-${t.transactionDate.month}-${t.transactionDate.day}';
      if (seenTx.add(key)) {
        keptTx.add(t);
      } else {
        notes.add('سجلت ${t.amount.toStringAsFixed(t.amount == t.amount.roundToDouble() ? 0 : 2)} مرة واحدة — قلت نفس الحاجة مرتين');
      }
    }
    txs
      ..clear()
      ..addAll(keptTx);
    return notes.isEmpty ? null : notes.join('، ');
  }

  /// تصحيح في نفس المونولوج. بيرجع true لو اتعالج، عشان الجملة ما تتحولش
  /// لحاجة جديدة.
  bool _applyCorrectionClause(
    String clause,
    List<ParsedEventItem> events,
    List<ParsedTransactionItem> txs,
    List<ParsedDebtItem> debts,
    DateTime now,
  ) {
    final c = digitsForSpokenNumbers(clause);
    final isFix = RegExp(r'(?:^|\s)(?:لأ|لا|مش|خلّيها|خليها|بدلها|قصدي|يعني)')
        .hasMatch(c.trim());
    if (!isFix) return false;

    // "قصدي محمد": الاسم الصح بدل الغلط في آخر ميعاد.
    final nameFix = RegExp(r'قصدي\s+([\u0621-\u064A]{3,})').firstMatch(c);
    if (nameFix != null && events.isNotEmpty) {
      final name = nameFix.group(1)!;
      final last = events.removeLast();
      events.add(last.copyWith(
          title: last.title.replaceAll(
              RegExp(r'(مع الدكتور|الدكتور|دكتور)\s+\S+$'), 'الدكتور $name')));
      return true;
    }

    // ساعة: "خلّيها 9" — نفس النهار ونفس الصبح/بالليل بتاع الوقت القديم.
    final clock = RegExp(r'(?:خلّيها|خليها|الساعة|الساعه)\s*(\d{1,2})(?!\d)')
        .firstMatch(c);
    final onlyNumber = RegExp(r'^(?:لأ|لا|مش|خلّيها|خليها)?\s*(\d{1,2})\s*$').firstMatch(c.trim());
    final hourRaw = clock?.group(1) ?? onlyNumber?.group(1);
    if (hourRaw != null && events.isNotEmpty && int.parse(hourRaw) <= 23) {
      final h = int.parse(hourRaw);
      final last = events.removeLast();
      final old = last.startTime;
      final keepPm = old.hour >= 12;
      var hour = h;
      if (keepPm && h < 12) hour = h + 12;
      if (!keepPm && h == 12) hour = 0;
      events.add(last.copyWith(
        startTime: DateTime(old.year, old.month, old.day, hour, old.minute),
      ));
      return true;
    }

    // مبلغ: "لأ مش 200 خلّيها 250".
    final amtFix = RegExp(r'(?:خلّيها|خليها)\s*(\d+(?:[.,]\d+)?)').firstMatch(c);
    // "خدت من كريم 200، لأ مش 200 خلّيها 250": التصحيح بيمسك الدين مش حركة.
    if (amtFix != null && txs.isEmpty && debts.isEmpty) {
      // تصحيح مبلغ أول مرة: الحركة نفسها بتتسجل بالمبلغ الصح.
      final v = double.tryParse(amtFix.group(1)!.replaceAll(',', '.'));
      if (v != null && v > 0) {
        final isIncome = RegExp(r'(قبضت|دخل|جالي)').hasMatch(c);
        txs.add(ParsedTransactionItem(
          type: isIncome ? 'income' : 'expense',
          amount: v,
          category: isIncome ? 'دخل' : 'مصروف',
          note: _cleanClauseNote(c),
        ));
        return true;
      }
    }
    if (amtFix != null && txs.isEmpty && debts.isNotEmpty) {
      final v = double.tryParse(amtFix.group(1)!.replaceAll(',', '.'));
      if (v != null && v > 0) {
        final last = debts.removeLast();
        debts.add(last.copyWith(amount: v));
        return true;
      }
    }
    if (amtFix != null && txs.isNotEmpty) {
      final v = double.tryParse(amtFix.group(1)!.replaceAll(',', '.'));
      if (v != null) {
        final last = txs.removeLast();
        txs.add(last.copyWith(amount: v));
        return true;
      }
    }
    return false;
  }

  void _parseSingleClause({
    required String rawClause,
    required DateTime now,
    required Map<String, String>? prayerTimes,
    required EducationStage stage,
    required List<ParsedEventItem> events,
    required List<ParsedTransactionItem> txs,
    required List<ParsedDebtItem> debts,
    required List<ParsedCommitmentItem> commitments,
    DateTime? contextDay,
  }) {
    // الأرقام زي ما بتتقال: "خمسين"، "ألفين ومية"، "تلات تلاف".
    final clause = digitsForSpokenNumbers(rawClause);
    // Gam'eya with a month count is a recurring monthly commitment.
    if (_tryParseGameyaCommitment(clause, now, commitments)) return;
    // "دفعت تمن التليفون 12000 بالتقسيط على 12 شهر": قسط شهري + مصروف النهاردة.
    if (_tryParseInstallmentCommitment(clause, now, commitments, txs)) return;

    // -------------------------------------------------------------------------
    // A. Event Intent Detection (Classes, Doctor, Work, Study, Appointments)
    // -------------------------------------------------------------------------
    final isClass = clause.contains('درس') ||
        clause.contains('حصة') ||
        clause.contains('حصه') ||
        clause.contains('محاضرة') ||
        clause.contains('محاضره') ||
        clause.contains('سكشن') ||
        clause.contains('كورس') ||
        clause.contains('dars') ||
        clause.contains('7esa');

    final isDoctor = clause.contains('دكتور') ||
        clause.contains('عيادة') ||
        clause.contains('عياده') ||
        clause.contains('كشف') ||
        clause.contains('اسنان') ||
        clause.contains('أسنان') ||
        clause.contains('doctor');

    // "الشغل" كلمة بتتقال في الفلوس كتير ("قبضت من الشغل"، "روحت الشغل").
    // عشان تبقى ميعاد لازم شكل ميعاد: ساعة أو يوم أو "اجتماع".
    final hasWhen = _matchClock(clause) != null ||
        RegExp(r'(بكرة|بكره|النهارده|النهاردة|بعد بكرة|يوم\s*\d|السبت|الأحد|الاحد|الاتنين|الثلاثاء|التلات|الأربع|الاربع|الخميس|الجمعة|الجمعه|الجاي|الجاية)')
            .hasMatch(clause);
    final isWork = clause.contains('اجتماع') ||
        ((clause.contains('شغل') ||
                clause.contains('شفت') ||
                clause.contains('دوام') ||
                clause.contains('work')) &&
            hasWhen);
    final isStudy = clause.contains('مذاكرة') ||
        clause.contains('مذاكره') ||
        clause.contains('هذاكر') ||
        clause.contains('مراجعة') ||
        clause.contains('مراجعه') ||
        clause.contains('mozakra');
    // إجراء طبي بدون كلمة "دكتور": "عندي حقنة الساعة 12". بنكتب اسمه زي ما قاله.
    final medicalWord = RegExp(
            r'(حقنة|حقنه|تحليل|تحاليل|علاج|دواء|دوا|أشعة|اشعة|سونار|تطعيم|فحص|عملية)')
        .firstMatch(clause)
        ?.group(1);
    final isExam = RegExp(r'(امتحان|إمتحان|اختبار|كويز|كويز)').hasMatch(clause);
    final isReminder = RegExp(r'(فكرني|فكّرني|ذكرني|ذكّرني|افتكرني)').hasMatch(clause);
    // "فكرني بيهم" / "ذكرني بحاجة": مفيش حاجة تتسجل، فالسؤال أحسن من
    // ميعاد عنوانه "بيهم".
    final reminderTitle = isReminder ? _reminderTitle(clause) : null;
    final reminderIsReal = reminderTitle != null &&
        reminderTitle != 'تذكير' &&
        !RegExp(r'^ب?(?:يهم|يه|ها|هم|حاجة|حاجه|كذا|موضوع|حاجات|شي|اللي|الي|كده)(?:\s|$)')
            .hasMatch(reminderTitle);
    // "صرفت 200 على الدوا" مصروف، مش ميعاد. الدوا ميعاد بس لو فيه وقت.
    final medicalIsAppt =
        medicalWord != null && !RegExp(r'(صرفت|دفعت|اشتريت)').hasMatch(clause);
    final isGeneralAppt = medicalIsAppt ||
        isExam ||
        (isReminder && reminderIsReal) ||
        clause.contains('ميعاد') ||
        clause.contains('موعد') ||
        clause.contains('حجزت') ||
        RegExp(r'(احجزلي|احجزلى|احجز\s)').hasMatch(clause) ||
        RegExp(r'(تجديد|رخصة|رخصه|استخراج)').hasMatch(clause) ||
        clause.contains('مشوار') ||
        clause.contains('مقابلة') ||
        clause.contains('مقابله') ||
        clause.contains('تمرين') ||
        (clause.contains('سفر') &&
            !RegExp(r'(صرفت|دفعت|اشتريت)').hasMatch(clause)) ||
        // "فرح بنت خالتي الساعة 8": مناسبة بوقت، بتتسجل ميعاد.
        (RegExp(r'(فرح|عزومة|عزومه|سبوع|كتب\s+كتاب)').hasMatch(clause) &&
            hasWhen &&
            !RegExp(r'(صرفت|دفعت|اشتريت)').hasMatch(clause));

    if (isClass || isDoctor || isWork || isStudy || isGeneralAppt) {
      final resolvedTime = _resolveClauseDateTime(clause, now, prayerTimes);
      final startTime = resolvedTime.at;
      // المدة اللي قالها بنفسه. لو مقلش: مفيش 45 ولا 60 — الشاشة تسأله.
      final statedDuration = _durationFromClause(clause);
      // المكان اللي قاله بنفسه ("في شربين")، عشان الشاشة ما تقولش "مش محدد"
      // وهو قاله. لو مقلش، بيفضل null.
      final saidPlace = _placeFromClause(clause);
      final eventsBefore = events.length;

      if (isClass) {
        // مفيش "مادة دراسية" افتراضية: لو مقلش المادة، العنوان يبقى "حصة" بس.
        var subject = '';
        if (clause.contains('فيزيا') || clause.contains('physics'))
          subject = 'فيزياء';
        if (clause.contains('كيميا') || clause.contains('chemistry'))
          subject = 'كيمياء';
        if (clause.contains('رياضة') ||
            clause.contains('رياضه') ||
            clause.contains('رياضيات') ||
            clause.contains('math')) subject = 'رياضيات';
        if (clause.contains('عربي') || clause.contains('arabic'))
          subject = 'لغة عربية';
        if (clause.contains('انجليزي') || clause.contains('english'))
          subject = 'لغة إنجليزية';
        if (clause.contains('برمجة') ||
            clause.contains('برمجه') ||
            clause.contains('coding')) subject = 'برمجة';
        if (clause.contains('احياء') || clause.contains('أحياء'))
          subject = 'أحياء';

        // كلمة المستخدم بتغلب: لو قال "محاضرة" أو "حصة" بنسيبها زي ما قال.
        // لو مقلش، بنستخدم كلمة مرحلته: محاضرة للجامعة، كورس للخريج، حصة للمدرسة.
        final vocab = StageVocabulary.forStage(stage);
        final saidLecture =
            clause.contains('محاضرة') || clause.contains('محاضره');
        final saidLesson = clause.contains('حصة') ||
            clause.contains('حصه') ||
            clause.contains('درس');
        final sessionWord =
            saidLecture ? 'محاضرة' : (saidLesson ? 'حصة' : vocab.session);
        events.add(ParsedEventItem(
          title: subject.isEmpty ? sessionWord : '$sessionWord $subject',
          category: 'class_lesson',
          subjectName: subject.isEmpty ? null : subject,
          instructorOrPlace: saidPlace,
          startTime: startTime,
          durationMinutes: statedDuration ?? 0,
          durationNeedsConfirm: statedDuration == null,
          reminderType: 'voice_call',
        ));
      } else if (isDoctor) {
        String specialty = '';
        if (clause.contains('اسنان') || clause.contains('أسنان'))
          specialty = 'أسنان';
        else if (clause.contains('عيون'))
          specialty = 'عيون';
        else if (clause.contains('باطنة') || clause.contains('باطنه'))
          specialty = 'باطنة';
        else if (clause.contains('عظام'))
          specialty = 'عظام';
        else if (clause.contains('جلدية') || clause.contains('جلديه'))
          specialty = 'جلدية';
        else if (clause.contains('أطفال') || clause.contains('اطفال'))
          specialty = 'أطفال';

        // اسم الدكتور جزء من الميعاد: "الدكتور محمود" مش "موعد كشف طبي".
        // التخصص بيفضل تلميح جنبه، مش بديل عن الاسم.
        final doctorName = _doctorName(clause);
        // العنوان من كلامه: الاسم لو قاله، والتخصص لو قاله، وإلا "موعد" بس.
        // مفيش "كشف طبي وعيادة" ولا "العيادة" من عندنا.
        final title = doctorName.isNotEmpty
            ? 'موعد مع الدكتور $doctorName${specialty.isNotEmpty ? ' - $specialty' : ''}'
            : (specialty.isNotEmpty ? 'موعد دكتور $specialty' : 'موعد');
        events.add(ParsedEventItem(
          title: title,
          category: 'appointment',
          instructorOrPlace:
              doctorName.isNotEmpty ? 'الدكتور $doctorName' : saidPlace,
          startTime: startTime,
          durationMinutes: statedDuration ?? 0,
          durationNeedsConfirm: statedDuration == null,
          reminderType: 'voice_call',
        ));
      } else if (isWork) {
        events.add(ParsedEventItem(
          title: clause.contains('اجتماع') ? 'اجتماع عمل' : 'موعد عمل وشفت',
          category: 'appointment',
          instructorOrPlace: saidPlace,
          startTime: startTime,
          durationMinutes: statedDuration ?? 0,
          durationNeedsConfirm: statedDuration == null,
          reminderType: 'voice_call',
        ));
      } else if (isStudy) {
        final isCall = clause.contains('رن') ||
            clause.contains('كلمني') ||
            clause.contains('مكالمة');
        events.add(ParsedEventItem(
          title: 'جلسة مذاكرة وتركيز',
          category: 'study_session',
          instructorOrPlace: saidPlace,
          startTime: startTime,
          durationMinutes: statedDuration ?? 0,
          durationNeedsConfirm: statedDuration == null,
          reminderType: isCall ? 'voice_call' : 'notification',
        ));
      } else {
        events.add(ParsedEventItem(
          // لو قال "موعد" بنكتب "موعد"، مش "مشوار وميعاد شخصي".
          title: medicalIsAppt && medicalWord != null
              ? medicalWord
              : isExam
              ? 'امتحان'
              : (isReminder && reminderIsReal ? reminderTitle : null) ??
                  (clause.contains('تمرين')
              ? 'موعد تمرين ورياضة'
              : (clause.contains('مقابلة') || clause.contains('مقابله')
                  ? 'مقابلة هامة'
                  : (RegExp(r'(?:فرح|عزومة|عزومه|سبوع|كتب\s+كتاب)\s+([\u0621-\u064A ]{2,22})')
                              .firstMatch(clause)
                              ?.group(0)
                              ?.replaceAll(RegExp(r'\s*(?:الساعة|الساعه).*$'), '')
                              .trim() ??
                          (clause.contains('موعد') || clause.contains('ميعاد')
                              ? 'موعد'
                              : 'مشوار وميعاد شخصي')))),
          category: 'appointment',
          instructorOrPlace: saidPlace,
          startTime: startTime,
          durationMinutes: statedDuration ?? 0,
          durationNeedsConfirm: statedDuration == null,
          reminderType: 'voice_call',
        ));
      }

      // الوقت مش من كلامه (مفيش ساعة، أو "بكرة" من غير ساعة، أو ساعة مش
      // مقروءة): يتساب للمستخدم يختاره في شاشة المراجعة، بدل ما نخترع وقت
      // ونبعته كأنه صح.
      if ((!resolvedTime.fromUser || resolvedTime.guess) &&
          events.length > eventsBefore) {
        events[events.length - 1] =
            events.last.copyWith(timeNeedsConfirm: true);
      }

      // الفلوس جوه جملة فيها ميعاد: لازم علامة فلوس واضحة، مش أي رقم.
      // "ميعاد الساعة 5" مفيش فيه فلوس، "ميعاد 8 ونص بـ 80" فيه.
      final moneyMarker = RegExp(
              r'(?:جنيه|جنية|geneh|egp|ج\.م|دولار|ريال|يورو|درهم)',
              caseSensitive: false)
          .hasMatch(clause) ||
          RegExp(r'(?:^|\s)(?:بـ|ب)\s*\d').hasMatch(clause) ||
          RegExp(r'(?:دفعت|صرفت|اشتريت|قبضت|دخل|خدت|حجزت|اصرف|أصرف)').hasMatch(clause);
      if (!moneyMarker) return;
    }

    // -------------------------------------------------------------------------
    // B. Financial & Debt Patterns inside this isolated clause
    // -------------------------------------------------------------------------
    // "لأ مش 200 خلّيها 250" تصحيح، مش حركة جديدة.
    if (RegExp(r'^(?:لأ|لا|مش)\s').hasMatch(clause.trim()) &&
        (clause.contains('خلّيها') || clause.contains('خليها'))) {
      return;
    }
    // "باقي عليه 150" بيعدّ اللي فاضل، مش مصروف.
    if (RegExp(r'باقي\s+علي(?:ه|ها|هم|هما)').hasMatch(clause)) return;
    // "من 100 لـ200" / "20 أو 21": مدى أو اختيار، مش مبلغ ولا يوم. بنسأل.
    if (RegExp(r'\d+\s*(?:لـ|ل\b|الى|إلى|-)\s*\d+|\d+\s*أو\s*\d+')
        .hasMatch(clause)) {
      return;
    }
    // "يعني المجموع 100": بيعدّ اللي اتقال، مش مصروف جديد.
    if (txs.isNotEmpty &&
        RegExp(r'(?:المجموع|الاجمالي|الإجمالي|كده\s+يبقى|يبقى\s+كده)')
            .hasMatch(clause)) {
      return;
    }
    final amount = _extractClauseAmount(clause);
    if (amount <= 0) return;
    // "قسط العربية 1200 آخر الشهر": التزام بمبلغ وتاريخ استحقاق، مش مصروف.
    final isDueThing = RegExp(
            r'(قسط|اقساط|أقساط|تأمين|تامين|التزام|ايجار|إيجار|فاتورة|فاتوره|جمعية|جمعيه)')
        .hasMatch(clause);
    final paidNow = RegExp(r'(دفعت|سددت|سلمت)').hasMatch(clause);
    final hasDueDate = RegExp(
            r'(بكرة|بكره|بعد|الشهر|شهر|آخر|اخر|أول|اول|يوم|النهاردة|النهارده|الجمعة|الجمعه|الخميس|السبت|الأحد|الاحد|الاتنين|التلات|الأربع|الاربع)')
        .hasMatch(clause);
    if (isDueThing && !paidNow && (hasDueDate || contextDay != null)) {
      final t = hasDueDate
          ? _resolveClauseDateTime(clause, now, prayerTimes)
          : _ClauseTime(contextDay!, true);
      final title = _cleanClauseNote(clause);
      commitments.add(ParsedCommitmentItem(
        title: title.isEmpty ? 'التزام' : title,
        type: 'installment',
        monthlyAmount: amount,
        totalMonths: 1,
        dueDay: t.at.day,
      ));
      return;
    }

    // 1. Repayments: "أحمد رجعلي 300 جنيه" or "سددت لمحمد 200"
    if (clause.contains('رجعلي') ||
        clause.contains('رجع لي') ||
        clause.contains('سددلي') ||
        clause.contains('سدد لي') ||
        clause.contains('ردلي')) {
      final name = _extractPersonBeforeOrAfter(
          clause, ['رجعلي', 'رجع لي', 'سددلي', 'سدد لي', 'ردلي']);
      debts.add(ParsedDebtItem(
        personName: name,
        direction: 'repayment_received',
        amount: amount,
        note: _cleanClauseNote(clause),
      ));
      return;
    }

    if (clause.contains('سددت') || clause.contains('رديت')) {
      final name = _extractPersonName(
          clause, ['سددت لـ', 'سددت ل', 'رديت لـ', 'رديت ل', 'لـ', 'ل']);
      debts.add(ParsedDebtItem(
        personName: name,
        direction: 'repayment_paid',
        amount: amount,
        note: _cleanClauseNote(clause),
      ));
      return;
    }

    // 2. Borrowed from them: "عليا 500 لمحمد", "محمد ليه 500", "استلفت 500 من كريم", "سلفني"
    final nameBeforeLeehMatch =
        RegExp(r'([A-Za-z0-9\u0621-\u064A]+)\s+(?:ليه|leeh)\s+(\d+(?:\.\d+)?)')
            .firstMatch(clause);
    final debtOweNameFirstMatch = RegExp(
            r'(?:عليا|3leya|3alaya)\s+(?:لـ|ل|le)\s*([A-Za-z0-9\u0621-\u064A]+)\s+(\d+(?:\.\d+)?)')
        .firstMatch(clause);

    if (nameBeforeLeehMatch != null) {
      var rawName = nameBeforeLeehMatch.group(1)!;
      if (rawName.startsWith('و') && rawName.length > 2)
        rawName = rawName.substring(1);
      final name =
          (rawName == 'عليا' || rawName == '3alaya' || rawName == '3leya')
              ? 'معارف'
              : rawName;
      debts.add(ParsedDebtItem(
        personName: name,
        direction: 'borrowed_from_them',
        amount: amount,
        note: _cleanClauseNote(clause),
      ));
      return;
    }

    if (debtOweNameFirstMatch != null) {
      var rawName = debtOweNameFirstMatch.group(1)!;
      if (rawName.startsWith('و') && rawName.length > 2)
        rawName = rawName.substring(1);
      debts.add(ParsedDebtItem(
        personName: rawName,
        direction: 'borrowed_from_them',
        amount: amount,
        note: _cleanClauseNote(clause),
      ));
      return;
    }

    if (clause.contains('عليا') ||
        clause.contains('استلفت') ||
        clause.contains('سلفني') ||
        clause.contains('3leya') ||
        clause.contains('3alaya') ||
        clause.contains('3ali leeh')) {
      final name = _extractPersonName(clause, [
        'من',
        'لمصطفى',
        'لمحمد',
        'لأحمد',
        'لعلي',
        'عليا لـ',
        'عليا ل',
        '3ali leeh',
        '3leya le',
        'لـ',
        'ل',
        'le'
      ]);
      debts.add(ParsedDebtItem(
        personName: name,
        direction: 'borrowed_from_them',
        amount: amount,
        note: _cleanClauseNote(clause),
      ));
      return;
    }

    // 3. Lent to them: "سلفت كريم 500", "ليا عنده 500"
    if (clause.contains('ليا عند') ||
        clause.contains('سلفته') ||
        clause.contains('سلفت')) {
      final name = _extractPersonName(
          clause, ['ليا عند', 'سلفته ل', 'سلفته', 'سلفت', 'عند']);
      debts.add(ParsedDebtItem(
        personName: name,
        direction: 'lent_to_them',
        amount: amount,
        note: _cleanClauseNote(clause),
      ));
      return;
    }

    // 4. Income vs Expense Transactions
    // e.g. "500 جنيه من كريم", "قبضت 2000", "جالي 500 من أحمد" -> Income
    final hasFromPerson = RegExp(r'(?:^|\s)من\s+([A-Za-z\u0621-\u064A]{2,25})')
        .firstMatch(clause);
    final isExplicitExpense = clause.contains('صرفت') ||
        clause.contains('دفعت') ||
        clause.contains('اشتريت') ||
        clause.contains('جمعية') ||
        clause.contains('جمعيه') ||
        clause.contains('إيجار') ||
        clause.contains('ايجار') ||
        clause.contains('قسط') ||
        clause.contains('فاتورة') ||
        clause.contains('فاتوره') ||
        clause.contains('sarft');

    // "أديت/سلفت" = فلوس خرجت من إيده لحد، "خدت من/استلفت من" = فلوس دخلت
    // وعليها دين. الاتنين ديون مش مصروف ولا إيراد.
    final lendsTo = RegExp(r'(?:أديت|اديت|سلفت|سلفته)\s').hasMatch(clause);
    final borrowsFrom = RegExp(r'(?:خدت|أخدت|اخدت|استلفت)\s+(?:من\s+)?')
            .hasMatch(clause) &&
        (clause.contains('من ') ||
            clause.contains('استلفت') ||
            // "وخدت منها 300": ضمير على آخر شخص اتكلم عنه.
            RegExp(r'خدت\s+من(?:ها|ه|هم|هما)').hasMatch(clause));
    if (lendsTo) {
      final name = _extractPersonName(clause, ['أديت', 'اديت', 'سلفت', 'لـ', 'ل']);
      debts.add(ParsedDebtItem(
        personName: name,
        direction: 'lent_to_them',
        amount: amount,
        note: _cleanClauseNote(clause),
      ));
      return;
    }
    if (borrowsFrom) {
      final name = _extractPersonName(clause, ['من', 'استلفت من', 'استلفت']);
      debts.add(ParsedDebtItem(
        personName: name,
        direction: 'borrowed_from_them',
        amount: amount,
        note: _cleanClauseNote(clause),
      ));
      return;
    }

    final isExplicitIncome = clause.contains('قبضت') ||
        clause.contains('رجعت') ||
        clause.contains('رجعلي') ||
        clause.contains('رجعلى') ||
        clause.contains('استرجعت') ||
        clause.contains('دخل') ||
        clause.contains('دخلت') ||
        clause.contains('وارد') ||
        clause.contains('إيراد') ||
        clause.contains('ايراد') ||
        clause.contains('جالي') ||
        clause.contains('جايلي') ||
        clause.contains('جاتلي') ||
        clause.contains('جاتلى') ||
        clause.contains('كسبت') ||
        clause.contains('اتحولي') ||
        clause.contains('بعتلي') ||
        clause.contains('خدت') ||
        clause.contains('أخدت') ||
        clause.contains('اخدت') ||
        clause.contains('reba7t') ||
        (hasFromPerson != null && !isExplicitExpense);

    if (isExplicitIncome) {
      final fromName = hasFromPerson?.group(1)?.trim();
      final note = fromName != null && fromName.isNotEmpty
          ? 'من $fromName'
          : _cleanClauseNote(clause);
      txs.add(ParsedTransactionItem(
        type: 'income',
        amount: amount,
        currency: _extractCurrency(clause),
        category: fromName != null ? 'تحصيل وإيرادات' : 'إيراد',
        note: note,
      ).withDayFromText(clause, now: now));
      return;
    }

    // Default to Expense Transaction with clean category & short note
    final category = _detectTransactionCategory(clause);
    txs.add(ParsedTransactionItem(
      type: 'expense',
      amount: amount,
      currency: _extractCurrency(clause),
      category: category,
      note: _cleanClauseNote(clause),
    ).withDayFromText(clause, now: now));
  }

  double _extractClauseAmount(String clause) {
    final currMatch = RegExp(
            r'(?:^|\s)(\d+(?:\.\d+)?)\s*(?:جنيه|جنية|geneh|egp|ج\.م|pound)',
            caseSensitive: false)
        .firstMatch(clause);
    if (currMatch != null) {
      return double.tryParse(currMatch.group(1) ?? '0') ?? 0.0;
    }
    // الساعة ويوم الشهر والتاريخ مش فلوس: بنشيلهم قبل ما نلمس أي رقم.
    final withoutClock = clause
        .replaceAll(
          RegExp(r'(?:الساع[ةه]|ساع[ةه]|el\s*sa3a|sa3a)\s*\d{1,2}(?:[:.]\d{2})?',
              caseSensitive: false),
          '',
        )
        .replaceAll(RegExp(r'(?<![\d.])\d{1,2}\s*[:.]\s*\d{2}(?![\d.])'), '')
        .replaceAll(
          RegExp(r'(?:يوم|في يوم|تاريخ)\s*\d{1,2}(?:\s*[/-]\s*\d{1,2}(?:\s*[/-]\s*\d{2,4})?)?'),
          '',
        )
        .replaceAll(
          RegExp(
              r'(?<![\d.])\d{1,2}\s*(?:الصبح|العصر|بالليل|باليل|بليل|الليل|الضهر|الظهر|بعد الضهر|بعد الظهر|الفجر|المغرب|العشا|العشاء|مساء|صباحا|صباحاً)'),
          '',
        )
        .replaceAll(RegExp(r'(?<![\d.])\d{1,2}\s*(?:ونص|ونصف|وربع)(?![\d.])'), '');
    final bareMatch =
        RegExp(r'(?:^|\s)(\d+(?:\.\d+)?)(?=\s|$)').firstMatch(withoutClock);
    if (bareMatch != null) {
      return double.tryParse(bareMatch.group(1) ?? '0') ?? 0.0;
    }
    return 0.0;
  }

  String _detectTransactionCategory(String clause) {
    if (clause.contains('جمعية') ||
        clause.contains('جمعيه') ||
        clause.contains('قسط') ||
        clause.contains('إيجار') ||
        clause.contains('ايجار')) {
      return 'التزامات وجمعية';
    }
    if (clause.contains('مواصلات') ||
        clause.contains('اوبر') ||
        clause.contains('أوبر') ||
        clause.contains('تاكسي') ||
        clause.contains('بنزين') ||
        clause.contains('مترو')) {
      return 'مواصلات';
    }
    if (clause.contains('اكل') ||
        clause.contains('أكل') ||
        clause.contains('غدا') ||
        clause.contains('فطار') ||
        clause.contains('عشا') ||
        clause.contains('مطعم') ||
        clause.contains('قهوة')) {
      return 'طعام وشراب';
    }
    if (clause.contains('دكتور') ||
        clause.contains('صيدلية') ||
        clause.contains('صيدليه') ||
        clause.contains('دوا') ||
        clause.contains('علاج') ||
        clause.contains('كشف')) {
      return 'صحة وعلاج';
    }
    if (clause.contains('درس') ||
        clause.contains('ملزمة') ||
        clause.contains('ملزمه') ||
        clause.contains('كتاب') ||
        clause.contains('كورس') ||
        clause.contains('مكتبة')) {
      return 'دراسة وتعليم';
    }
    if (clause.contains('فاتورة') ||
        clause.contains('فاتوره') ||
        clause.contains('شحن') ||
        clause.contains('نت') ||
        clause.contains('باقة') ||
        clause.contains('كهرباء')) {
      return 'فواتير واتصالات';
    }
    return 'مصروفات عامة';
  }

  /// عنوان التذكير من كلامه نفسه: "فكرني أدفع الكهربا" -> "أدفع الكهربا".
  String _reminderTitle(String clause) {
    final m = RegExp(
            r'(?:فكرني|فكّرني|ذكرني|ذكّرني|افتكرني)\s*(?:إن|ان|بـ)?\s*(.{2,40})')
        .firstMatch(clause);
    var body = (m?.group(1) ?? '').trim();
    body = body
        .replaceAll(
            RegExp(
                r'(?:بكرة|بكره|النهارده|النهاردة|الساع[ةه]\s*\d{1,2}(?:[:.]\d{2})?|\d{1,2}\s*[:.]\s*\d{2}|بعد\s+(?:نص|ربع|ساعتين|ساعه|ساعة|\d{1,2})\s*(?:ساعتين|ساعه|ساعة|ساعات|دقيقه|دقيقة|دقايق|دقائق)?|\d{1,2}\s*(?:الصبح|العصر|بالليل|بليل|الظهر|بعد الضهر))'),
            '')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
    // الحشو في أول العنوان: "فكرني... آه فكرني أدفع الكهربا" -> "أدفع الكهربا".
    body = body
        .replaceAll(
            RegExp(
                r'^(?:[.\u2026،,\s]+|آه\s+|أه\s+|يعني\s+|بص\s+|بقولك\s+(?:إيه|ايه)?\s*|يا\s+سيدي\s+|طيب\s+|خلاص\s+|المهم\s+)+'),
            '')
        .replaceAll(RegExp(r'^(?:فكرني|فكّرني|ذكرني|ذكّرني)\s*'), '')
        .trim();
    if (body.isEmpty) return 'تذكير';
    return body.length > 40 ? body.substring(0, 40) : body;
  }

  /// عملة الجملة زي ما قالها. الافتراضي جنيه، بس "دولار" مش جنيه.
  String _extractCurrency(String clause) {
    if (RegExp(r'دولار|dollar|usd', caseSensitive: false).hasMatch(clause)) {
      return 'USD';
    }
    if (RegExp(r'ريال|riyal|sar', caseSensitive: false).hasMatch(clause)) {
      return 'SAR';
    }
    if (RegExp(r'يورو|euro|eur', caseSensitive: false).hasMatch(clause)) {
      return 'EUR';
    }
    if (RegExp(r'درهم|aed', caseSensitive: false).hasMatch(clause)) {
      return 'AED';
    }
    return 'EGP';
  }

  /// الملاحظة اللي بتتحفظ: من غير الكلمة اللي المحادثة كتبتها (سجل مصروف…)،
  /// ومن غير المبلغ والعملة. \b مش بيتعامل مع العربي، فبنستخدم حدود أرقام.
  String _cleanClauseNote(String clause) {
    if (clause.contains('جمعية') || clause.contains('جمعيه'))
      return 'دفع جمعية';
    var clean = clause
        .replaceFirst(
            RegExp(r'^(?:سجل|سجّل|ضيف|أضف|اضف)\s+(?:مصروف|دخل|موعد|ميعاد)\s*'),
            '')
        .replaceAll(
            RegExp(
                r'(?<![\d.])[\d]+(?:[.,][\d]+)?\s*(?:جنيه|جنية|geneh|egp|ج\.م|دولار|ريال|يورو|درهم)?',
                caseSensitive: false),
            '')
        .replaceAll(RegExp(r'^(?:هو|و|صرفت|دفعت|اشتريت|على|في|سجل|سجّل)\s+'), '')
        .replaceAll(RegExp(r'(?:الساع[ةه]|ساع[ةه])'), ' ')
        .replaceAll(RegExp(r'\s+'), ' ')
        .replaceAll(RegExp(r'^[بـ\s]+|[بـ\s]+$'), '')
        .trim();
    if (clean.isEmpty) return clause;
    return clean;
  }

  String _extractPersonBeforeOrAfter(String text, List<String> verbs) {
    for (final v in verbs) {
      if (text.contains(v)) {
        final parts = text.split(v);
        final beforeWords = parts[0]
            .trim()
            .split(RegExp(r'\s+'))
            .where((w) => w.isNotEmpty && !RegExp(r'^\d').hasMatch(w))
            .toList();
        if (beforeWords.isNotEmpty) {
          return beforeWords.last;
        }
      }
    }
    return _extractPersonName(text, ['من', 'لـ', 'ل', ...verbs]);
  }

  String _extractPersonName(String text, List<String> triggers) {
    // 1. Check explicit "من كريم"
    final fromMatch =
        RegExp(r'(?:^|\s)من\s+([A-Za-z\u0621-\u064A]{2,25})').firstMatch(text);
    if (fromMatch != null) {
      final candidate = fromMatch.group(1)!.trim();
      if (candidate.isNotEmpty && candidate != 'فلان') return candidate;
    }

    // 2. Check explicit "لمحمد", "لأحمد", "لـ مصطفى", "le ahmed" at word boundary
    final prepMatch =
        RegExp(r'(?:^|\s)(?:لـ|ل|le\s+)\s*([A-Za-z\u0621-\u064A]{2,25})')
            .firstMatch(text);
    if (prepMatch != null) {
      var candidate = prepMatch.group(1)!.trim();
      const stopWords = {
        'فلان',
        'الدروس',
        'الشغل',
        'البيت',
        'جمعية',
        'جمعيه',
        'جنيه',
        'جنية',
        'geneh'
      };
      if (!stopWords.contains(candidate)) {
        if (candidate.startsWith('و') && candidate.length > 2)
          candidate = candidate.substring(1);
        if (candidate.startsWith('ل') && candidate.length > 2)
          candidate = candidate.substring(1);
        if (candidate.isNotEmpty) return candidate;
      }
    }

    // 3. Check triggers
    for (final t in triggers) {
      if (text.contains(t)) {
        final parts = text.split(t);
        if (parts.length > 1) {
          final words = parts[1].trim().split(RegExp(r'\s+'));
          if (words.isNotEmpty &&
              words.first.isNotEmpty &&
              !words.first.contains(RegExp(r'\d'))) {
            var name = words.first;
            if (name.startsWith('و') && name.length > 2) {
              name = name.substring(1);
            }
            if (name.startsWith('ل') && name.length > 2) {
              name = name.substring(1);
            }
            if (name.isNotEmpty && name != 'فلان') return name;
          }
        }
      }
    }
    return 'معارف';
  }
}

class _LocalOnly implements Exception {
  const _LocalOnly();
}

/// وقت محسوب من جملة المستخدم: القيمة، وهل هي فعلاً من كلامه.
class _ClauseTime {
  final DateTime at;

  /// true = المستخدم قال الوقت (ساعة، أو وقت صلاة). false = مفيش وقت في
  /// كلامه وده مجرد مكان فاضي لحد ما يختار.
  final bool fromUser;

  /// true = الوقت مقروء بس فيه تخمين: "12" من غير ص/م، أو ساعة من 1 لـ 11
  /// من غير "الصبح". الشاشة بتعرضه وتتأكد منه بدل ما تمشي عليه كأنه مؤكد.
  final bool guess;

  const _ClauseTime(this.at, this.fromUser, {this.guess = false});
}
