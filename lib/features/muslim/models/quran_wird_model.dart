/// ورد القرآن: مقدار يومي، ختمة بمدة يحددها المستخدم، وورد لكل ابن على حدة.
///
/// كل الحساب هنا محلي من نص المصحف المخزّن مع التطبيق (assets/quran)، مفيش أي
/// نداء سيرفر ومفيش أي توكنز، فالتكلفة صفر. الحالة بتتخزن مع باقي حالة الحساب
/// عشان ترجع بعد إعادة التثبيت زي بقية البيانات.
class KidWird {
  /// معرّف الابن في دفتر الأولاد (Kid.id).
  final String kidId;
  final String name;

  /// صفحات في اليوم لورد الابن.
  final int pagesPerDay;

  /// أول صفحة لسه ما اتقريتش (١..٦٠٥، و٦٠٥ معناها خلّص المصحف).
  final int cursorPage;

  /// الأيام اللي خلّص فيها، بصيغة yyyy-mm-dd، الأحدث الأول.
  final List<String> doneDays;

  const KidWird({
    required this.kidId,
    required this.name,
    this.pagesPerDay = 1,
    this.cursorPage = 1,
    this.doneDays = const [],
  });

  bool get finished => cursorPage > QuranWird.totalPages;

  KidWird copyWith({
    String? name,
    int? pagesPerDay,
    int? cursorPage,
    List<String>? doneDays,
  }) {
    return KidWird(
      kidId: kidId,
      name: name ?? this.name,
      pagesPerDay: pagesPerDay ?? this.pagesPerDay,
      cursorPage: cursorPage ?? this.cursorPage,
      doneDays: doneDays ?? this.doneDays,
    );
  }

  Map<String, dynamic> toJson() => {
        'kidId': kidId,
        'name': name,
        'pagesPerDay': pagesPerDay,
        'cursorPage': cursorPage,
        'doneDays': doneDays,
      };

  static KidWird fromJson(Map<String, dynamic> json) {
    return KidWird(
      kidId: (json['kidId'] ?? '').toString(),
      name: (json['name'] ?? '').toString(),
      pagesPerDay: (json['pagesPerDay'] as num?)?.toInt() ?? 1,
      cursorPage: (json['cursorPage'] as num?)?.toInt() ?? 1,
      doneDays: (json['doneDays'] as List?)?.map((e) => e.toString()).toList() ??
          const [],
    );
  }

  static List<KidWird> listFromJson(dynamic raw) {
    if (raw is! List) return const [];
    return raw
        .whereType<Map>()
        .map((e) => KidWird.fromJson(Map<String, dynamic>.from(e)))
        .where((k) => k.kidId.isNotEmpty)
        .toList();
  }
}

class QuranWird {
  /// صفحات مصحف المدينة: ٦٠٤.
  static const int totalPages = 604;

  /// آخر قيمة ممكنة للمؤشر: ٦٠٥ = خلّص المصحف.
  static const int finishedCursor = totalPages + 1;

  static const String unitPages = 'pages';
  static const String unitJuz = 'juz';

  final bool enabled;

  /// 'pages' أو 'juz'.
  final String unit;

  /// صفحات في اليوم (أو أجزاء في اليوم لو الوحدة جزء).
  final int dailyAmount;

  /// المدة اللي عايز يخلص الختمة فيها.
  final int khatmaDays;

  /// أول صفحة لسه ما اتقريتش في الختمة الحالية.
  final int cursorPage;

  /// المؤشر قبل آخر «خلّصت»، عشان الرجوع خطوة واحدة يبقى مضمون.
  final int? previousCursorPage;

  final bool reminderEnabled;
  final int reminderHour;
  final int reminderMinute;

  /// الأيام اللي خلّص فيها ورده، الأحدث الأول.
  final List<String> doneDays;

  final List<KidWird> kids;

