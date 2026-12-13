import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';
import '../../../database/app_database.dart';
import '../../../core/utils/app_clock.dart';
import '../../../core/utils/iso_time.dart';
import '../../../core/utils/relative_day.dart';

const _uuid = Uuid();

class ParsedEventItem {
  final String id;
  final String title;
  final String category; // 'appointment', 'class_lesson', 'study_session', 'career_skill', 'general'
  final String? subjectName;
  final String? instructorOrPlace;
  final DateTime startTime;
  final int durationMinutes;
  final String reminderType; // 'notification', 'voice_call'

  /// تذكيرات زيادة على الميعاد، بالدقايق قبل معاده. "فكرني قبلها بأسبوع"
  /// بيضيف 10080 هنا، ومش بيشيل التذكير الأصلي.
  final List<int> reminderOffsetsMinutes;

  /// قاعدة التكرار اللي طلعت من كلامه: daily / weekly / monthly / weekday name.
  final String? recurrenceRule;

  /// الجملة قالت "الساعة" بس الرقم اللي بعدها مش مقروء. الوقت اللي في
  /// [startTime] مجرد مكان فاضي، ولازم المستخدم يختار الوقت في شاشة
  /// المراجعة قبل الحفظ. وقت غلط أوحش من وقت ناقص.
  final bool timeNeedsConfirm;

  /// true = المستخدم مقلش مدة، فالشاشة بتقول "مش محددة" وتطلبها منه.
  final bool durationNeedsConfirm;

  ParsedEventItem({
    String? id,
    required this.title,
    required this.category,
    this.subjectName,
    this.instructorOrPlace,
    required this.startTime,
    this.durationMinutes = 60,
    this.reminderType = 'voice_call',
    this.reminderOffsetsMinutes = const [],
    this.recurrenceRule,
    this.timeNeedsConfirm = false,
    this.durationNeedsConfirm = false,
  }) : id = id ?? _uuid.v4();

  DateTime get endTime => startTime.add(Duration(minutes: durationMinutes > 0 ? durationMinutes : 60));

  factory ParsedEventItem.fromJson(Map<String, dynamic> json) {
    // الوقت بيرجع من الموديل بـ "+02:00" أو "Z"؛ لازم يرجع لساعة الجهاز
    // قبل أي عرض، وإلا الشاشة بتطبع ساعة UTC (12:05 بقت 10:05).
    // مفيش وقت في رد الموديل: بنحط مكان فاضي (اللحظة الحالية) ونعلّم إن
    // الوقت لازم يتأكد في شاشة المراجعة. مفيش "النهاردة + ساعة" بالسكوت.
    final rawStart = parseIsoLocal(json['start_time']);
    final parsedStart = rawStart ?? AppClock.now();

    // مدة مش موجودة = المستخدم مقلش مدة. مفيش 60 افتراضية.
    final rawDuration = json['duration_minutes'];
    final duration =
        (rawDuration is num && rawDuration.toInt() > 0) ? rawDuration.toInt() : 0;

    final category = json['category']?.toString() ?? 'general';
    final reminderType = json['reminder_type']?.toString() ??
        (['class_lesson', 'appointment', 'study_session', 'career_skill'].contains(category)
            ? 'voice_call'
            : 'notification');

    return ParsedEventItem(
      title: json['title']?.toString() ?? 'حدث جديد',
      category: category,
      subjectName: json['subject_name']?.toString(),
      instructorOrPlace: json['instructor_or_place']?.toString(),
      startTime: parsedStart,
      durationMinutes: duration,
      durationNeedsConfirm: duration <= 0,
      timeNeedsConfirm: json['time_needs_confirm'] == true || rawStart == null,
      reminderType: reminderType,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'category': category,
        'subject_name': subjectName,
        'instructor_or_place': instructorOrPlace,
        'start_time': startTime.toIso8601String(),
        'duration_minutes': durationMinutes,
        'duration_needs_confirm': durationNeedsConfirm,
        'reminder_type': reminderType,
        'time_needs_confirm': timeNeedsConfirm,
      };

  EventsTableCompanion toCompanion({String? userId}) {
    return EventsTableCompanion.insert(
      id: id,
      userId: Value(userId),
      title: title,
      category: category,
      subjectName: Value(subjectName),
      instructorOrPlace: Value(instructorOrPlace),
      startTime: startTime,
      endTime: endTime,
      isRecurring: const Value(false),
      reminderMinutesBefore: const Value(30),
      reminderType: Value(reminderType),
      isCompleted: const Value(false),
      updatedAt: Value(DateTime.now()),
    );
  }

  ParsedEventItem copyWith({
    String? title,
    String? category,
    String? subjectName,
    String? instructorOrPlace,
    DateTime? startTime,
    int? durationMinutes,
    String? reminderType,
    bool? timeNeedsConfirm,
    bool? durationNeedsConfirm,
    List<int>? reminderOffsetsMinutes,
    String? recurrenceRule,
  }) {
    return ParsedEventItem(
      id: id,
      title: title ?? this.title,
      category: category ?? this.category,
      subjectName: subjectName ?? this.subjectName,
      instructorOrPlace: instructorOrPlace ?? this.instructorOrPlace,
      startTime: startTime ?? this.startTime,
      durationMinutes: durationMinutes ?? this.durationMinutes,
      reminderType: reminderType ?? this.reminderType,
      timeNeedsConfirm: timeNeedsConfirm ?? this.timeNeedsConfirm,
      durationNeedsConfirm: durationNeedsConfirm ?? this.durationNeedsConfirm,
      reminderOffsetsMinutes:
          reminderOffsetsMinutes ?? this.reminderOffsetsMinutes,
      recurrenceRule: recurrenceRule ?? this.recurrenceRule,
    );
  }
}

class ParsedTransactionItem {
  final String id;
  final String type; // 'income', 'expense'
  final double amount;
  final String currency;
  final String category;
  final String note;
  final DateTime transactionDate;

