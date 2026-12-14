enum EventType { work, personal, skill, finance, medical, leisure }

enum TransactionType {
  expense,
  income,
  personLent,
  personBorrowed,
  goalDeposit
}

enum CommitmentType { installment, fixedBill, gameya }

/// مصدر الميعاد: المستخدم عمله بنفسه، ولا وقت شغل، ولا صلاة.
/// الحاجات الثابتة بتتعرض في الأجندة بس، مابتتحفظش ومابتتعدلش.
enum EventSource {
  user,

  /// وقت الشغل: بيتولد من البروفايل، مش ميعاد بيتحفظ.
  workHours,

  /// الصلوات: بتتولد من مواقيت اليوم.
  prayer,

  /// الأكل: بيتولد من خطة الأكل لليوم، والاستثناءات بس هي اللي بتتحفظ.
  meal,
}

class UserProfile {
  final String fullName;
  final String profession;
  final String currency;
  final double monthlySalary;
  final int salaryDay;
  final bool isFreelance;
  final List<String> workDays;
  final int workStartHour;
  final int workEndHour;
  final String targetSkill;
  final int vacationStudyMinutes;
  final String? avatarUrl;

  /// التخصص: مصدر واحد للاتصال بالمساعد وخطة المهارات.
  final String specialization;

  /// سنة التخرج، اختيارية.
  final int? graduationYear;

  /// سنين الخبرة، اختيارية.
  final int? yearsExperience;

  /// مسار الـ CV في التخزين السحابي (مش رابط دايم). الرابط بيتولد موقّت
  /// وقت الفتح بس، لأن الملف شخصي والمساحة خاصة.
  final String? cvPath;

  /// اسم ملف الـ CV اللي المستخدم رفعه، للعرض بس.
  final String? cvFileName;

  /// المرحلة التعليمية: school | university | graduate، وفاضية لو لسه مسألناش.
  final String educationStage;

  const UserProfile({
    required this.fullName,
    required this.profession,
    this.currency = 'ج.م',
    required this.monthlySalary,
    required this.salaryDay,
    this.isFreelance = false,
    required this.workDays,
    required this.workStartHour,
    required this.workEndHour,
    required this.targetSkill,
    this.vacationStudyMinutes = 90,
    this.avatarUrl,
    this.specialization = '',
    this.graduationYear,
    this.yearsExperience,
    this.cvPath,
    this.cvFileName,
    this.educationStage = '',
  });

  UserProfile copyWith({
    String? fullName,
    String? profession,
    String? currency,
    double? monthlySalary,
    int? salaryDay,
    bool? isFreelance,
    List<String>? workDays,
    int? workStartHour,
    int? workEndHour,
    String? targetSkill,
    String? avatarUrl,
    int? vacationStudyMinutes,
    String? specialization,
    int? graduationYear,
    int? yearsExperience,
    String? cvPath,
    String? cvFileName,
    String? educationStage,
  }) {
    return UserProfile(
      fullName: fullName ?? this.fullName,
      profession: profession ?? this.profession,
      currency: currency ?? this.currency,
      monthlySalary: monthlySalary ?? this.monthlySalary,
      salaryDay: salaryDay ?? this.salaryDay,
      isFreelance: isFreelance ?? this.isFreelance,
      workDays: workDays ?? this.workDays,
      workStartHour: workStartHour ?? this.workStartHour,
      workEndHour: workEndHour ?? this.workEndHour,
      targetSkill: targetSkill ?? this.targetSkill,
      avatarUrl: avatarUrl ?? this.avatarUrl,
      vacationStudyMinutes: vacationStudyMinutes ?? this.vacationStudyMinutes,
      specialization: specialization ?? this.specialization,
      graduationYear: graduationYear ?? this.graduationYear,
      yearsExperience: yearsExperience ?? this.yearsExperience,
      cvPath: cvPath ?? this.cvPath,
      cvFileName: cvFileName ?? this.cvFileName,
      educationStage: educationStage ?? this.educationStage,
    );
  }
}

class FekraEvent {
  final String id;
  final String title;
  final EventType type;
  final EventSource source;
  final DateTime startTime;
  final DateTime endTime;
  final double? linkedAmount;
  final TransactionType? linkedTxType;
  final bool isCompleted;

