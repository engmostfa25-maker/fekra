/// قسم الأولاد ودروسهم: كل ولد لوحده، وكل حصة ليها فلوسها.
/// الشكل والكلام من الموك اللي اتوافق عليه في ٨ ديسمبر.
library;

/// ولد في القسم.
class Kid {
  final String id;
  final String name;
  final int? age;
  final String school;

  /// مصروف الولد الشهري، اختياري.
  final double? allowanceAmount;

  /// قراره: «مصروف» بيتحسب في المحفظة أول ما يديله، و«التزام جاي» بيتحجز من
  /// أول الشهر. الافتراضي «مصروف» عشان اللي مش بيفتح الإعدادات ما يعملش حاجة.
  final String allowanceMode;

  const Kid({
    required this.id,
    required this.name,
    this.age,
    this.school = '',
    this.allowanceAmount,
    this.allowanceMode = allowanceExpense,
  });

  static const String allowanceExpense = 'expense';
  static const String allowanceCommitment = 'upcoming_commitment';

  String get allowanceLabel =>
      allowanceMode == allowanceCommitment ? 'التزام جاي' : 'مصروف';

  Kid copyWith({
    String? name,
    int? age,
    String? school,
    double? allowanceAmount,
    String? allowanceMode,
  }) =>
      Kid(
        id: id,
        name: name ?? this.name,
        age: age ?? this.age,
        school: school ?? this.school,
        allowanceAmount: allowanceAmount ?? this.allowanceAmount,
        allowanceMode: allowanceMode ?? this.allowanceMode,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'age': age,
        'school': school,
        'allowanceAmount': allowanceAmount,
        'allowanceMode': allowanceMode,
      };

  factory Kid.fromJson(Map<String, dynamic> json) => Kid(
        id: json['id']?.toString() ?? '',
        name: json['name']?.toString() ?? '',
        age: json['age'] is num ? (json['age'] as num).toInt() : null,
        school: json['school']?.toString() ?? '',
        allowanceAmount:
            json['allowanceAmount'] is num ? (json['allowanceAmount'] as num).toDouble() : null,
        allowanceMode: json['allowanceMode']?.toString() ?? allowanceExpense,
      );

  static List<Kid> listFromJson(dynamic raw) {
    if (raw is! List) return const [];
    return raw
        .whereType<Map>()
        .map((m) => Kid.fromJson(Map<String, dynamic>.from(m)))
        .where((k) => k.id.isNotEmpty && k.name.trim().isNotEmpty)
        .toList();
  }
}

/// حصة/درس لولد. بتتكرر أسبوعيًا وبتتنزل في «مواعيدي».
class KidLesson {
  final String id;
  final String kidId;
  final String subject;
  final String teacher;
  final String place;

  /// يوم الأسبوع بالعربي زي ما التطبيق بيسميه: «السبت»، «الأحد»…
  final String day;
  final int hour;
  final int minute;
  final double amount;

  /// «كل شهر» أو «كل جلسة». الافتراضي «كل شهر».
  final String billing;

  /// المواعيد اللي اتولدت في «مواعيدي» من الحصة دي، عشان تتشال وتتعاد
  /// لما الحصة تتعدل أو تتمسح.
  final List<String> eventIds;

  const KidLesson({
    required this.id,
    required this.kidId,
    required this.subject,
    this.teacher = '',
    this.place = '',
    required this.day,
    required this.hour,
    this.minute = 0,
    required this.amount,
    this.billing = billingMonthly,
    this.eventIds = const [],
  });

  static const String billingMonthly = 'monthly';
  static const String billingPerSession = 'per_session';

  bool get isMonthly => billing == billingMonthly;

  String get billingLabel => isMonthly ? 'كل شهر' : 'كل جلسة';

  String get timeLabel {
    final h12 = hour % 12 == 0 ? 12 : hour % 12;
    final m = minute.toString().padLeft(2, '0');
    return '$h12:$m ${hour < 12 ? 'ص' : 'م'}';
  }

