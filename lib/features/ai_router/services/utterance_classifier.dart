import '../../../../models/fekra_models.dart';

/// نوع الكلام: صحه، عمل، دراسه، رفاهيه، أو مصلحه شخصيه.
///
/// الفكره إن التصنيف مايتسابش للموديل لوحده. الموديل بيرجع نص حر، ولو جه غامض
/// أو غلط (زي ما حوّل "عندي دكتور" لرفاهيه) التطبيق بيصنّف محليًا من الكلمات
/// نفسها. التصنيف ما بيكتبش حاجه ولا بيعمل حاجه: بيوصف بس.
enum UtteranceKind { medical, work, study, leisure, personal }

extension UtteranceKindInfo on UtteranceKind {
  String get arabicLabel => switch (this) {
        UtteranceKind.medical => 'صحة',
        UtteranceKind.work => 'عمل',
        UtteranceKind.study => 'دراسة',
        UtteranceKind.leisure => 'رفاهية',
        UtteranceKind.personal => 'شخصي',
      };

  /// الـ type اللي بيتحفظ في الأجندة، ولكل نوع لونه وأيقونته.
  EventType get eventType => switch (this) {
        UtteranceKind.work => EventType.work,
        UtteranceKind.study => EventType.skill,
        UtteranceKind.medical => EventType.medical,
        UtteranceKind.leisure => EventType.leisure,
        UtteranceKind.personal => EventType.personal,
      };
}

/// تفصيل الكلام: النوع، الوقت، المكان، والأشخاص.
class UtteranceParts {
  final UtteranceKind kind;
  final String? timePhrase;
  final String? place;
  final String? people;
  final Map<UtteranceKind, int> scores;

  const UtteranceParts({
    required this.kind,
    this.timePhrase,
    this.place,
    this.people,
    this.scores = const {},
  });

  @override
  String toString() =>
      'UtteranceParts(kind: ${kind.name}, time: $timePhrase, place: $place, people: $people)';
}

