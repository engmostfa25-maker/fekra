// الأرقام زي ما بتتقال: "خمسين"، "ألفين ومية"، "تلات تلاف"، "مية وعشرين".
//
// بنحوّلها لأرقام قبل أي قراءة، عشان كل اللي بيقرا مبلغ أو يوم أو ساعة
// يشتغل على شكل واحد. اللي مش رقم بيفضل زي ما هو.
library;

const Map<String, int> _ones = {
  'صفر': 0, 'واحد': 1, 'واحدة': 1, 'اتنين': 2, 'اثنين': 2, 'تنين': 2,
  'تلاتة': 3, 'تلات': 3, 'ثلاثة': 3, 'تلاته': 3,
  'اربعة': 4, 'أربعة': 4, 'اربعه': 4, 'أربعه': 4,
  'خمسة': 5, 'خمسه': 5, 'ستة': 6, 'سته': 6,
  'سبعة': 7, 'سبعه': 7, 'تمانية': 8, 'تمانيه': 8, 'ثمانية': 8,
  'تسعة': 9, 'تسعه': 9, 'عشرة': 10, 'عشره': 10,
  // من غير التاء: "خمس مية" = 500، "سبع تلاف" = 7000.
  'خمس': 5, 'ست': 6, 'سبع': 7, 'تمن': 8, 'تسع': 9, 'اربع': 4,
};

const Map<String, int> _tens = {
  'عشرين': 20, 'عشرون': 20,
  'تلاتين': 30, 'ثلاثين': 30, 'تلاتون': 30,
  'اربعين': 40, 'أربعين': 40,
  'خمسين': 50, 'خمسون': 50,
  'ستين': 60, 'ستون': 60,
  'سبعين': 70, 'سبعون': 70,
  'تمانين': 80, 'ثمانين': 80,
  'تسعين': 90, 'تسعون': 90,
};

const Map<String, int> _hundreds = {
  'مية': 100, 'ميه': 100, 'مائة': 100, 'مئة': 100,
  'ميتين': 200, 'مئتين': 200,
  'تلتمية': 300, 'تلتميه': 300, 'ثلاثمية': 300, 'ثلاثمائة': 300,
  'ربعمية': 400, 'ربعميه': 400, 'اربعمية': 400, 'أربعمائة': 400,
  'خمسمية': 500, 'خمسميه': 500, 'خمسمائة': 500,
  'ستمية': 600, 'ستميه': 600, 'ستمائة': 600,
  'سبعمية': 700, 'سبعميه': 700, 'سبعمائة': 700,
  'تمنمية': 800, 'تمنميه': 800, 'ثمانمائة': 800,
  'تسعمية': 900, 'تسعميه': 900, 'تسعمائة': 900,
};

const Map<String, int> _thousands = {
  'ألف': 1000, 'الف': 1000, 'ألفين': 2000, 'الفين': 2000,
};

const List<String> _thousandPlurals = ['تلاف', 'آلاف', 'الاف', 'ألاف'];
const List<String> _millionWords = ['مليون', 'مليونين'];

bool _isNumberWord(String w) =>
    _ones.containsKey(w) ||
    _tens.containsKey(w) ||
    _hundreds.containsKey(w) ||
    _thousands.containsKey(w) ||
    _millionWords.contains(w);

int? _valueOf(String w) =>
    _ones[w] ?? _tens[w] ?? _hundreds[w] ?? _thousands[w];

/// أرقام عربية-هندية (٢٠) لنفس الرقم المكتوب بالإنجليزي (20).
String _asciiDigits(String w) {
  const map = {'٠':'0','١':'1','٢':'2','٣':'3','٤':'4','٥':'5','٦':'6','٧':'7','٨':'8','٩':'9'};
  final b = StringBuffer();
  for (final ch in w.split('')) {
    b.write(map[ch] ?? ch);
  }
  return b.toString();
}

const List<String> _thousandSuffix = ['ألف', 'الف', 'تلاف', 'آلاف', 'الاف', 'ك'];
const List<String> _millionSuffix = ['مليون', 'مليونين'];