  KidLesson copyWith({
    String? kidId,
    String? subject,
    String? teacher,
    String? place,
    String? day,
    int? hour,
    int? minute,
    double? amount,
    String? billing,
    List<String>? eventIds,
  }) =>
      KidLesson(
        id: id,
        kidId: kidId ?? this.kidId,
        subject: subject ?? this.subject,
        teacher: teacher ?? this.teacher,
        place: place ?? this.place,
        day: day ?? this.day,
        hour: hour ?? this.hour,
        minute: minute ?? this.minute,
        amount: amount ?? this.amount,
        billing: billing ?? this.billing,
        eventIds: eventIds ?? this.eventIds,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'kidId': kidId,
        'subject': subject,
        'teacher': teacher,
        'place': place,
        'day': day,
        'hour': hour,
        'minute': minute,
        'amount': amount,
        'billing': billing,
        'eventIds': eventIds,
      };

  factory KidLesson.fromJson(Map<String, dynamic> json) => KidLesson(
        id: json['id']?.toString() ?? '',
        kidId: json['kidId']?.toString() ?? '',
        subject: json['subject']?.toString() ?? '',
        teacher: json['teacher']?.toString() ?? '',
        place: json['place']?.toString() ?? '',
        day: json['day']?.toString() ?? 'السبت',
        hour: json['hour'] is num ? (json['hour'] as num).toInt() : 16,
        minute: json['minute'] is num ? (json['minute'] as num).toInt() : 0,
        amount: json['amount'] is num ? (json['amount'] as num).toDouble() : 0,
        billing: json['billing']?.toString() ?? billingMonthly,
        eventIds: (json['eventIds'] as List?)?.map((e) => e.toString()).toList() ?? const [],
      );

  static List<KidLesson> listFromJson(dynamic raw) {
    if (raw is! List) return const [];
    return raw
        .whereType<Map>()
        .map((m) => KidLesson.fromJson(Map<String, dynamic>.from(m)))
        .where((l) => l.id.isNotEmpty && l.kidId.isNotEmpty)
        .toList();
  }
}

/// مجموع دروس الولد في الشهر: الحصص «كل شهر» بس، لأن «كل جلسة» بتتحسب لما
/// تتحصل. الرقم ده هو اللي بيتكتب في المحفظة.
double kidMonthlyLessons(List<KidLesson> lessons, String kidId) => lessons
    .where((l) => l.kidId == kidId && l.isMonthly)
    .fold(0.0, (sum, l) => sum + l.amount);

/// مجموع دروس كل الأولاد في الشهر.
double kidsMonthlyLessons(List<KidLesson> lessons) =>
    lessons.where((l) => l.isMonthly).fold(0.0, (sum, l) => sum + l.amount);

/// كل حصص ولد واحد، مرتبة بأيام الأسبوع.
List<KidLesson> lessonsOf(List<KidLesson> lessons, String kidId) {
  const order = ['السبت', 'الأحد', 'الإثنين', 'الاثنين', 'الثلاثاء', 'الأربعاء', 'الخميس', 'الجمعة'];
  final mine = lessons.where((l) => l.kidId == kidId).toList();
  mine.sort((a, b) {
    final ia = order.indexOf(a.day);
    final ib = order.indexOf(b.day);
    if (ia != ib) return ia.compareTo(ib);
    return a.hour.compareTo(b.hour);
  });
  return mine;
}

/// رقم اليوم في الأسبوع من اسمه العربي (DateTime.monday = 1).
int? weekdayFromArabic(String day) {
  switch (day.trim()) {
    case 'الإثنين':
    case 'الاثنين':
      return DateTime.monday;
    case 'الثلاثاء':
      return DateTime.tuesday;
    case 'الأربعاء':
      return DateTime.wednesday;
    case 'الخميس':
      return DateTime.thursday;
    case 'الجمعة':
      return DateTime.friday;
    case 'السبت':
      return DateTime.saturday;
    case 'الأحد':
      return DateTime.sunday;
    default:
      return null;
  }
}