  /// اليوم مش معروف: الجملة قالت حاجة زي "الشهر اللي فات"، أو رد الموديل
  /// مجاش فيه تاريخ. بنسأل بدل ما نحسب النهاردة بالسكوت.
  final bool dateNeedsConfirm;

  /// المبلغ مش معروف: رد الموديل مجاش فيه رقم، أو جا صفر. صفر مخترع أوحش
  /// من رقم ناقص، وبنسأل بدل ما نحفظ معاملة بمبلغ محدش قاله.
  final bool amountNeedsConfirm;

  ParsedTransactionItem({
    String? id,
    required this.type,
    required this.amount,
    this.currency = 'EGP',
    required this.category,
    required this.note,
    DateTime? transactionDate,
    this.dateNeedsConfirm = false,
    this.amountNeedsConfirm = false,
  })  : id = id ?? _uuid.v4(),
        transactionDate = transactionDate ?? AppClock.now();

  factory ParsedTransactionItem.fromJson(Map<String, dynamic> json, {DateTime? now}) {
    final txDate = parseIsoLocal(json['transaction_date']);
    final rawAmount = json['amount'];
    final amount = (rawAmount is num) ? rawAmount.toDouble() : 0.0;

    return ParsedTransactionItem(
      type: json['type']?.toString().toLowerCase() == 'income' ? 'income' : 'expense',
      amount: amount,
      currency: json['currency']?.toString() ?? 'EGP',
      category: json['category']?.toString() ?? 'عام',
      note: json['note']?.toString() ?? '',
      transactionDate: txDate ?? now,
      // مفيش تاريخ في الرد = مش عارفين اليوم، وهنسأل.
      dateNeedsConfirm: json['date_needs_confirm'] == true || txDate == null,
      amountNeedsConfirm:
          json['amount_needs_confirm'] == true || !(rawAmount is num) || amount <= 0,
    );
  }

