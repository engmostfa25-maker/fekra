enum EventType { work, personal, skill, finance }

enum TransactionType { expense, income, personLent, personBorrowed, goalDeposit }

enum CommitmentType { installment, fixedBill, gameya }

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
    );
  }
}

class FekraEvent {
  final String id;
  final String title;
  final EventType type;
  final DateTime startTime;
  final DateTime endTime;
  final double? linkedAmount;
  final TransactionType? linkedTxType;
  final bool isCompleted;

  const FekraEvent({
    required this.id,
    required this.title,
    required this.type,
    required this.startTime,
    required this.endTime,
    this.linkedAmount,
    this.linkedTxType,
    this.isCompleted = false,
  });

  FekraEvent copyWith({bool? isCompleted}) {
    return FekraEvent(
      id: id,
      title: title,
      type: type,
      startTime: startTime,
      endTime: endTime,
      linkedAmount: linkedAmount,
      linkedTxType: linkedTxType,
      isCompleted: isCompleted ?? this.isCompleted,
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

  const FekraTransaction({
    required this.id,
    required this.type,
    required this.amount,
    required this.category,
    required this.description,
    required this.date,
    this.isRecurringSub = false,
    this.personName,
  });
}

class PersonAccount {
  final String id;
  final String name;
  final String phone;
  final String relationTag;
  /// Positive = they owe you (ليك عنده), Negative = you owe them (عليك ليه)
  final double netBalance;
  final DateTime? dueDate;

  const PersonAccount({
    required this.id,
    required this.name,
    required this.phone,
    required this.relationTag,
    required this.netBalance,
    this.dueDate,
  });

  PersonAccount copyWith({double? netBalance}) {
    return PersonAccount(
      id: id,
      name: name,
      phone: phone,
      relationTag: relationTag,
      netBalance: netBalance ?? this.netBalance,
      dueDate: dueDate,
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

  SavingsGoal copyWith({double? savedAmount, String? planType, double? monthlyAllocation}) {
    return SavingsGoal(
      id: id,
      title: title,
      targetAmount: targetAmount,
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
  final bool workFocusMode; // BR-05
  final bool nightlyCheckIn; // BR-11
  final int nightlyHour; // 21 = 9:00 PM
  final int eventReminderMinutes; // 15 | 30 | 60
  final int dueReminderDays; // 1 | 2
  final bool quietHoursEnabled;
  final int quietStartHour; // 0-23
  final int quietEndHour; // 0-23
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
  final bool isPro;

  const AppSettings({
    this.autoSalaryEnabled = true,
    this.monthlyBudgetLimit = 15000,
    this.categories = const ['طعام', 'مواصلات', 'اشتراكات', 'صحة', 'ترفيه', 'عمل حر'],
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
    this.appLockEnabled = false,
    this.appLockMethod = 'بصمة الوجه',
    required this.lastSyncTime,
    this.wifiOnlySync = true,
    this.linkedGoogle = false,
    this.linkedFacebook = false,
    this.linkedPhone = false,
    this.themeMode = 'light',
    this.isPro = false,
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
    bool? appLockEnabled,
    String? appLockMethod,
    DateTime? lastSyncTime,
    bool? wifiOnlySync,
    bool? linkedGoogle,
    bool? linkedFacebook,
    bool? linkedPhone,
    String? themeMode,
    bool? isPro,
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
      widgetShowQuickActions: widgetShowQuickActions ?? this.widgetShowQuickActions,
      workFocusMode: workFocusMode ?? this.workFocusMode,
      nightlyCheckIn: nightlyCheckIn ?? this.nightlyCheckIn,
      nightlyHour: nightlyHour ?? this.nightlyHour,
      eventReminderMinutes: eventReminderMinutes ?? this.eventReminderMinutes,
      dueReminderDays: dueReminderDays ?? this.dueReminderDays,
      quietHoursEnabled: quietHoursEnabled ?? this.quietHoursEnabled,
      quietStartHour: quietStartHour ?? this.quietStartHour,
      quietEndHour: quietEndHour ?? this.quietEndHour,
      appLockEnabled: appLockEnabled ?? this.appLockEnabled,
      appLockMethod: appLockMethod ?? this.appLockMethod,
      lastSyncTime: lastSyncTime ?? this.lastSyncTime,
      wifiOnlySync: wifiOnlySync ?? this.wifiOnlySync,
      linkedGoogle: linkedGoogle ?? this.linkedGoogle,
      linkedFacebook: linkedFacebook ?? this.linkedFacebook,
      linkedPhone: linkedPhone ?? this.linkedPhone,
      themeMode: themeMode ?? this.themeMode,
      isPro: isPro ?? this.isPro,
    );
  }
}