/// "20 الف" و"٥ ك" و"3 مليون": رقم مكتوب وراه وحدة. الرقم بيتضرب، مش بيتقري
/// لوحده — ده اللي كان بيخلّي "20 الف" تبقى ٢٠ جنيه.
List<String> _multiplyWrittenNumbers(List<String> words) {
  final out = <String>[];
  for (var i = 0; i < words.length; i++) {
    final w = words[i];
    // "نص مليون" = 500000، "ربع مليون" = 250000، "نص الف" = 500.
    final fraction = w == 'نص' ? 0.5 : (w == 'ربع' ? 0.25 : null);
    if (fraction != null && i + 1 < words.length) {
      final next = words[i + 1];
      if (_millionSuffix.contains(next) || _thousandSuffix.contains(next)) {
        final base = _millionSuffix.contains(next) ? 1000000 : 1000;
        out.add('${(fraction * base).round()}');
        i++;
        continue;
      }
    }
    final n = int.tryParse(_asciiDigits(w));
    if (n != null && i + 1 < words.length) {
      final next = words[i + 1];
      if (_thousandSuffix.contains(next)) {
        out.add('${n * 1000}');
        i++;
        continue;
      }
      if (_millionSuffix.contains(next)) {
        out.add('${n * 1000000}');
        i++;
        continue;
      }
    }
    out.add(w);
  }
  return out;
}

/// بيحوّل كل رقم منطوق في النص لرقمه، وبيسيب باقي الكلام زي ما هو.
///
/// "خمسة وتلاتين" -> 35، "مية وعشرين" -> 120، "ألفين ومية" -> 2100،
/// "تلات تلاف" -> 3000، "١٢ ونص" بيسيبها للنص (نص مش رقم هنا).
String digitsForSpokenNumbers(String input) {
  final words = _multiplyWrittenNumbers(input.split(RegExp(r'\s+')));
  final out = <String>[];
  var i = 0;
  while (i < words.length) {
    final w = words[i];
    final wBare = (w.length > 1 && w.startsWith('و') && _isNumberWord(w.substring(1)))
        ? w.substring(1)
        : w;
    if (!_isNumberWord(wBare) && !_millionWords.contains(wBare)) {
      out.add(w);
      i++;
      continue;
    }
    // مجموعة رقم واحد: كلمات أرقام متتالية، وبينها "و" ممكنة.
    var total = 0;
    var started = false;
    var connectorFirst = false;
    var pendingThousand = 0;
    while (i < words.length) {
      var token = words[i];
      var connector = false;
      if (token == 'و' && i + 1 < words.length && _isNumberWord(words[i + 1])) {
        connector = true;
        i++;
        token = words[i];
      } else if (token.length > 1 &&
          token.startsWith('و') &&
          _isNumberWord(token.substring(1))) {
        connector = true;
        token = token.substring(1);
      }
      if (connector && !started) connectorFirst = true;
      if (!_isNumberWord(token)) break;
      // "خمسة الف": الوحدة بتيجي ورا الرقم من غير واو، وبتضربه مش تقطعه.
      final unitAfter = _thousands.containsKey(token) || _millionWords.contains(token);
      if (started && !connector && !unitAfter) break;
      started = true;

      final v = _valueOf(token);
      // "خمسة عشر" = 15، و"خمس مية" = 500: رقم صغير وراه كلمة بتكمّله.
      if (v != null && v >= 3 && v <= 9 && i + 1 < words.length) {
        final next = words[i + 1];
        if (next == 'عشر' || next == 'عشرة') {
          total += v + 10;
          i += 2;
          continue;
        }
        if ((next == 'مية' || next == 'ميه' || next == 'مائة' || next == 'مئة') &&
            v >= 2) {
          total += v * 100;
          i += 2;
          continue;
        }
      }
      if (v != null) {
        if (_thousands.containsKey(token)) {
          // "خمسة الف" = ٥٠٠٠: رقم متجمّع قبله، والوحدة بتضربه.
          if (total > 0) {
            pendingThousand += total * v;
            total = 0;
            i++;
            continue;
          }
          pendingThousand += v;
        } else {
          total += v;
        }
        i++;
        // "تلات تلاف" = 3 * 1000
        if (i < words.length && _thousandPlurals.contains(words[i])) {
          final n = total == 0 ? 1 : total;
          pendingThousand += n * 1000;
          total = 0;
          i++;
        }
        continue;
      }
      if (_millionWords.contains(token)) {
        final n = total == 0 ? 1 : total;
        total = 0;
        pendingThousand += n * 1000000;
        i++;
        continue;
      }
      break;
    }
    final value = pendingThousand + total;
    if (!started) {
      out.add(w);
      i++;
      continue;
    }
    // "2000 ومية": رقم مكتوب وراه كلمة بتكمّله. بنجمعهم بدل ما نسيب رقمين.
    final last = out.isEmpty ? '' : out.last;
    final lastDigit = int.tryParse(last);
    if (connectorFirst &&
        lastDigit != null &&
        value < 1000 &&
        lastDigit >= 100) {
      out[out.length - 1] = '${lastDigit + value}';
    } else {
      out.add('$value');
    }
  }
  return out.join(' ');
}
