import '../../../core/content/stage_vocabulary.dart';
import '../../../providers/fekra_provider.dart';
import '../../ai_router/services/smart_reminder_service.dart';
import '../../muslim/models/muslim_settings_model.dart';
import '../../muslim/services/prayer_time_service.dart';

/// سطر جوه الموجز. كل حاجة هنا محسوبة من داتا المستخدم، مفيش موديل بيكتب.
class BriefSection {
  final String title;
  final List<String> lines;

  const BriefSection(this.title, this.lines);

  bool get isEmpty => lines.isEmpty;
}

/// موجز فكرة: صورة الصبح في صفحة واحدة.
class DailyBrief {
  final DateTime forDate;
  final List<BriefSection> sections;

  /// الحاجة الواحدة اللي لازم تتعمل النهاردة، وسبب اختيارها.
  final String priority;
  final String priorityReason;

  /// لو الأولوية هي ميعاد، ده وقته. الويدجت بيستخدمه عشان ميكررش نفس
  /// الميعاد في سطر "أقرب ميعاد".
  final DateTime? priorityAt;

  const DailyBrief({
    required this.forDate,
    required this.sections,
    required this.priority,
    required this.priorityReason,
    this.priorityAt,
  });

  /// اللي بيتقرا بالصوت: نفس النص المكتوب من غير العناوين.
  String get spokenText {
    final parts = <String>[];
    // نفس السطر ممكن يبان في المواعيد والمذاكرة مع بعض؛ بنقوله مرة واحدة
    // في الصوت عشان الموجز يبقى دقيق وصغير.
    final seen = <String>{};
    for (final s in sections) {
      if (s.isEmpty) continue;
      final fresh = s.lines.where(seen.add).toList();
      if (fresh.isEmpty) continue;
      parts.add(fresh.join('، '));
    }
    if (priority.isNotEmpty) {
      parts.add('أهم حاجة النهاردة: $priority');
    }
    return parts.join('. ');
  }

  /// أول سطرين للإشعار، عشان الإشعار يبقى مفيد من غير ما يتفتح.
  String get notificationPreview {
    for (final s in sections) {
      if (!s.isEmpty) return s.lines.first;
    }
    return 'موجزك جاهز';
  }

  static String _hm(DateTime d) {
    final h = d.hour % 12 == 0 ? 12 : d.hour % 12;
    final m = d.minute.toString().padLeft(2, '0');
    return '$h:$m ${d.hour < 12 ? 'ص' : 'م'}';
  }

