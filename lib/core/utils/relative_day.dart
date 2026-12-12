/// اليوم من كلام المستخدم، مش من رد الموديل.
///
/// "صرفت ٢٠٠ امبارح" لازم يتسجل يوم امبارح. قبل كده الموديل مكنش عنده
/// "امبارح" في قايمة الأيام النسبية، وكان بيرجّع النهاردة، والتطبيق كان
/// بياخد كلامه ويسكت. القاعدة هنا: اللي المستخدم قاله هو اللي يتسجل.
library;

/// الأيام اللي بنعرف نحوّلها لتاريخ محدد.
enum RelativeDayKind {
  today,
  yesterday,
  dayBeforeYesterday,
  tomorrow,
  dayAfterTomorrow,
}

const Map<String, RelativeDayKind> _twoWordDays = <String, RelativeDayKind>{
  'اول امس': RelativeDayKind.dayBeforeYesterday,
  'اول امبارح': RelativeDayKind.dayBeforeYesterday,
  'قبل امس': RelativeDayKind.dayBeforeYesterday,
  'قبل امبارح': RelativeDayKind.dayBeforeYesterday,
  'بعد بكره': RelativeDayKind.dayAfterTomorrow,
  'بعد غدا': RelativeDayKind.dayAfterTomorrow,
};

const Map<String, RelativeDayKind> _oneWordDays = <String, RelativeDayKind>{
  'امبارح': RelativeDayKind.yesterday,
  'امس': RelativeDayKind.yesterday,
  'البارحه': RelativeDayKind.yesterday,
  'النهارده': RelativeDayKind.today,
  'اليوم': RelativeDayKind.today,
  'بكره': RelativeDayKind.tomorrow,
  'غدا': RelativeDayKind.tomorrow,
};

/// كلام فيه يوم بنقدر نحدده، بس محتاج سؤال: أسبوع، شهر، سنة، اسم شهر،
/// أو يوم في الأسبوع. بنسأل بدل ما نخمّن يوم من عندنا.
const Set<String> _unresolvedDayTokens = <String>{
  'الاسبوع',
  'اسبوع',
  'الاسبوعين',
  'الشهر',
  'شهر',
  'الشهرين',
  'السنه',
  'سنه',
  'العام',
  'يناير',
  'فبراير',
  'مارس',
  'ابريل',
  'مايو',
  'يونيو',
  'يوليو',
  'اغسطس',
  'سبتمبر',
  'اكتوبر',
  'نوفمبر',
  'ديسمبر',
  'السبت',
  'الاحد',
  'الاتنين',
  'الاثنين',
  'الثلاث',
  'الثلاثاء',
  'الاربع',
  'الاربعاء',
  'الخميس',
  'الجمعه',
};

/// بيوحّد شكل الكلمة قبل المقارنة: تشكيل، أ/إ/آ، ى، ة.
String normalizeDayText(String text) {
  var out = text;
  out = out.replaceAll(RegExp(r'[\u064B-\u0652\u0640]'), '');
  out = out.replaceAll(RegExp('[أإآ]'), 'ا');
  out = out.replaceAll('ى', 'ي');
  out = out.replaceAll('ة', 'ه');
  out = out.replaceAll(RegExp(r'\s+'), ' ');
  return out.trim();
}

List<String> _tokens(String text) =>
    normalizeDayText(text).split(' ').where((t) => t.isNotEmpty).toList();

/// كل الأيام المذكورة في الكلام. "اول امبارح" بيتحسب يوم واحد مش اتنين.
List<RelativeDayKind> relativeDaysIn(String text) {
  final tokens = _tokens(text);
  final found = <RelativeDayKind>[];
  final used = <int>{};
  for (var i = 0; i < tokens.length - 1; i++) {
    if (used.contains(i) || used.contains(i + 1)) continue;
    final kind = _twoWordDays['${tokens[i]} ${tokens[i + 1]}'];
    if (kind != null) {
      found.add(kind);
      used
        ..add(i)
        ..add(i + 1);
    }
  }
  for (var i = 0; i < tokens.length; i++) {
    if (used.contains(i)) continue;
    final kind = _oneWordDays[tokens[i]];
    if (kind != null) found.add(kind);
  }
  return found;
}

/// اليوم اللي الكلام بيقصده، أو null لو مفيش يوم واضح.
/// كلام فيه أكتر من يوم مختلف ("امبارح و٥٠ النهاردة") بيرجع null: بنسيب
/// كل بند على حاله بدل ما نطبّق يوم واحد على الكل.
RelativeDayKind? detectRelativeDay(String text) {
  final kinds = relativeDaysIn(text).toSet();
  if (kinds.length != 1) return null;
  return kinds.first;
}

/// تاريخ بنفس ساعة المرجع، على اليوم اللي الكلام قاله.
DateTime? resolveRelativeDay(String text, {required DateTime now}) {
  final kind = detectRelativeDay(text);
  if (kind == null) {
    // "يوم 15": يوم الشهر نفسه — الشهر ده لو لسه جاي، وإلا اللي بعده.
    final dom = RegExp(r'(?:يوم|في يوم)\s*(\d{1,2})(?!\s*[:.])').firstMatch(text);
    if (dom != null) {
      final d = int.tryParse(dom.group(1) ?? '') ?? 0;
      if (d >= 1 && d <= 31) {
        final today = DateTime(now.year, now.month, now.day);
        var at = DateTime(now.year, now.month,
            d.clamp(1, DateTime(now.year, now.month + 1, 0).day),
            now.hour, now.minute, now.second);
        if (at.isBefore(today)) {
          at = DateTime(now.year, now.month + 1,
              d.clamp(1, DateTime(now.year, now.month + 2, 0).day),
              now.hour, now.minute, now.second);
        }
        return at;
      }
    }
    return null;
  }
  int shift;
  switch (kind) {
    case RelativeDayKind.yesterday:
      shift = -1;
      break;
    case RelativeDayKind.dayBeforeYesterday:
      shift = -2;
      break;
    case RelativeDayKind.tomorrow:
      shift = 1;
      break;
    case RelativeDayKind.dayAfterTomorrow:
      shift = 2;
      break;
    case RelativeDayKind.today:
      shift = 0;
      break;
  }
  return DateTime(now.year, now.month, now.day + shift, now.hour, now.minute, now.second);
}

/// كلام فيه إشارة ليوم مش بنعرف نحدده بالظبط، فلازم نسأل.
bool hasUnresolvedDayExpression(String text) {
  final resolved = relativeDaysIn(text);
  if (resolved.isNotEmpty) return false;
  return _tokens(text).any(_unresolvedDayTokens.contains);
}