  /// تاريخ الفلوس من كلام المستخدم: "صرفت ٢٠٠ امبارح" يتسجل يوم امبارح حتى
  /// لو الموديل رجّع النهاردة. ولو الكلام فيه يوم مش واضح، بنعلّم إنه يسأل.
  ParsedTransactionItem withDayFromText(String text, {DateTime? now}) {
    final ref = now ?? AppClock.now();
    final day = resolveRelativeDay(text, now: ref);
    if (day != null) {
      return copyWith(transactionDate: day, dateNeedsConfirm: false);
    }
    if (dateNeedsConfirm) return this;
    return copyWith(dateNeedsConfirm: hasUnresolvedDayExpression(text));
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'type': type,
        'amount': amount,
        'currency': currency,
        'category': category,
        'note': note,
        'transaction_date': transactionDate.toIso8601String(),
        'date_needs_confirm': dateNeedsConfirm,
        'amount_needs_confirm': amountNeedsConfirm,
      };

  TransactionsTableCompanion toCompanion({String? userId}) {
    return TransactionsTableCompanion.insert(
      id: id,
      userId: Value(userId),
      type: type,
      amount: amount,
      currency: Value(currency),
      category: category,
      note: Value(note),
      transactionDate: Value(transactionDate),
      updatedAt: Value(DateTime.now()),
    );
  }

  ParsedTransactionItem copyWith({
    String? type,
    double? amount,
    String? currency,
    String? category,
    String? note,
    DateTime? transactionDate,
    bool? dateNeedsConfirm,
    bool? amountNeedsConfirm,
  }) {
    return ParsedTransactionItem(
      id: id,
      type: type ?? this.type,
      amount: amount ?? this.amount,
      currency: currency ?? this.currency,
      category: category ?? this.category,
      note: note ?? this.note,
      transactionDate: transactionDate ?? this.transactionDate,
      dateNeedsConfirm: dateNeedsConfirm ?? this.dateNeedsConfirm,
      amountNeedsConfirm: amountNeedsConfirm ?? this.amountNeedsConfirm,
    );
  }
}

class ParsedCommitmentItem {
  final String id;
  final String title;
  final String type; // 'gameya', 'installment', 'fixed_bill'
  final double monthlyAmount;
  final int totalMonths;
  final int dueDay;

  /// إجمالي الحاجة اللي اتقسمت (مثلاً تمن التليفون). صفر يعني مش معروف.
  final double totalAmount;

  /// عدد الشهور مش معروف: بنسأل "على كام شهر؟" بدل ما نفترض 12.
  final bool needsMonths;

  ParsedCommitmentItem({
    String? id,
    required this.title,
    this.type = 'gameya',
    required this.monthlyAmount,
    required this.totalMonths,
    required this.dueDay,
    this.totalAmount = 0,
    this.needsMonths = false,
  }) : id = id ?? _uuid.v4();

  /// بعد ما نعرف عدد الشهور: القسط = الإجمالي ÷ الشهور، مقرّب لقرشين.
  ParsedCommitmentItem withMonths(int months) {
    final n = months < 1 ? 1 : months;
    final monthly = totalAmount > 0
        ? (totalAmount / n * 100).round() / 100
        : monthlyAmount;
    return ParsedCommitmentItem(
      id: id,
      title: title,
      type: type,
      monthlyAmount: monthly,
      totalMonths: n,
      dueDay: dueDay,
      totalAmount: totalAmount,
      needsMonths: false,
    );
  }
}

class ParsedProjectItem {
  final String id;
  final String client;
  final String title;
  final DateTime startDate;
  final DateTime dueDate;
  final double totalAmount; // 0 = unknown
  final double receivedAmount;

  ParsedProjectItem({
    String? id,
    required this.client,
    required this.title,
    required this.startDate,
    required this.dueDate,
    this.totalAmount = 0,
    this.receivedAmount = 0,
  }) : id = id ?? _uuid.v4();
}

class ParsedDebtItem {
  final String id;
  final String personName;
  final String direction; // 'lent_to_them', 'borrowed_from_them', 'repayment_received', 'repayment_paid'
  final double amount;
  final DateTime? dueDate;
  final String? note;
  /// الوضع اللي حصلت فيه العملية ("قاعدين على القهوة"). السيرفر بيرجّعها في
  /// situation_mark، ولو ما رجّعهاش بنفصلها من الجملة نفسها في الشيت.
  final String? situationMark;