  static DailyBrief build({
    required FekraState state,
    required DateTime now,
    DailyPrayerTimes? prayers,
    MuslimSettings? muslimSettings,
    EducationStage stage = EducationStage.unknown,
  }) {
    final vocab = StageVocabulary.forStage(stage);
    final today = DateTime(now.year, now.month, now.day);
    bool sameDay(DateTime a) => a.year == today.year && a.month == today.month && a.day == today.day;

    // 1. المواعيد النهاردة، ولو فيه تعارض بنسميه بالاسم والوقت.
    final todayEvents = state.eventsOn(now).toList()
      ..sort((a, b) => a.startTime.compareTo(b.startTime));
    final appointmentLines = <String>[];
    for (final e in todayEvents) {
      final done = e.isCompleted ? ' (خلص)' : '';
      appointmentLines.add('${_hm(e.startTime)} · ${e.title}$done');
    }
    if (appointmentLines.isEmpty) appointmentLines.add('مفيش مواعيد مسجلة النهاردة');

    final conflictLines = <String>[];
    for (var i = 0; i < todayEvents.length; i++) {
      for (var j = i + 1; j < todayEvents.length; j++) {
        final a = todayEvents[i];
        final b = todayEvents[j];
        if (a.startTime.isBefore(b.endTime) && b.startTime.isBefore(a.endTime)) {
          conflictLines.add(
            '${a.title} ${_hm(a.startTime)} متعارض مع ${b.title} ${_hm(b.startTime)}',
          );
        }
      }
    }

    // 2. الفلوس: المتاح، نسبة الحد، وهل هيخلص قبل آخر الشهر.
    final budget = state.settings.monthlyBudgetLimit;
    final spent = state.totalExpenses;
    // المتاح زي ما بيتعرض: ممنوع رقم سالب في نص بيقرأه المستخدم.
    final available = state.availableForDisplay;
    final daysLeft = state.daysUntilNextSalary;
    final moneyLines = <String>[
      'فاضلك للصرف ${available.toStringAsFixed(0)} ${state.profile.currency}',
    ];
    if (budget > 0) {
      final usedPct = (spent / budget * 100).clamp(0, 999).round();
      moneyLines.add('صرفت ${spent.toStringAsFixed(0)} من حد ${budget.toStringAsFixed(0)}، يعني $usedPct% من الحد');
      if (daysLeft > 0) {
        final projected = spent + state.safeDailySpend * daysLeft;
        if (projected > budget) {
          moneyLines.add('بالمعدل ده الحد هيخلص قبل آخر الشهر، خد بالك من الصرف');
        } else {
          moneyLines.add('بالمعدل ده هتوصل لآخر الشهر تمام');
        }
      }
    }

    // 3. المذاكرة: اللي وراه النهاردة من منظم الطلاب.
    final studyKeys = <String>{
      vocab.sessions,
      'مذاكرة',
      'امتحان',
      'مراجعة',
      'سكشن',
      'محاضرة',
      'كورس',
    };
    final studyToday = todayEvents.where((e) {
      final t = e.title;
      return studyKeys.any((k) => t.contains(k));
    }).toList();
    // اللي بيبان في المواعيد مش بنكرره تحت المذاكرة.
    final studyLines = <String>[
      if (studyToday.isEmpty)
        'مفيش ${vocab.sessions} أو مذاكرة مسجلة النهاردة'
      else
        for (final e in studyToday)
          if (!appointmentLines.contains('${_hm(e.startTime)} · ${e.title}'))
            '${_hm(e.startTime)} · ${e.title}',
    ];

    if (studyLines.isEmpty && studyToday.isNotEmpty) {
      studyLines.add(
        'عندك ${studyToday.length} ${vocab.sessions} ومذاكرة النهاردة، أولها ${studyToday.first.title}',
      );
    }

    // 4. الصلوات.
    final prayerLines = <String>[];
    final settings = muslimSettings;
    if (settings != null && settings.isEnabled) {
      final times = prayers ?? PrayerTimeService.calculateToday(settings);
      prayerLines.addAll([
        'الفجر ${_hm(times.fajr)}',
        'الظهر ${_hm(times.dhuhr)}',
        'العصر ${_hm(times.asr)}',
        'المغرب ${_hm(times.maghrib)}',
        'العشا ${_hm(times.isha)}',
      ]);
    }

    // 5. الأولوية: أقرب ميعاد لسه مجاش، بعده خطر الفلوس، بعده المذاكرة.
    var priority = '';
    var reason = '';
    DateTime? priorityAt;
    final nextEvent = todayEvents.where((e) => !e.isCompleted && e.startTime.isAfter(now)).toList();
    if (nextEvent.isNotEmpty) {
      priority = '${nextEvent.first.title} الساعة ${_hm(nextEvent.first.startTime)}';
      reason = 'أقرب ميعاد لسه مجاش';
      priorityAt = nextEvent.first.startTime;
    } else if (budget > 0 && daysLeft > 0 && spent + state.safeDailySpend * daysLeft > budget) {
      priority = 'قلل صرف النهاردة وخليك في حدود ${state.safeDailySpend.toStringAsFixed(0)} ${state.profile.currency}';
      reason = 'الحد الشهري في خطر قبل آخر الشهر';
    } else if (studyToday.isNotEmpty) {
      priority = studyToday.first.title;
      reason = 'أقرب حاجة في ${vocab.sessions}';
    } else {
      priority = 'مفيش حاجة مستعجلة، يوم هادي';
      reason = 'مفيش مواعيد ولا خطر فلوس ولا مذاكرة وراك';
    }

    return DailyBrief(
      forDate: today,
      sections: [
        BriefSection('مواعيدك النهاردة', appointmentLines),
        if (conflictLines.isNotEmpty) BriefSection('تعارض في المواعيد', conflictLines),
        BriefSection('فلوسك', moneyLines),
        if (studyLines.isNotEmpty)
          BriefSection(vocab.sessions == 'حصص' ? 'حصصك ومذاكرتك' : 'مذاكرتك', studyLines),
        if (prayerLines.isNotEmpty) BriefSection('صلواتك', prayerLines),
      ],
      priority: priority,
      priorityReason: reason,
      priorityAt: priorityAt,
    );
  }
}

/// جدولة الموجز: نفس إشعارات فكرة، بنفس بدائل المنبه الدقيق.
class DailyBriefScheduler {
  static Future<void> apply({
    required bool enabled,
    required int hour,
    required int minute,
    required String preview,
  }) async {
    await SmartReminderService.scheduleDailyBrief(
      enabled: enabled,
      hour: hour,
      minute: minute,
      preview: preview,
    );
  }
}