  /// قاعدة التكرار للسلسلة (DAILY / WEEKLY:1,3 / MONTHLY:15). فاضية = ميعاد عادي.
  /// بتتحفظ مع الميعاد نفسه، والنسخ بتتولد منه وقت العرض.
  final String? recurrenceRule;

  /// لو الصف ده استثناء لنسخة واحدة: ده رقم السلسلة اللي هو استثناء منها.
  final String? seriesId;

  /// تاريخ النسخة اللي الاستثناء بيخصها (يوم فقط، من غير ساعة).
  final DateTime? occurrenceDate;

  /// استثناء بمعنى "النسخة دي مش موجودة".
  final bool isSkipped;

  const FekraEvent({
    required this.id,
    required this.title,
    required this.type,
    this.source = EventSource.user,
    required this.startTime,
    required this.endTime,
    this.linkedAmount,
    this.linkedTxType,
    this.isCompleted = false,
    this.recurrenceRule,
    this.seriesId,
    this.occurrenceDate,
    this.isSkipped = false,
  });

  /// ثابت: مالوش تحكم ولا سحب ولا حذف (وقت الشغل والصلوات).
  /// الأكل بيتولد كمان، بس بيتعدل ويتأجل، فمش ثابت.
  bool get isFixed =>
      source == EventSource.workHours || source == EventSource.prayer;

  /// السلسلة الأم: ميعاد متكرر مش استثناء.
  bool get isSeries =>
      seriesId == null &&
      occurrenceDate == null &&
      (recurrenceRule ?? '').isNotEmpty;

  /// استثناء لنسخة واحدة من سلسلة.
  bool get isException => seriesId != null;

  FekraEvent copyWith({
    bool? isCompleted,
    String? title,
    EventType? type,
    DateTime? startTime,
    DateTime? endTime,
    double? linkedAmount,
    TransactionType? linkedTxType,
    String? recurrenceRule,
    String? seriesId,
    DateTime? occurrenceDate,
    bool? isSkipped,
    bool clearRecurrence = false,
    bool clearSeries = false,
  }) {
    return FekraEvent(
      id: id,
      title: title ?? this.title,
      type: type ?? this.type,
      source: source,
      startTime: startTime ?? this.startTime,
      endTime: endTime ?? this.endTime,
      linkedAmount: linkedAmount ?? this.linkedAmount,
      linkedTxType: linkedTxType ?? this.linkedTxType,
      isCompleted: isCompleted ?? this.isCompleted,
      recurrenceRule:
          clearRecurrence ? null : (recurrenceRule ?? this.recurrenceRule),
      seriesId: clearSeries ? null : (seriesId ?? this.seriesId),
      occurrenceDate: clearSeries ? null : (occurrenceDate ?? this.occurrenceDate),
      isSkipped: isSkipped ?? this.isSkipped,
    );
  }
}

class FekraTransaction {
  final String id;
  final TransactionType type;
  final double amount;
  final String category;
  final String description;
  final DateTime date;
  final bool isRecurringSub;
  final String? personName;

  /// The person this transaction belongs to, when it is a debt.
  final String? personId;

  /// lent_to_them | borrowed_from_them | repayment_received | repayment_paid
  /// | unknown. Null for ordinary expenses and income.
  final String? debtDirection;

  /// علامة الموقف: جملة قصيرة عن الوضع اللي حصلت فيه العملية
  /// (قدام السوبر ماركت، قاعدين على القهوة مع أحمد...). اختيارية.
  final String? situationMark;

  /// وقت كتابة السطر فعلاً. بيفضل ثابت حتى لو المستخدم صحّح وقت العملية،
  /// عشان السجل يبقى أمين في الاتنين.
  final DateTime? createdAt;

  const FekraTransaction({
    required this.id,
    required this.type,
    required this.amount,
    required this.category,
    required this.description,
    required this.date,
    this.isRecurringSub = false,
    this.personName,
    this.personId,
    this.debtDirection,
    this.situationMark,
    this.createdAt,
  });