/// جداول الكلمات. المفاتيح بتتقارن بعد [normalizeArabic]، فالألف والهمزه
/// والهاء والتاء المربوطه مش بتفرق.
const Map<UtteranceKind, List<String>> kUtteranceKeywords = {
  UtteranceKind.medical: [
    'دكتور', 'دكتوره', 'دكتورة', 'طبيب', 'طبيبه', 'عياده', 'عيادة', 'مستشفي',
    'مستشفيات', 'مستوصف', 'كشف', 'دوا', 'دواء', 'روشته', 'روشتة', 'وصفه',
    'تحليل', 'تحاليل', 'اشعه', 'اشعة', 'عمليه', 'عملية', 'جبس', 'حقنه',
    'تطعيم', 'اسنان', 'سنان', 'عيون', 'جلديه', 'باطنيه', 'قلب', 'صيدليه',
    'صيدلية', 'تمريض', 'ممرض', 'عيادات', 'تامين صحي', 'مريض', 'مستشفي',
    'dentist', 'doctor', 'clinic', 'hospital', 'lab',
  ],
  UtteranceKind.work: [
    'شغل', 'شغلانه', 'شغلانة', 'شغلي', 'اجتماع', 'ميتنج', 'ميتينج', 'مقابله',
    'مقابلة', 'انترفيو', 'تسليم', 'ديدلاين', 'مدير', 'مديره', 'شركه', 'شركة',
    'مكتب', 'بريزنتيشن', 'عرض', 'تقرير', 'اوفر تايم', 'ورديه', 'شيفت',
    'وظيفه', 'وظيفة', 'كلاينت', 'عميل', 'مشروع', 'فريلانس', 'بيزنس',
    'كونفرانس', 'كول', 'عمل', 'شغله', 'مكالمه شغل', 'بوس', 'team', 'meeting', 'shift',
    'deadline', 'client', 'interview', 'work',
  ],
  UtteranceKind.study: [
    'مذاكره', 'مذاكرة', 'ذاكر', 'محاضره', 'محاضرة', 'امتحان', 'امتحانات',
    'حصه', 'حصة', 'كورس', 'درس', 'دروس', 'كليه', 'كلية', 'جامعه', 'جامعة',
    'سكشن', 'لاب', 'واجب', 'اسايمنت', 'بحث', 'ترم', 'معيد', 'دكتوراه',
    'ماجستير', 'كتاب', 'مدرسه', 'مدرسة', 'ثانويه', 'ريفجن', 'ريفجن',
    'كويز', 'سيمينار', 'دراسه', 'دراسة', 'exam', 'lecture', 'course', 'study',
  ],
  UtteranceKind.leisure: [
    'كوره', 'كورة', 'ماتش', 'جيم', 'رياضه', 'رياضة', 'تمرين', 'قهوه', 'قهوة',
    'قعده', 'قعدة', 'خروجه', 'خروجة', 'سينما', 'فيلم', 'مسلسل', 'بارك',
    'حديقه', 'حديقة', 'بلايستيشن', 'بلاي ستيشن', 'بلايستشن', 'سفر', 'مصيف',
    'بحر', 'رحله', 'رحلة', 'حفله', 'حفلة', 'مطعم', 'عشاء', 'غدا', 'غداء',
    'فطار', 'كافيه', 'كافي', 'شيشه', 'نادي', 'بلياردو', 'بولينج', 'تنس',
    'سباحه', 'مشي', 'فسح', 'لعب', 'العاب', 'خروج', 'gym', 'match', 'cinema',
    'game', 'football',
  ],
  UtteranceKind.personal: [
    'مشوار', 'سوبر ماركت', 'بقاله', 'بقالة', 'تسوق', 'شرا', 'فاتوره',
    'فاتورة', 'بنك', 'مكتب بريد', 'مواصلات', 'غسيل', 'حلاق', 'كوافير',
    'رخصه', 'رخصة', 'تجديد', 'شهاده', 'شهادة', 'ورق', 'مصلحه', 'مصلحة',
    'زياره', 'زيارة', 'اهل', 'عيله', 'عيلة', 'بيت', 'شقه', 'شقة', 'ايجار',
    'errand', 'bank', 'shopping',
  ],
};

/// ترتيب الحسم عند التعادل. الصحه الأوله عشان أوحش غلطه هي إن دكتور
/// يتسجل رفاهيه.
const List<UtteranceKind> _precedence = [
  UtteranceKind.medical,
  UtteranceKind.work,
  UtteranceKind.study,
  UtteranceKind.leisure,
  UtteranceKind.personal,
];

String normalizeArabic(String input) {
  var s = input;
  s = s.replaceAll(RegExp(r'[\u064B-\u065F\u0670\u0640]'), ''); // تشكيل وتطويل
  s = s.replaceAll(RegExp('[أإآٱ]'), 'ا');
  s = s.replaceAll('ى', 'ي');
  s = s.replaceAll('ة', 'ه');
  s = s.replaceAll('ؤ', 'و');
  s = s.replaceAll('ئ', 'ي');
  s = s.toLowerCase();
  s = s.replaceAll(RegExp(r'[^\w\s\u0600-\u06FF]'), ' ');
  return s.replaceAll(RegExp(r'\s+'), ' ').trim();
}

/// بيصنّف النص من كلماته. بيرجع personal لو مفيش أي كلمه معروفه.
UtteranceKind classifyUtterance(String text, {UtteranceKind? modelHint}) {
  final scores = scoreUtterance(text);
  final best = _bestOf(scores);
  // لو التطبيق لقي دليل واضح، هو اللي يحكم. الموديل بيستخدم بس لما
  // النص مايقولش حاجه والتطبيق رجع personal.
  if (best != UtteranceKind.personal) return best;
  return modelHint ?? UtteranceKind.personal;
}

final Map<UtteranceKind, List<String>> _normalizedKeywords = {
  for (final entry in kUtteranceKeywords.entries)
    entry.key: {
      for (final w in entry.value.map(normalizeArabic))
        if (w.isNotEmpty) w,
    }.toList(),
};

