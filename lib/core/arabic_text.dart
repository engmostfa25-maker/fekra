/// تنضيف نص عربي للعرض على الشاشة.
///
/// نص المصحف والأذكار جاي من المصدر بعلامات وقف وزخارف (۞ ۖ ۚ ۩ وغيرها).
/// العلامات دي مش موجودة في خط النسخ اللي مع التطبيق، فبتطلع نجوم أو مربعات
/// على الشاشة. بنشيلها وقت التحميل وبنسيب الحروف والتشكيل.
library;

/// علامات الوقف والزخارف في النص القرآني.
const String kQuranMarks =
    '\u06D6\u06D7\u06D8\u06D9\u06DA\u06DB\u06DC\u06DD\u06DE'
    '\u06DF\u06E0\u06E1\u06E2\u06E3\u06E4\u06E5\u06E6\u06E7'
    '\u06E8\u06E9\u06EA\u06EB\u06EC\u06ED';

/// بيشيل علامات الوقف والزخارف من نص الآية.
///
/// التشكيل (الفتحة والضمة والشدة والمد) بيفضل زي ما هو.
final Set<int> _quranMarkSet = kQuranMarks.runes.toSet();

String cleanQuranText(String input) {
  final out = StringBuffer();
  for (final rune in input.runes) {
    if (_quranMarkSet.contains(rune)) continue;
    out.writeCharCode(rune);
  }
  return out.toString().replaceAll(RegExp(r'[ ]{2,}'), ' ').trim();
}

/// نفس الحكاية للأذكار: المصدر بيستخدم * كعلامة حاشية، وبنشيلها.
String cleanAzkarText(String input) =>
    input.replaceAll('*', ' ').replaceAll(RegExp(r'[ ]{2,}'), ' ').trim();