  FekraTransaction copyWith({
    String? personId,
    String? debtDirection,
    double? amount,
    String? description,
    DateTime? date,
    String? situationMark,
  }) {
    return FekraTransaction(
      id: id,
      type: type,
      amount: amount ?? this.amount,
      category: category,
      description: description ?? this.description,
      date: date ?? this.date,
      isRecurringSub: isRecurringSub,
      personName: personName,
      personId: personId ?? this.personId,
      debtDirection: debtDirection ?? this.debtDirection,
      situationMark: situationMark ?? this.situationMark,
      createdAt: createdAt,
    );
  }
}

class PersonAccount {
  final String id;
  final String name;
  final String phone;
  final String relationTag;

  /// Positive = they owe you (ليك عنده), Negative = you owe them (عليك ليه)
  final double netBalance;
  final DateTime? dueDate;

  /// The balance this person had before the ledger existed: imported from the
  /// old local database, or typed by the person when they add someone.
  final double openingBalance;

  const PersonAccount({
    required this.id,
    required this.name,
    required this.phone,
    required this.relationTag,
    required this.netBalance,
    this.dueDate,
    this.openingBalance = 0,
  });

  PersonAccount copyWith({
    double? netBalance,
    double? openingBalance,
    String? name,
    String? phone,
    String? relationTag,
  }) {
    return PersonAccount(
      id: id,
      name: name ?? this.name,
      phone: phone ?? this.phone,
      relationTag: relationTag ?? this.relationTag,
      netBalance: netBalance ?? this.netBalance,
      dueDate: dueDate,
      openingBalance: openingBalance ?? this.openingBalance,
    );
  }
}

class CommitmentItem {
  final String id;
  final String title;
  final CommitmentType type;
  final double monthlyAmount;
  final int totalMonths;
  final int remainingMonths;
  final int dueDay;

  const CommitmentItem({
    required this.id,
    required this.title,
    required this.type,
    required this.monthlyAmount,
    required this.totalMonths,
    required this.remainingMonths,
    required this.dueDay,
  });

  int get paidMonths => (totalMonths - remainingMonths).clamp(0, totalMonths);
  bool get isActive => remainingMonths > 0;

  CommitmentItem withRemaining(int remaining) => CommitmentItem(
        id: id,
        title: title,
        type: type,
        monthlyAmount: monthlyAmount,
        totalMonths: totalMonths,
        remainingMonths: remaining.clamp(0, totalMonths),
        dueDay: dueDay,
      );
}

class FreelanceProject {
  final String id;
  final String client;
  final String title;
  final DateTime startDate;
  final DateTime dueDate;
  final double totalAmount; // 0 = not set yet
  final double receivedAmount;
  final bool delivered;

  const FreelanceProject({
    required this.id,
    required this.client,
    required this.title,
    required this.startDate,
    required this.dueDate,
    this.totalAmount = 0,
    this.receivedAmount = 0,
    this.delivered = false,
  });

  bool get hasTotal => totalAmount > 0;
  double get remaining =>
      hasTotal ? (totalAmount - receivedAmount).clamp(0, double.infinity) : 0;
  bool get fullyPaid => hasTotal && receivedAmount >= totalAmount;

  /// Whole days from [now] to the due date (negative = overdue).
  int daysLeft(DateTime now) {
    final a = DateTime(now.year, now.month, now.day);
    final b = DateTime(dueDate.year, dueDate.month, dueDate.day);
    return b.difference(a).inDays;
  }

  bool isOverdue(DateTime now) => !delivered && daysLeft(now) < 0;

  FreelanceProject copyWith(
          {String? client,
          double? totalAmount,
          double? receivedAmount,
          bool? delivered}) =>
      FreelanceProject(
        id: id,
        client: client ?? this.client,
        title: title,
        startDate: startDate,
        dueDate: dueDate,
        totalAmount: totalAmount ?? this.totalAmount,
        receivedAmount: receivedAmount ?? this.receivedAmount,
        delivered: delivered ?? this.delivered,
      );
}

class SavingsGoal {
  final String id;
  final String title;
  final double targetAmount;
  final double savedAmount;
  final String planType;
  final double monthlyAllocation;

  const SavingsGoal({
    required this.id,
    required this.title,
    required this.targetAmount,
    required this.savedAmount,
    required this.planType,
    required this.monthlyAllocation,
  });