Map<UtteranceKind, int> scoreUtterance(String text) {
  final n = ' ${normalizeArabic(text)} ';
  final scores = <UtteranceKind, int>{};
  for (final entry in _normalizedKeywords.entries) {
    var score = 0;
    for (final w in entry.value) {
      final pattern = RegExp('(^|\\s)(و|ف|ب|ل|ال|وال|بال|لل)?$w(\\s|\$)');
      if (pattern.hasMatch(n)) score += w.contains(' ') ? 2 : 1;
    }
    if (score > 0) scores[entry.key] = score;
  }
  return scores;
}

UtteranceKind _bestOf(Map<UtteranceKind, int> scores) {
  var best = UtteranceKind.personal;
  var bestScore = 0;
  for (final kind in _precedence) {
    final s = scores[kind] ?? 0;
    if (s > bestScore) {
      bestScore = s;
      best = kind;
    }
  }
  return best;
}

const List<String> _weekdays = [
  'السبت', 'الاحد', 'الاتنين', 'التلات', 'الاربع', 'الخميس', 'الجمعه',
];

final RegExp _timePattern = RegExp(
  r'(الساعه\s*\d{1,2}(:\d{2})?\s*(ص|م|صباح|مساء|العصر|الظهر|بالليل)?'
  r'|بكره|بكره الصبح|النهارده|دلوقتي|حالا|بعد\s+\d+\s*(دقيقه|ساعه|يوم)'
  r'|يوم\s+(السبت|الاحد|الاتنين|التلات|الاربع|الخميس|الجمعه)'
  r'|الاسبوع الجاي|الشهر الجاي)',
);

final RegExp _placePattern = RegExp(
  r'(?:في|فى|عند|جوه|جنب|قريب من|على)\s+([^\s،,.!؟]{2,}(?:\s+[^\s،,.!؟]{2,}){0,2})',
);

final RegExp _peoplePattern = RegExp(
  r'(?:مع|معايا|ويا)\s+([^\s،,.!؟]{2,}(?:\s+[^\s،,.!؟]{2,}){0,2})',
);

/// بيفصل الجمله لأجزاء قبل أي قرار: النوع، الوقت، المكان، الناس.
UtteranceParts decomposeUtterance(String text, {UtteranceKind? modelHint}) {
  final n = normalizeArabic(text);
  String? grab(RegExp re) {
    final m = re.firstMatch(n);
    if (m == null) return null;
    return (m.groupCount >= 1 ? m.group(1) : m.group(0))?.trim();
  }

  var place = grab(_placePattern);
  // مابنسبش كلمة وقت تتسجل كمكان
  if (place != null && _timePattern.hasMatch(place)) place = null;

  return UtteranceParts(
    kind: classifyUtterance(text, modelHint: modelHint),
    timePhrase: grab(_timePattern),
    place: place,
    people: grab(_peoplePattern),
    scores: scoreUtterance(text),
  );
}

/// بيحوّل تصنيف محفوظ (أو عنوان حدث) لنوع الحدث في الأجندة.
///
/// التصنيفات القديمة (appointment/class_lesson/study_session/career_skill/
/// general) مالهاش مقابل مباشر، فبنتعامل معاها كتلميح ونصنّف من الكلمات.
/// كده "موعد دكتور" بيتحول صحة و"كورة" بيتحول رفاهية بدل ما الاتنين
/// يبقوا نفس الحاجة.
EventType eventTypeForStored(String category, {String title = ''}) {
  switch (category) {
    case 'medical':
      return EventType.medical;
    case 'leisure':
      return EventType.leisure;
    case 'work':
      return EventType.work;
    case 'skill':
      return EventType.skill;
    case 'finance':
      return EventType.finance;
    case 'personal':
      return EventType.personal;
  }
  final UtteranceKind? hint = switch (category) {
    'career_skill' => UtteranceKind.study,
    'class_lesson' => UtteranceKind.study,
    'study_session' => UtteranceKind.study,
    _ => null,
  };
  final kind = classifyUtterance(title.isEmpty ? category : title, modelHint: hint);
  return kind.eventType;
}