  ParsedDebtItem({
    String? id,
    required this.personName,
    required this.direction,
    required this.amount,
    this.dueDate,
    this.note,
    this.situationMark,
  }) : id = id ?? _uuid.v4();

  factory ParsedDebtItem.fromJson(Map<String, dynamic> json) {
    DateTime? parsedDue;
    if (json['due_date'] != null && json['due_date'].toString().isNotEmpty) {
      try {
        parsedDue = parseIsoLocal(json['due_date']);
      } catch (_) {}
    }

    final rawDir = json['direction']?.toString().toLowerCase() ?? 'lent_to_them';
    String validDir = 'lent_to_them';
    if (rawDir.contains('borrow')) {
      validDir = 'borrowed_from_them';
    } else if (rawDir.contains('repayment_rec') || rawDir.contains('received')) {
      validDir = 'repayment_received';
    } else if (rawDir.contains('repayment_paid') || rawDir.contains('paid')) {
      validDir = 'repayment_paid';
    }

    return ParsedDebtItem(
      personName: json['person_name']?.toString() ?? 'شخص غير محدد',
      direction: validDir,
      amount: (json['amount'] is num) ? (json['amount'] as num).toDouble() : 0.0,
      dueDate: parsedDue,
      note: json['note']?.toString(),
      situationMark: json['situation_mark']?.toString(),
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'person_name': personName,
        'direction': direction,
        'amount': amount,
        'due_date': dueDate?.toIso8601String(),
        'note': note,
        'situation_mark': situationMark,
      };

  ParsedDebtItem copyWith({
    String? personName,
    String? direction,
    double? amount,
    DateTime? dueDate,
    String? note,
  }) {
    return ParsedDebtItem(
      id: id,
      personName: personName ?? this.personName,
      direction: direction ?? this.direction,
      amount: amount ?? this.amount,
      dueDate: dueDate ?? this.dueDate,
      note: note ?? this.note,
    );
  }
}

class ParsedSkillPlanRequest {
  final String skillTitle;
  final int dailyMinutes;
  final String currentLevel;
  final String? preferredAnchor;

  ParsedSkillPlanRequest({
    required this.skillTitle,
    this.dailyMinutes = 60,
    this.currentLevel = 'beginner',
    this.preferredAnchor,
  });

  factory ParsedSkillPlanRequest.fromJson(Map<String, dynamic> json) {
    return ParsedSkillPlanRequest(
      skillTitle: json['skill_title']?.toString() ?? 'مهارة جديدة',
      dailyMinutes: (json['daily_minutes'] is num) ? (json['daily_minutes'] as num).toInt() : 60,
      currentLevel: json['current_level']?.toString() ?? 'beginner',
      preferredAnchor: json['preferred_anchor']?.toString(),
    );
  }

  Map<String, dynamic> toJson() => {
        'skill_title': skillTitle,
        'daily_minutes': dailyMinutes,
        'current_level': currentLevel,
        'preferred_anchor': preferredAnchor,
      };
}

class ParsedCommandResponse {
  final String transcribedText;
  final String intentType; // 'general_command', 'skill_plan_request', or 'query_summary'
  final String? queryScope; // 'today', 'this_week', 'debts', 'budget', 'skills', 'general'
  final String? replyMessage;

  /// لما نفس الحاجة تتقال مرتين في نفس الكلام: بنسجلها مرة واحدة وبنقول إيه
  /// اللي اتدمج، عشان لو دفع مرتين فعلاً يقول ونسجلها.
  final String? mergeNote;

  /// "الغيه" / "الغي ميعاد الدكتور": اسم الميعاد اللي بيتلغي. الشاشة هي اللي
  /// بتلاقيه في التقويم وتلغيه، والتحليل مش بينشئ حاجة مكانه.
  final String? cancelTitle;

  final ParsedSkillPlanRequest? skillPlanRequest;
  final List<ParsedEventItem> events;
  final List<ParsedTransactionItem> transactions;
  final List<ParsedDebtItem> debts;
  final List<ParsedCommitmentItem> commitments;
  final List<ParsedProjectItem> projects;