  double get progress =>
      targetAmount <= 0 ? 0 : (savedAmount / targetAmount).clamp(0.0, 1.0);

  SavingsGoal copyWith(
      {String? title,
      double? targetAmount,
      double? savedAmount,
      String? planType,
      double? monthlyAllocation}) {
    return SavingsGoal(
      id: id,
      title: title ?? this.title,
      targetAmount: targetAmount ?? this.targetAmount,
      savedAmount: savedAmount ?? this.savedAmount,
      planType: planType ?? this.planType,
      monthlyAllocation: monthlyAllocation ?? this.monthlyAllocation,
    );
  }
}

class EmergencyVaultConfig {
  final bool enabled;
  final String trustedName;
  final String trustedPhone;
  final String trustedEmail;
  final int inactivityDays;

  const EmergencyVaultConfig({
    this.enabled = false,
    this.trustedName = '',
    this.trustedPhone = '',
    this.trustedEmail = '',
    this.inactivityDays = 60,
  });

  EmergencyVaultConfig copyWith({
    bool? enabled,
    String? trustedName,
    String? trustedPhone,
    String? trustedEmail,
    int? inactivityDays,
  }) {
    return EmergencyVaultConfig(
      enabled: enabled ?? this.enabled,
      trustedName: trustedName ?? this.trustedName,
      trustedPhone: trustedPhone ?? this.trustedPhone,
      trustedEmail: trustedEmail ?? this.trustedEmail,
      inactivityDays: inactivityDays ?? this.inactivityDays,
    );
  }
}

class AppSettings {
  // 1. Income & Routine
  final bool autoSalaryEnabled;
  // 2. Wallet & Auto-Finance
  final double monthlyBudgetLimit;
  final List<String> categories;
  final bool smsAutoSync;
  final bool smsPermissionActive;
  final List<String> allowedBanks;
  final bool subRadarEnabled;
  final int subRadarDays;
  final bool privacyMaskDefault;
  final int billSplitRounding; // 0 = none, 5 = nearest 5, 10 = nearest 10
  // 3. Voice AI & Widgets
  final String voiceDialect; // 'مصري' | 'فصحى' | 'خليجي'
  final bool holdToSpeak;
  final bool voiceHaptic;
  final bool voiceReplyTtsEnabled;
  final bool widgetShowBalance;
  final bool widgetShowNextEvent;
  final bool widgetShowQuickActions;
  // 4. Smart Notifications
  final bool workFocusMode;
  final bool nightlyCheckIn;
  final int nightlyHour; // 21 = 9:00 PM
  final int eventReminderMinutes; // 15 | 30 | 60
  final int dueReminderDays; // 1 | 2
  final bool quietHoursEnabled;
  final int quietStartHour; // 0-23
  final int quietEndHour; // 0-23
  /// One evening alert naming tomorrow's free stretch, built from work hours,
  /// appointments, quiet hours and prayer times.
  final bool gapSuggestEnabled;
  final int gapSuggestHour; // 20 = 8:00 PM
  // 5. Security
  final bool appLockEnabled;
  final String appLockMethod; // 'بصمة الإصبع' | 'بصمة الوجه' | 'PIN'
  // 6. Sync & Linked Accounts
  final DateTime lastSyncTime;
  final bool wifiOnlySync;
  final bool linkedGoogle;
  final bool linkedFacebook;
  final bool linkedPhone;
  // 7. Appearance & Subscription
  final String themeMode; // 'light' | 'dark' | 'system'
  /// الشكل اللي "مواعيدي" بتفتح بيه: calendar | list | kanban | timeline.
  /// فاضي = المستخدم لسه ما اختارش، والشاشة بتفتح على الافتراضي بتاعها.
  final String agendaViewMode;
  final bool isPro;

  /// خطوة "خلّي ميرا تعرفك" اتفتحت مرة بعد التسجيل. مش شرط اكتمال
  /// البروفايل: الشيت اختياري وبيتقفل بـ"بعدين".
  final bool profileIntroSeen;

  /// موجز فكرة اليومي: إشعار واحد كل يوم في الوقت اللي يختاره المستخدم.
  final bool dailyBriefEnabled;

  /// دقايق من نص الليل: 420 = 7 الصبح.
  final int dailyBriefMinuteOfDay;