  const QuranWird({
    this.enabled = false,
    this.unit = unitPages,
    this.dailyAmount = 5,
    this.khatmaDays = 60,
    this.cursorPage = 1,
    this.previousCursorPage,
    this.reminderEnabled = true,
    this.reminderHour = 20,
    this.reminderMinute = 0,
    this.doneDays = const [],
    this.kids = const [],
  });

  /// مفتاح اليوم: yyyy-mm-dd بالساعة المحلية.
  static String dayKey(DateTime now) {
    final m = now.month.toString().padLeft(2, '0');
    final d = now.day.toString().padLeft(2, '0');
    return '${now.year}-$m-$d';
  }

  bool doneOn(DateTime now) => doneDays.contains(dayKey(now));

  /// كم صفحة اتقرأت في الختمة الحالية.
  int get pagesRead => (cursorPage - 1).clamp(0, totalPages);

  int get pagesLeft => (totalPages - pagesRead).clamp(0, totalPages);

  bool get finished => cursorPage > totalPages;

  /// أيام متتالية خلّص فيها الورد، بتتوقف عند أول يوم ناقص.
  int streak(DateTime now) {
    var count = 0;
    var day = DateTime(now.year, now.month, now.day);
    while (doneDays.contains(dayKey(day)) && count < 400) {
      count++;
      day = day.subtract(const Duration(days: 1));
    }
    return count;
  }

  QuranWird copyWith({
    bool? enabled,
    String? unit,
    int? dailyAmount,
    int? khatmaDays,
    int? cursorPage,
    int? previousCursorPage,
    bool clearPreviousCursor = false,
    bool? reminderEnabled,
    int? reminderHour,
    int? reminderMinute,
    List<String>? doneDays,
    List<KidWird>? kids,
  }) {
    return QuranWird(
      enabled: enabled ?? this.enabled,
      unit: unit ?? this.unit,
      dailyAmount: dailyAmount ?? this.dailyAmount,
      khatmaDays: khatmaDays ?? this.khatmaDays,
      cursorPage: cursorPage ?? this.cursorPage,
      previousCursorPage:
          clearPreviousCursor ? null : (previousCursorPage ?? this.previousCursorPage),
      reminderEnabled: reminderEnabled ?? this.reminderEnabled,
      reminderHour: reminderHour ?? this.reminderHour,
      reminderMinute: reminderMinute ?? this.reminderMinute,
      doneDays: doneDays ?? this.doneDays,
      kids: kids ?? this.kids,
    );
  }

  Map<String, dynamic> toJson() => {
        'enabled': enabled,
        'unit': unit,
        'dailyAmount': dailyAmount,
        'khatmaDays': khatmaDays,
        'cursorPage': cursorPage,
        'previousCursorPage': previousCursorPage,
        'reminderEnabled': reminderEnabled,
        'reminderHour': reminderHour,
        'reminderMinute': reminderMinute,
        'doneDays': doneDays,
        'kids': kids.map((k) => k.toJson()).toList(),
      };

  static QuranWird fromJson(dynamic raw) {
    if (raw is! Map) return const QuranWird();
    final json = Map<String, dynamic>.from(raw);
    return QuranWird(
      enabled: json['enabled'] as bool? ?? false,
      unit: (json['unit'] ?? unitPages).toString() == unitJuz ? unitJuz : unitPages,
      dailyAmount: (json['dailyAmount'] as num?)?.toInt() ?? 5,
      khatmaDays: (json['khatmaDays'] as num?)?.toInt() ?? 60,
      cursorPage: (json['cursorPage'] as num?)?.toInt() ?? 1,
      previousCursorPage: (json['previousCursorPage'] as num?)?.toInt(),
      reminderEnabled: json['reminderEnabled'] as bool? ?? true,
      reminderHour: (json['reminderHour'] as num?)?.toInt() ?? 20,
      reminderMinute: (json['reminderMinute'] as num?)?.toInt() ?? 0,
      doneDays: (json['doneDays'] as List?)?.map((e) => e.toString()).toList() ??
          const [],
      kids: KidWird.listFromJson(json['kids']),
    );
  }
}