  ParsedCommandResponse({
    required this.transcribedText,
    this.intentType = 'general_command',
    this.queryScope,
    this.replyMessage,
    this.mergeNote,
    this.cancelTitle,
    this.skillPlanRequest,
    this.events = const [],
    this.transactions = const [],
    this.debts = const [],
    this.commitments = const [],
    this.projects = const [],
  });

  bool get isQuerySummary => intentType == 'query_summary';

  bool get hasReply => replyMessage != null && replyMessage!.trim().isNotEmpty;

  bool get hasAnyItems =>
      events.isNotEmpty ||
      transactions.isNotEmpty ||
      debts.isNotEmpty ||
      commitments.isNotEmpty ||
      projects.isNotEmpty ||
      skillPlanRequest != null;

  int get totalItemsCount =>
      events.length + transactions.length + debts.length + commitments.length + projects.length + (skillPlanRequest != null ? 1 : 0);

  ParsedCommandResponse copyWith({
    String? transcribedText,
    String? intentType,
    String? queryScope,
    String? replyMessage,
    String? mergeNote,
    String? cancelTitle,
    ParsedSkillPlanRequest? skillPlanRequest,
    List<ParsedEventItem>? events,
    List<ParsedTransactionItem>? transactions,
    List<ParsedDebtItem>? debts,
    List<ParsedCommitmentItem>? commitments,
    List<ParsedProjectItem>? projects,
  }) {
    return ParsedCommandResponse(
      transcribedText: transcribedText ?? this.transcribedText,
      intentType: intentType ?? this.intentType,
      queryScope: queryScope ?? this.queryScope,
      replyMessage: replyMessage ?? this.replyMessage,
      mergeNote: mergeNote ?? this.mergeNote,
      cancelTitle: cancelTitle ?? this.cancelTitle,
      skillPlanRequest: skillPlanRequest ?? this.skillPlanRequest,
      events: events ?? this.events,
      transactions: transactions ?? this.transactions,
      debts: debts ?? this.debts,
      commitments: commitments ?? this.commitments,
      projects: projects ?? this.projects,
    );
  }

  factory ParsedCommandResponse.fromJson(Map<String, dynamic> json, {DateTime? now}) {
    final ref = now ?? AppClock.now();
    final rawEvents = json['events'] as List<dynamic>? ?? [];
    final rawTx = json['transactions'] as List<dynamic>? ?? [];
    final rawDebts = json['debts'] as List<dynamic>? ?? [];

    final intentType = json['intent_type']?.toString() ??
        (json['skill_plan_request'] != null ? 'skill_plan_request' : 'general_command');
    ParsedSkillPlanRequest? skillPlan;
    if (json['skill_plan_request'] is Map) {
      skillPlan = ParsedSkillPlanRequest.fromJson(Map<String, dynamic>.from(json['skill_plan_request']));
    }

    final text = json['transcribed_text']?.toString() ?? '';
    // اللي المستخدم قاله هو اللي يتسجل، مش اللي الموديل فهمه عن اليوم.
    final transactions = rawTx
        .map((t) => ParsedTransactionItem.fromJson(Map<String, dynamic>.from(t), now: ref))
        .map((t) => t.withDayFromText(text, now: ref))
        .toList();

    return ParsedCommandResponse(
      transcribedText: text,
      intentType: intentType,
      queryScope: json['query_scope']?.toString(),
      replyMessage: json['reply_message']?.toString(),
      skillPlanRequest: skillPlan,
      events: rawEvents.map((e) => ParsedEventItem.fromJson(Map<String, dynamic>.from(e))).toList(),
      transactions: transactions,
      debts: rawDebts.map((d) => ParsedDebtItem.fromJson(Map<String, dynamic>.from(d))).toList(),
    );
  }

  Map<String, dynamic> toJson() => {
        'transcribed_text': transcribedText,
        'intent_type': intentType,
        if (queryScope != null) 'query_scope': queryScope,
        if (replyMessage != null) 'reply_message': replyMessage,
        'skill_plan_request': skillPlanRequest?.toJson(),
        'events': events.map((e) => e.toJson()).toList(),
        'transactions': transactions.map((t) => t.toJson()).toList(),
        'debts': debts.map((d) => d.toJson()).toList(),
      };
}