  /// مواعيد الأكل: بتتولد من اللي التطبيق عارفه (موجز، تنبيه ليل، هدوء،
  /// شغل) مش من أسئلة للمستخدم. مقفولة لحد ما يفتحها.
  final bool mealsEnabled;

  /// متابعة الدورة الشهرية: مقفولة افتراضيًا، والشاشة مش بتظهر لحد ما تتفعّل.
  final bool cycleTrackingEnabled;

  /// آخر يوم اتولدت فيه مواعيد الأكل، عشان ما تتكررش كل فتحة ولا ترجع
  /// تاني في نفس اليوم بعد ما يمسح وجبة.
  final String? mealsMaterializedFor;

  /// أوقات اختارها بنفسه لكل وجبة: المفتاح اسم الوجبة، والقيمة دقايق من
  /// نص الليل (450 = 7:30 ص). الوجبة اللي مش هنا بتاخد الوقت المحسوب.
  final Map<String, int> mealCustomMinutes;

  /// تعديلات على وجبة يوم واحد بس: المفتاح "الوجبة|YYYY-MM-DD" والقيمة
  /// دقايق من نص الليل. ده استثناء على نسخة واحدة، والأساس بيفضل زي ما هو.
  final Map<String, int> mealDayOverrides;

  /// آخر تاريخ انتهاء للاشتراك زي ما السيرفر رجّعه (ISO)، عشان صاحب باقة
  /// Pro يشوف امتى بيتجدد أو بيقف. null = السيرفر ما رجعش تاريخ.
  final String? proExpiresAt;

  const AppSettings({
    this.autoSalaryEnabled = true,
    this.monthlyBudgetLimit = 15000,
    this.categories = const [
      'طعام',
      'مواصلات',
      'اشتراكات',
      'صحة',
      'ترفيه',
      'عمل حر'
    ],
    this.smsAutoSync = true,
    this.smsPermissionActive = true,
    this.allowedBanks = const ['إنستاباي', 'فودافون كاش', 'البنك الأهلي'],
    this.subRadarEnabled = true,
    this.subRadarDays = 3,
    this.privacyMaskDefault = false,
    this.billSplitRounding = 5,
    this.voiceDialect = 'عامية مصرية',
    this.holdToSpeak = true,
    this.voiceHaptic = true,
    this.voiceReplyTtsEnabled = false,
    this.widgetShowBalance = true,
    this.widgetShowNextEvent = true,
    this.widgetShowQuickActions = true,
    this.workFocusMode = true,
    this.nightlyCheckIn = true,
    this.nightlyHour = 21,
    this.eventReminderMinutes = 30,
    this.dueReminderDays = 2,
    this.quietHoursEnabled = false,
    this.quietStartHour = 23,
    this.quietEndHour = 7,
    this.gapSuggestEnabled = true,
    this.gapSuggestHour = 20,
    this.appLockEnabled = false,
    this.appLockMethod = 'بصمة الوجه',
    required this.lastSyncTime,
    // المزامنة على الداتا مسموحة افتراضيًا؛ الواي فاي فقط اختيار المستخدم.
    this.wifiOnlySync = false,
    this.linkedGoogle = false,
    this.linkedFacebook = false,
    this.linkedPhone = false,
    this.themeMode = 'light',
    this.agendaViewMode = '',
    this.isPro = false,
    this.profileIntroSeen = false,
    this.dailyBriefEnabled = true,
    this.dailyBriefMinuteOfDay = 420,
    this.mealsEnabled = false,
    this.cycleTrackingEnabled = false,
    this.mealsMaterializedFor,
    this.mealCustomMinutes = const {},
    this.mealDayOverrides = const {},
    this.proExpiresAt,
  });

  AppSettings copyWith({
    bool? autoSalaryEnabled,
    double? monthlyBudgetLimit,
    List<String>? categories,
    bool? smsAutoSync,
    bool? smsPermissionActive,
    List<String>? allowedBanks,
    bool? subRadarEnabled,
    int? subRadarDays,
    bool? privacyMaskDefault,
    int? billSplitRounding,
    String? voiceDialect,
    bool? holdToSpeak,
    bool? voiceHaptic,
    bool? voiceReplyTtsEnabled,
    bool? widgetShowBalance,
    bool? widgetShowNextEvent,
    bool? widgetShowQuickActions,
    bool? workFocusMode,
    bool? nightlyCheckIn,
    int? nightlyHour,
    int? eventReminderMinutes,
    int? dueReminderDays,
    bool? quietHoursEnabled,
    int? quietStartHour,
    int? quietEndHour,
    bool? gapSuggestEnabled,
    int? gapSuggestHour,
    bool? appLockEnabled,
    String? appLockMethod,
    DateTime? lastSyncTime,
    bool? wifiOnlySync,
    bool? linkedGoogle,
    bool? linkedFacebook,
    bool? linkedPhone,
    String? themeMode,
    String? agendaViewMode,
    bool? isPro,
    bool? profileIntroSeen,
    bool? dailyBriefEnabled,
    int? dailyBriefMinuteOfDay,
    bool? mealsEnabled,
    bool? cycleTrackingEnabled,
    String? mealsMaterializedFor,
    Map<String, int>? mealCustomMinutes,
    Map<String, int>? mealDayOverrides,
    bool clearMealsMaterializedFor = false,
    String? proExpiresAt,
    bool clearProExpiresAt = false,
  }) {
    return AppSettings(
      autoSalaryEnabled: autoSalaryEnabled ?? this.autoSalaryEnabled,
      monthlyBudgetLimit: monthlyBudgetLimit ?? this.monthlyBudgetLimit,
      categories: categories ?? this.categories,
      smsAutoSync: smsAutoSync ?? this.smsAutoSync,
      smsPermissionActive: smsPermissionActive ?? this.smsPermissionActive,
      allowedBanks: allowedBanks ?? this.allowedBanks,
      subRadarEnabled: subRadarEnabled ?? this.subRadarEnabled,
      subRadarDays: subRadarDays ?? this.subRadarDays,
      privacyMaskDefault: privacyMaskDefault ?? this.privacyMaskDefault,
      billSplitRounding: billSplitRounding ?? this.billSplitRounding,
      voiceDialect: voiceDialect ?? this.voiceDialect,
      holdToSpeak: holdToSpeak ?? this.holdToSpeak,
      voiceHaptic: voiceHaptic ?? this.voiceHaptic,
      voiceReplyTtsEnabled: voiceReplyTtsEnabled ?? this.voiceReplyTtsEnabled,
      widgetShowBalance: widgetShowBalance ?? this.widgetShowBalance,
      widgetShowNextEvent: widgetShowNextEvent ?? this.widgetShowNextEvent,
      widgetShowQuickActions:
          widgetShowQuickActions ?? this.widgetShowQuickActions,
      workFocusMode: workFocusMode ?? this.workFocusMode,
      nightlyCheckIn: nightlyCheckIn ?? this.nightlyCheckIn,
      nightlyHour: nightlyHour ?? this.nightlyHour,
      eventReminderMinutes: eventReminderMinutes ?? this.eventReminderMinutes,
      dueReminderDays: dueReminderDays ?? this.dueReminderDays,
      quietHoursEnabled: quietHoursEnabled ?? this.quietHoursEnabled,
      quietStartHour: quietStartHour ?? this.quietStartHour,
      quietEndHour: quietEndHour ?? this.quietEndHour,
      gapSuggestEnabled: gapSuggestEnabled ?? this.gapSuggestEnabled,
      gapSuggestHour: gapSuggestHour ?? this.gapSuggestHour,
      appLockEnabled: appLockEnabled ?? this.appLockEnabled,
      appLockMethod: appLockMethod ?? this.appLockMethod,
      lastSyncTime: lastSyncTime ?? this.lastSyncTime,
      wifiOnlySync: wifiOnlySync ?? this.wifiOnlySync,
      linkedGoogle: linkedGoogle ?? this.linkedGoogle,
      linkedFacebook: linkedFacebook ?? this.linkedFacebook,
      linkedPhone: linkedPhone ?? this.linkedPhone,
      themeMode: themeMode ?? this.themeMode,
      agendaViewMode: agendaViewMode ?? this.agendaViewMode,
      isPro: isPro ?? this.isPro,
      profileIntroSeen: profileIntroSeen ?? this.profileIntroSeen,
      dailyBriefEnabled: dailyBriefEnabled ?? this.dailyBriefEnabled,
      dailyBriefMinuteOfDay:
          dailyBriefMinuteOfDay ?? this.dailyBriefMinuteOfDay,
      mealsEnabled: mealsEnabled ?? this.mealsEnabled,
      cycleTrackingEnabled: cycleTrackingEnabled ?? this.cycleTrackingEnabled,
      mealsMaterializedFor: clearMealsMaterializedFor
          ? null
          : (mealsMaterializedFor ?? this.mealsMaterializedFor),
      mealCustomMinutes: mealCustomMinutes ?? this.mealCustomMinutes,
      mealDayOverrides: mealDayOverrides ?? this.mealDayOverrides,
      proExpiresAt:
          clearProExpiresAt ? null : (proExpiresAt ?? this.proExpiresAt),
    );
  }
}

/// Normalises an Arabic/Latin client name for fuzzy matching.
String normalizeClientName(String s) {
  var t = s.toLowerCase().trim();
  t = t.replaceAll(RegExp('[\u064B-\u0652\u0640]'), '');
  t = t
      .replaceAll(RegExp('[أإآ]'), 'ا')
      .replaceAll('ة', 'ه')
      .replaceAll('ى', 'ي');
  t = t.replaceAll(
      RegExp(
          '^(الاستاذ|استاذ|المهندس|مهندس|م|دكتور|د|الدكتور|عم|الحاج|حاج)\\s+'),
      '');
  t = t
      .replaceAll(RegExp('[^a-z0-9\u0621-\u064A ]'), ' ')
      .replaceAll(RegExp('\\s+'), ' ')
      .trim();
  return t;
}

/// True when two client names most likely refer to the same person.
bool sameClientName(String a, String b) {
  final x = normalizeClientName(a), y = normalizeClientName(b);
  if (x.isEmpty || y.isEmpty) return x == y;
  if (x == y) return true;
  final tx = x.split(' '), ty = y.split(' ');
  // One name is a prefix/subset of the other (e.g. "مصطفى" vs "مصطفى بالدهب").
  final short = tx.length <= ty.length ? tx : ty;
  final long = tx.length <= ty.length ? ty : tx;
  if (short.length >= 1 && short.every(long.contains)) {
    return short.length >= 2 || short.first.length >= 3;
  }
  // Small typo on single-word names.
  if (tx.length == 1 && ty.length == 1 && x.length >= 6 && y.length >= 6) {
    return _editDistance(x, y) <= 1;
  }
  return false;
}

int _editDistance(String a, String b) {
  var prev = List<int>.generate(b.length + 1, (i) => i);
  for (var i = 1; i <= a.length; i++) {
    final cur = List<int>.filled(b.length + 1, 0)..[0] = i;
    for (var j = 1; j <= b.length; j++) {
      final c = a[i - 1] == b[j - 1] ? 0 : 1;
      cur[j] = [prev[j] + 1, cur[j - 1] + 1, prev[j - 1] + c]
          .reduce((m, v) => v < m ? v : m);
    }
    prev = cur;
  }
  return prev[b.length];
}

/// All projects of one client with the running totals.
class FreelanceClientGroup {
  final String name;
  final List<FreelanceProject> projects;
  const FreelanceClientGroup(this.name, this.projects);
  double get total => projects.fold(0.0, (s, p) => s + p.totalAmount);
  double get received => projects.fold(0.0, (s, p) => s + p.receivedAmount);
  double get remaining => projects.fold(0.0, (s, p) => s + p.remaining);
  int get openCount => projects.where((p) => !p.delivered).length;
  bool get anyUnknownTotal => projects.any((p) => !p.hasTotal);
}

List<FreelanceClientGroup> groupProjectsByClient(List<FreelanceProject> all) {
  final groups = <String, List<FreelanceProject>>{};
  for (final p in all) {
    String? key;
    for (final k in groups.keys) {
      if (sameClientName(k, p.client)) key = k;
    }
    groups.putIfAbsent(key ?? p.client, () => []).add(p);
  }
  return [for (final e in groups.entries) FreelanceClientGroup(e.key, e.value)];
}
