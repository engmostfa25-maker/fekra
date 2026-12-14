/// On-device "layer 0": scripted replies and command hand-offs with no network
/// and no model tokens. Runs before the server for every message.
///
/// Query rules mirror supabase/functions/companion-chat/index.ts (keep in
/// sync). Command rules (appointments, reminders, gam'eya, expenses, income)
/// hand the original text to the confirm sheet, whose local parser does the
/// real extraction. Anything unmatched returns null and goes to the model.
/// Pure Dart, no I/O.

import '../../../core/utils/arabic_numbers.dart';
import 'chat_intent.dart';
import '../../../core/utils/time_format.dart';
import '../../../core/utils/iso_time.dart';
import 'money_verdict.dart';
import 'pending_proposal.dart';

class OfflineReply {
  final String reply;
  final String actionText;
  const OfflineReply(this.reply, this.actionText);
}

const _arDigits = '٠١٢٣٤٥٦٧٨٩';

String _normalize(String s) {
  final b = StringBuffer();
  for (final r in s.runes) {
    final c = String.fromCharCode(r);
    final i = _arDigits.indexOf(c);
    b.write(i >= 0 ? '$i' : c);
  }
  // "50,000" / "50،000" -> "50000" (thousands separators)
  return b.toString().replaceAllMapped(
      RegExp(r'(\d{1,3})(?:[,،](\d{3}))+'),
      (m) => m.group(0)!.replaceAll(RegExp(r'[,،]'), ''));
}

OfflineReply? offlineLayer0(String raw, Map<String, dynamic> ctx) {
  final text = digitsForSpokenNumbers(_normalize(raw.trim()));
  if (text.isEmpty) return null;
  double? num0(Object? v) => v is num ? v.toDouble() : double.tryParse('${v ?? ''}');
  String egp(double n) => '${n.round()} جنيه';
  final first = (ctx['first_name'] ?? '').toString().trim();
  final name0 = first.isEmpty ? 'يا صاحبي' : first;
  // الساعة مش مبلغ: "12:00" و"الساعة 12" بتتشال قبل ما نقرا أي رقم كمبلغ.
  final moneyText = text
      .replaceAll(RegExp(r'\d{1,2}\s*[:٫]\s*\d{2}'), ' ')
      .replaceAll(RegExp(r'(?:الساعة|الساعه|الساعة)\s*\d{1,2}'), ' ');
  // "دفعت ألف ومية" من غير رقم: الكلام نفسه فيه المبلغ.
  double? wordAmount() {
    var total = 0.0;
    var found = false;
    final words = <String, double>{
      'مليون': 1000000,
      'ألفين': 2000,
      'الفين': 2000,
      'ألف': 1000,
      'الف': 1000,
      'مية': 100,
      'مائة': 100,
      'ميه': 100,
      'ميتين': 200,
      'مئتين': 200,
    };
    for (final entry in words.entries) {
      if (RegExp('(?:^|\\s)و?${RegExp.escape(entry.key)}(?:\\s|\$)').hasMatch(text)) {
        total += entry.value;
        found = true;
      }
    }
    return found && total > 0 ? total : null;
  }

  final m = RegExp(r'(\d+(?:\.\d+)?)').firstMatch(moneyText.replaceAll(RegExp(r'(?<=\d),(?=\d)'), '.'));
  final amount = m == null ? wordAmount() : double.tryParse(m.group(1)!);
  final hasQ = RegExp(r'[؟?]').hasMatch(text);
  bool has(String p) => RegExp(p).hasMatch(text);
  // حدود الكلمة العربية: «كام» جوه «كاميرات» مش سؤال عن مبلغ. المطابقة من غير
  // حدود كانت بتخلي «سجل 100 جنيه شغل كاميرات ايراد» يتقرا سؤال عن شخص.
  bool hasWord(String p) =>
      RegExp('(?<![\\u0621-\\u064A])(?:$p)(?![\\u0621-\\u064A])')
          .hasMatch(text);
  String amt(double a) => a == a.roundToDouble() ? '${a.round()}' : '$a';
  // اليوم اللي قاله، عشان ما يضيعش في إعادة الصياغة: "يوم 15"، "امبارح".
  String dayPhrase() {
    final m = RegExp(
            r'(?:يوم\s*\d{1,2}|امبارح|أمس|النهارده|النهاردة|بكرة|بكره)')
        .firstMatch(text);
    return m?.group(0) ?? '';
  }

  // العملة زي ما قالها، مش جنيه على طول.
  String currencyWord() {
    if (has(r'(دولار|dollar|usd)')) return 'دولار';
    if (has(r'(ريال|riyal|sar)')) return 'ريال';
    if (has(r'(يورو|euro|eur)')) return 'يورو';
    if (has(r'(درهم|aed)')) return 'درهم';
    return 'جنيه';
  }
  String topCat() {
    final cats = ctx['top_categories_this_month'];
    return (cats is List && cats.isNotEmpty && cats.first is Map)
        ? (cats.first as Map)['category']?.toString() ?? ''
        : '';
  }

  // مفيش قص: مونولوج طويل بيتقطع يعني نية ضاعت. الشيت بيتعامل مع الطول.
  OfflineReply handOff(String reply) => OfflineReply(reply, text);

  // Open advice / planning goes to the model.
  final advice = has(
      r'(رأيك|رايك|نصيحة|انصحني|خطة|قرار|محتار|إزاي أ|ازاي ا|أحوش|احوش|أوفر|اوفر|ميزانية|استثمر|نظم|نظّم|رتب يومي|جدول يومي|جدولة|فوايد|فوائد|مميزات)');
  final spendVerb = has(r'(صرفت|دفعت|اشتريت)');

  // فيه حاجة تتنفذ في نفس الرسالة؟ ساعتها السؤال مابيلغيش الأمر.
  // فعل فلوس لوحده مش دليل: "صرفت كام النهارده" سؤال. لازم رقم معاه.
  final hasNumber = RegExp(r'\d+(?:[.,]\d+)?').hasMatch(text);
  final hasActionIntent =
      (hasNumber &&
          (spendVerb ||
              has(r'(قبضت|دخل|رجعت|خدت|أخدت|أديت|اديت|سلفت|استلفت|دفعت)'))) ||
      has(r'(فكرني|فكّرني|ذكرني|ذكّرني)') ||
      has(r'(موعد|ميعاد|دكتور|حجز|حقنة|حقنه|اجتماع|امتحان|مشوار|درس|حصة|حصه|تحليل|دواء)');

  // أمر كتابة صريح (فعل تسجيل + رقم): الجملة دي بتتسجل، ومابتدخلش على أي فرع
  // من فروع الأسئلة تحت، مهما كان فيها كلمة بتشبه كلمة سؤال.
  final writeCommand = classifyChatIntent(text) == ChatIntent.command;

  // ---- "أنا مزنوق": الأرقام هي اللي تحكم، مش الكلام ----
  // ما نهوّلش وما نلطّفش: لو الأرقام فيها نقص بنقوله بأجزائه، ولو سليمة
  // بنقول إنها مش بتقول كده، وبنعرض الحساب.
  if (has(r'(مزنوق|مزنوقه|مزنوقة|مفلس|مش لاحق|مش لاحقة|مفيش معايا|مش معايا فلوس|الحال واقف|قافل معايا|مش عارف أصرف|مش عارف اصرف)')) {
    return OfflineReply(moneyVerdict(ctx).sentence, '');
  }

  // ---- Queries (answered from local data) ----
  if (has(r'(مصاريفي|مصاريفى|مصاريف الشهر|مصاريفى الشهر|مصاريفي الشهر)') &&
      has(r'(كام|قد إيه|قد ايه)')) {
    final spent = num0(ctx['spent_this_month']);
    final top = topCat();
    if (spent != null) {
      return OfflineReply(
          'صرفت ${egp(spent)} الشهر ده${top.isNotEmpty ? '، أغلبها $top' : ''}.', '');
    }
  } else if (!hasActionIntent &&
      has(r'(صرفت كام|كام النهارده|مصروفي النهارده|صرفت قد إيه|صرفت قد ايه)')) {
    final spent = num0(ctx['spent_today']);
    if (spent != null) return OfflineReply('صرفت ${egp(spent)} النهارده.', '');
  } else if (!hasActionIntent &&
      has(r'(فاضل كام|المتبقي|فاضل معايا|باقي كام|رصيدي|الرصيد)')) {
    final bal = num0(ctx['available_balance']);
    final days = num0(ctx['days_until_salary']);
    if (bal != null) {
      return OfflineReply(
          'فاضل معاك ${egp(bal)}${days != null ? ' لحد القبض (${days.round()} يوم)' : ''}.',
          '');
    }
  } else if (has(r'(ماشي إزاي|ماشى ازاى|ماشية إزاي|الشهر ده إزاي|الشهر ده ازاى)')) {
    final spent = num0(ctx['spent_this_month']);
    final bal = num0(ctx['available_balance']);
    final days = num0(ctx['days_until_salary']);
    final top = topCat();
    if (spent != null && bal != null) {
      return OfflineReply(
          'صرفت ${egp(spent)} الشهر ده${top.isNotEmpty ? '، أغلبها $top' : ''}. فاضل معاك ${egp(bal)}${days != null ? ' لحد القبض (${days.round()} يوم)' : ''}.',
          '');
    }
  } else if (has(r'(أكتر حاجة|اكتر حاجة|أكثر حاجة)') &&
      has(r'(بصرف|بصرف عليها|مصاريف|فلوس)')) {
    final top = topCat();
    if (top.isNotEmpty) {
      return OfflineReply('أكتر حاجة بصرف عليها الشهر ده: $top.', '');
    }
  } else if (has(r'(مواعيدي|عندي ايه النهارده|عندي إيه النهارده|عندي ايه بكرة|عندي إيه بكرة|عندي ايه بكره|عندي إيه بكره)')) {
    final ev = ctx['upcoming_events_7d'];
    if (ev is List) {
      final tomorrow = has(r'(بكرة|بكره)');
      final target = DateTime.now().add(Duration(days: tomorrow ? 1 : 0));
      final lines = <String>[];
      for (final e in ev) {
        if (e is! Map) continue;
        final d = parseIsoLocal(e['start']);
        if (d == null) continue;
        final same = (has(r'مواعيدي'))
            ? true
            : (d.year == target.year && d.month == target.month && d.day == target.day);
        if (!same) continue;
        final hh = fmtTime12(d);
        lines.add('$hh ${e['title']}');
      }
      if (lines.isEmpty) {
        return OfflineReply(
            has(r'مواعيدي') ? 'مفيش مواعيد في الأسبوع الجاي.' : 'مفيش مواعيد ${tomorrow ? 'بكرة' : 'النهارده'}.',
            '');
      }
      return OfflineReply(lines.take(8).join('\n'), '');
    }
  } else if (!writeCommand &&
      ctx['person_focus'] is Map &&
      hasWord(r'(كام|قد ايه|قد إيه|حساب|حسابه|حسابها|فلوس|مديون|عليه|عليها|ليا|ليك|بيننا|عند|عنده|عندها|بتاعه|بتاع|رصيد|فاضل|باقي)')) {
    // سؤال عن شخص واحد بالاسم: رد عنه هو بس، من غير أي حد تاني.
    final focus = ctx['person_focus'] as Map;
    if (focus['status'] == 'ambiguous') {
      final names = (focus['candidates'] as List? ?? const [])
          .map((e) => e.toString())
          .where((e) => e.trim().isNotEmpty)
          .toList();
      return OfflineReply(
          'عندك أكتر من حد بالاسم ده: ${names.join(' و ')}. تقصد مين؟', '');
    }
    final name = focus['name']?.toString() ?? '';
    final net = num0(focus['net_balance']) ?? 0;
    // سؤال "امتى": بنجاوب من الحركات نفسها بتاريخها، مش من الرصيد.
    if (has(r'(امتى|إمتى|امته|إمته|متى|تاريخ|اتسجل|متسجل|مسجلة|آخر حركة|اخر حركة)')) {
      final moves = (focus['movements'] as List? ?? const []).whereType<Map>().toList();
      if (moves.isNotEmpty) {
        final m = moves.first;
        final amount = num0(m['amount']) ?? 0;
        final date = m['date']?.toString() ?? '';
        final note = m['note']?.toString() ?? '';
        final what = note.isEmpty ? 'حركة بـ${egp(amount)}' : '$note بـ${egp(amount)}';
        return OfflineReply('آخر حركة مع $name: $what، بتاريخ $date.', '');
      }
    }
    if (net > 0) return OfflineReply('$name ليك عنده ${egp(net)}.', '');
    if (net < 0) return OfflineReply('$name عليك ليه ${egp(net.abs())}.', '');
    return OfflineReply('حساب $name متساوي، مفيش فلوس بينكم.', '');
  } else if (has(r'(عليا كام|مديون|ليا كام|حد مديونلي)') &&
      has(r'(كل|الحسابات|الناس|كلهم|دفتر|مين)') &&
      ctx['debts_user_owes'] is List) {
    final owe = (ctx['debts_user_owes'] as List).whereType<Map>().toList();
    final owed = (ctx['debts_owed_to_user'] as List? ?? const []).whereType<Map>().toList();
    String fmt(List<Map> l) => l.map((e) => '${e['person']} ${egp(num0(e['amount']) ?? 0)}').join('، ');
    final parts = <String>[];
    if (owe.isNotEmpty) parts.add('عليك: ${fmt(owe)}');
    if (owed.isNotEmpty) parts.add('ليك: ${fmt(owed)}');
    return OfflineReply(parts.isEmpty ? 'مفيش ديون متسجلة.' : '${parts.join('. ')}.', '');
  } else if (!hasActionIntent &&
      has(r'(فاضل كام يوم|باقي كام يوم|كام يوم للقبض|كام يوم على القبض)')) {
    final days = num0(ctx['days_until_salary']);
    if (days != null) return OfflineReply('فاضل ${days.round()} يوم على القبض.', '');
  } else if (!hasActionIntent &&
      has(r'(راتبي|مرتبي|الراتب|المرتب)') &&
      has(r'(كام|قد ايه|قد إيه)')) {
    final salary = num0(ctx['monthly_salary']);
    final free = num0(ctx['free_after_commitments']);
    if (salary != null) {
      return OfflineReply(
          'راتبك ${egp(salary)}${free != null ? '، وفاضل منه بعد الالتزامات ${egp(free)}' : ''}.',
          '');
    }
  } else if (has(r'(التزاماتي|الالتزامات|المصاريف الثابتة)') &&
      has(r'(كام|قد ايه|قد إيه)')) {
    final committed = num0(ctx['monthly_commitments_total']);
    if (committed != null) {
      return OfflineReply('التزاماتك الشهرية ${egp(committed)}.', '');
    }
  } else if (has(r'(اهدافي|أهدافي|هدفي|الاهداف|الأهداف)') && !advice) {
    final goals = ctx['goals'];
    if (goals is List && goals.isNotEmpty) {
      final lines = <String>[];
      for (final g in goals.take(3)) {
        if (g is! Map) continue;
        final title = g['title']?.toString() ?? '';
        final pct = num0(g['progress_percent']);
        if (title.isEmpty) continue;
        lines.add('$title${pct != null ? ' (${pct.round()}%)' : ''}');
      }
      if (lines.isNotEmpty) {
        return OfflineReply('أهدافك: ${lines.join('، ')}.', '');
      }
    }
  }

  // ---- Commands (handed to the confirm sheet, which parses locally) ----
  // "مش عارف" أو "؟" مش سبب كفاية عشان الكلام كله يروح للموديل: لو فيه حاجة
  // تتسجل في نفس الجملة، المحلل المحلي بيشوفها الأول.
  if ((hasQ || advice) && !hasActionIntent) return null;

  // Freelance project entry: needs a delivery time, otherwise ask for it.
  if (has(r'(مشروع|شغلة|شغلانة|عميل)') && has(r'(هسلم|هسلّم|أسلم|اسلم|تسليم)')) {
    if (!has(r'(بعد\s+(\d+|يومين|يوم|أسبوع|اسبوع|أسبوعين|اسبوعين|شهر|شهرين|بكر)|بكر[ةه]|يوم\s*\d)')) {
      return const OfflineReply(
          'هتسلم المشروع إمتى؟ قولي مثلاً: أخدت مشروع من العميل أحمد واستلمت 2000 جنيه وهسلم بعد 3 أيام.',
          '');
    }
    return handOff('تمام يا $name0، جهزت المشروع بالعميل والتسليم والدفعة. راجعه وأثبته.');
  }
  // Gam'eya / savings circle entry.
  if (has(r'(جمعية|جمعيه)') && amount != null) {
    if (spendVerb) return handOff('تمام يا $name0، جهزت تسجيل دفعة الجمعية. أثبتها؟');
    if (has(r'\d+\s*(شهر|شهور|أشهر|اشهر|شهرا)')) {
      return handOff('تمام يا $name0، جهزت الجمعية كالتزام شهري. راجعها وأثبتها.');
    }
    return const OfflineReply(
        'الجمعية هتبقى لكام شهر؟ ابعتلي المبلغ الشهري وعدد الشهور، مثلاً: جمعية 5000 جنيه 10 شهور.',
        '');
  }
  // Reminder: "فكرني أدفع الكهربا بكرة" فيه فعل فلوس جوه، بس اللي مطلوب
  // تذكير مش تسجيل مصروف. كلمة التذكير بتحكم.
  if (has(r'(فكرني|فكّرني|ذكرني|ذكّرني|افتكرني)')) {
    return handOff('تمام يا $name0، جهزته. أثبته؟');
  }
  // Appointment entry. الوقت مش شرط: لو قال "عندي دكتور" من غير وقت،
  // الشاشة بتسأل عن الناقص بدل ما الكلام يروح للموديل.
  final incomeWord = has(r'(قبضت|دخل|دخلت|وارد|إيراد|ايراد|جالي|جايلي|كسبت|اتحولي|بعتلي|رجعت|رجعلي|استرجعت)');
  final currencyWord_ = has(r'(جنيه|جنية|دولار|ريال|يورو|درهم|ج\.م)');
  // سؤال عن مبلغ أو رصيد موجود، مش أمر تسجيل. "بتاعه ايه الـ20 الف" كان بيتقرا
  // "فهمتها 20 جنيه مصروف" لأن الرقم والجنيه بس هما اللي اتشافوا.
  if (classifyChatIntent(text) == ChatIntent.question) {
    // سؤال عن مبلغ أو رصيد مش أمر تسجيل: بنسيبها للموديل/فرع الشخص يجيب
    // الرقم من البيانات بدل ما نعمل عملية من سؤال.
    return null;
  }

  // فلوس صريحة: فعل فلوس أو عملة مع فعل. الرقم لوحده مش دليل — "5 العصر" رقم
  // مش مبلغ، و"ميعاد يوم 15" يوم مش فلوس.
  final moneySignal = incomeWord || spendVerb || (currencyWord_ && has(r'(دفعت|صرفت|قبضت|دخل|خدت)'));
  if (!moneySignal &&
      has(r'(موعد|ميعاد|كشف|دكتور|دكتورة|عيادة|عياده|اجتماع|محاضرة|محاضره|امتحان|مقابلة|مقابله|حجز|حجزت|حقنة|حقنه|تحليل|تحاليل|علاج|دواء|أشعة|اشعة|سونار|تطعيم|فحص|عملية|مشوار|شغل|شفت|حصة|حصه|درس|سنتر)')) {
    return handOff('تمام يا $name0، جهزته. أثبته؟');
  }
  // ديون: "خدت من أحمد ٢٠٠"، "أديت كريم ٣٠٠"، "سلفت محمود ١٠٠".
  if (has(r'(?:خدت|أخدت|اخدت|استلفت)[^.،]{0,15}?من\s|(?:سلفت|أديت|اديت|ليا عند|عليا لـ|سددت|رديت)')) {
    return handOff('تمام يا $name0، جهزت الحساب. أثبته؟');
  }
  // سلفة/دين بأي صيغة: "عايزك تعمل لي سلفه باسم محمد نزار قيمه 500"،
  // "قرض"، "دين"، "خد مني". دي مش مصروف: بتتسجل على الشخص بنوعها.
  // قبل كده الجملة دي كانت بتقع على فرع "رقم + جنيه" فتطلع مصروف.
  if (has(r'(سلفة|سلفه|سلف|قرض|دين|ديون|دينت|سلفته|سلفتها|أديت فلوس|اديت فلوس|خد مني|خدت مني|استلفت)')) {
    final person = _loanPerson(text);
    if (person != null && amount != null) {
      return OfflineReply(
        'فهمتها سلفة لـ$person بمبلغ ${egp(amount)}. أثبتها؟',
        debtProposal(theyOwe: true, person: person, amount: amt(amount)),
      );
    }
    if (person != null) {
      return handOff('سلفة لـ$person. أثبتها؟');
    }
    return handOff('تمام يا $name0، جهزت السلفة. أثبتها؟');
  }
  // رقم لوحده من غير عملة: "50". بنجهز مصروف ونقوله إيه اللي فهمناه.
  if (amount != null && !incomeWord && RegExp(r'^\s*\d+(?:[.,]\d+)?\s*$').hasMatch(text)) {
    return OfflineReply(
        'فهمت ${egp(amount)} مصروف. أثبتها؟', 'سجل مصروف ${amt(amount)} جنيه');
  }
  // رقم لوحده: "50" أو "5 جنيه". مش هنسجله بإسم من عندنا — بنجهز مصروف
  // ونقوله إننا فهمناه كده، وهو يعدّل أو يقول دخل.
  if (amount != null &&
      !incomeWord &&
      has(r'(جنيه|جنية|دولار|ريال|يورو|درهم|ج\.م)') &&
      !has(r'(موعد|ميعاد|الساعة|الساعه|دكتور|حجز|صرفت|دفعت|قبضت|دخل|رجعت)')) {
    return OfflineReply(
        'فهمتها ${egp(amount)} مصروف. أثبتها؟', 'سجل مصروف ${amt(amount)} ${currencyWord()}');
  }
  // أكتر من رقم في الرسالة: إعادة الصياغة بتسجّل رقم واحد وتسيب الباقي.
  // بنبعت الكلام زي ما هو والمحلل يقسمه.
  if (RegExp(r'\d+(?:[.,]\d+)?').allMatches(text).length > 1) {
    return handOff('تمام يا $name0، جهزت اللي فهمته. راجعه وأثبته.');
  }
  // جملة فيها ميعاد وفلوس مع بعض: بنبعت الجملة زي ما هي والمحلل يقسمها،
  // بدل ما نختار نصفها.
  if (moneySignal &&
      has(r'(موعد|ميعاد|دكتور|حجز|حجزت|حقنة|حقنه|اجتماع|درس|حصة|حصه|امتحان|مشوار)')) {
    return handOff('تمام يا $name0، جهزت الاتنين. أثبتهم؟');
  }
  if (amount != null && has(r'(قبضت|سجل دخل|سجّل دخل|دخل|راتب|مرتب|رجعت|رجعلي|رجعلى|استرجعت|وارد|إيراد|ايراد)')) {
    return OfflineReply('تمام يا $name0، جهزت تسجيل دخل ${amt(amount)} ${currencyWord()}. أثبته؟',
        'سجل دخل ${amt(amount)} ${currencyWord()}${dayPhrase().isEmpty ? '' : ' ${dayPhrase()}'}');
  }
  if (has(r'(خلصت حصة|خلصت مذاكرة|ذاكرت|كمّلت حصة|كملت حصة)')) {
    return OfflineReply(
        'عاش يا $name0! أجهز تسجيل الحصة كمكتملة؟', 'سجل حصة مذاكرة مكتملة');
  }
  if (amount != null && has(r'(سجل|سجّل|صرفت|دفعت|اشتريت|مصروف|ضيف|أضف|اضف)')) {
    var title = text
        .replaceFirst(RegExp(r'^(سجل|سجّل|ضيف|أضف|اضف)\s*'), '')
        .replaceFirst(RegExp(r'^مصروف\s*'), '')
        .replaceAll(RegExp(r'\d+(?:[.,]\d+)?\s*(جنيه|ج\.?م\.?|ج|egp|EGP)?'), '')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
    if (title.length > 60) title = title.substring(0, 60);
    return OfflineReply('تمام يا $name0، جهزت تسجيل ${amt(amount)} ${currencyWord()}. أثبتها؟',
        'سجل مصروف ${amt(amount)} ${currencyWord()}${dayPhrase().isEmpty ? '' : ' ${dayPhrase()}'}${title.isNotEmpty ? ' $title' : ''}');
  }
  return null;
}

/// جملة تصحيح لاقتراح لسه مفتوح: "لأ مش بكرة، الجمعة"، "خليها الساعة 6"،
/// "لأ 200 مش 300".
bool isCorrection(String raw) {
  final t = _normalize(raw.trim());
  if (t.isEmpty || t.length > 60) return false;
  return RegExp(r'^(?:لأ|لا|مش|خليها|خليها|بدلها|غيرها|غيّرها)').hasMatch(t) ||
      RegExp(r'(?:مش|مِش)\s*\d').hasMatch(t) ||
      RegExp(r'(?:خليها|خليها|بدلها)\s*(?:الساعة|الساعه)?\s*\d')
          .hasMatch(t);
}

const _dayWords = [
  'بكرة', 'بكره', 'النهاردة', 'النهارده', 'امبارح', 'بعد بكرة', 'بعد بكره',
  'السبت', 'الأحد', 'الاحد', 'الإتنين', 'الاتنين', 'الثلاثاء', 'التلات',
  'الأربع', 'الاربع', 'الأربعاء', 'الخميس', 'الجمعة', 'الجمعه',
];

/// تصحيح بيعدّل الاقتراح المفتوح بدل ما يبدأ من الأول. بترجع النص المعدّل،
/// أو null لو مفيش حاجة مفهومة تتغيّر.
String? applyCorrection(String pending, String correction) {
  final fix = _normalize(correction.trim());
  var out = pending.trim();
  var changed = false;

  // 1. اليوم: اليوم الجديد بيشيل اليوم القديم.
  // "مش بكرة" = اليوم الغلط، "الجمعة" = اليوم الصح. بناخد آخر يوم مش
  // مسبوق بـ"مش".
  String? newDay;
  for (final m in RegExp(
          '((?:^|[\\s،,])(${_dayWords.map(RegExp.escape).join('|')})(?=[\\s،,!.؟?]|\$))')
      .allMatches(fix)) {
    final before = fix.substring(0, m.start).trimRight();
    if (before.endsWith('مش')) continue;
    newDay = m.group(2);
  }
  for (final m in RegExp(r'يوم\s*\d{1,2}').allMatches(fix)) {
    final before = fix.substring(0, m.start).trimRight();
    if (before.endsWith('مش')) continue;
    newDay = m.group(0);
  }
  if (newDay != null) {
    for (final w in _dayWords) {
      out = out.replaceAll(
          RegExp('(?:^|[\\s،,])${RegExp.escape(w)}(?=[\\s،,!.؟?]|\$)'), ' ');
    }
    out = out.replaceAll(RegExp(r'يوم\s*\d{1,2}'), ' ');
    out = '$out $newDay';
    changed = true;
  }

  // 2. الوقت: "خليها الساعة 6" أو "لأ 7 مش 6".
  final clock = RegExp(
          r'(?:الساع[ةه]|ساع[ةه])\s*(\d{1,2})(?:[:.](\d{2}))?|(\d{1,2})\s*(?:الصبح|العصر|بالليل|بليل|الظهر|الضهر)')
      .firstMatch(fix);
  if (clock != null) {
    final phrase = clock.group(0)!;
    out = out
        .replaceAll(
            RegExp(
                r'(?:الساع[ةه]|ساع[ةه])\s*\d{1,2}(?:[:.]\d{2})?'),
            ' ')
        .replaceAll(
            RegExp(
                r'\d{1,2}\s*(?:الصبح|العصر|بالليل|بليل|الظهر|الضهر)'),
            ' ');
    out = '$out $phrase';
    changed = true;
  }

  // 3. المبلغ: "لأ 200 مش 300" — الرقم اللي بعد "مش" هو الصح.
  final amtFix = RegExp(r'(?:مش|مِش)\s*(\d+(?:[.,]\d+)?)').firstMatch(fix);
  final amtNew = RegExp(r'(?:لأ|لا)?\s*(\d+(?:[.,]\d+)?)\s+(?:مش|مِش)')
      .firstMatch(fix);
  if (amtFix != null && amtNew != null) {
    final oldVal = amtFix.group(1)!;
    final newVal = amtNew.group(1)!;
    out = out.replaceAll(RegExp('(?<![\\d.])${RegExp.escape(oldVal)}(?![\\d.])'),
        newVal);
    changed = true;
  }

  if (!changed) return null;
  return out.replaceAll(RegExp(r'\s+'), ' ').trim();
}

/// رد بنعم على اقتراح لسه مفتوح ("اه ثبته"، "ماشي"، "تمام").
bool isConfirmYes(String raw) {
  final t = _normalize(raw.trim())
      .replaceAll(RegExp(r'[!؟?.،,~]+'), ' ')
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();
  if (t.isEmpty || t.length > 30) return false;
  const yes = r'(?:اه|آه|ايوه|أيوه|ايوا|أيوا|اي|أي|نعم|تمام|ماشي|اوكي|أوكي|ok|okay|اكيد|أكيد|يلا|خلاص)';
  const act = r'(?:ثبته|ثبتها|ثبّته|ثبّتها|ثبت|سجله|سجلها|احفظه|احفظها|اعمله|اعملها)';
  return RegExp('^(?:$yes(?:\\s+$act)?|$act)\$').hasMatch(t);
}

/// رفض اقتراح لسه مفتوح.
bool isConfirmNo(String raw) {
  final t = _normalize(raw.trim())
      .replaceAll(RegExp(r'[!؟?.،,~]+'), ' ')
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();
  return RegExp(r'^(?:لا|لأ|لاء|مش عايز|الغي|الغيه|الغيها|سيبه|سيبها|بلاش)(?:\s+\S+)?$')
      .hasMatch(t);
}

/// اسم الشخص في جملة سلفة: "سلفة باسم محمد نزار قيمه 500"، "سلفت محمود ١٠٠"،
/// "أديت كريم ٣٠٠". بيرجع null لو مفيش اسم واضح.
String? _loanPerson(String text) {
  // الترتيب مقصود: "باسم" أوضح صيغة، بعدها "لـ/ل" بشرط تكون كلمة لوحدها
  // (مش جوّه "لي")، وبعدها الفعل اللي بياخد مفعول مباشر.
  final patterns = <RegExp>[
    RegExp(r'باسم\s+([\u0621-\u064A]+(?:\s+[\u0621-\u064A]+){0,3})'),
    RegExp(r'(?:^|\s)ل[ـ]?\s*([\u0621-\u064A]+(?:\s+[\u0621-\u064A]+){0,3})'),
    RegExp(r'(?:سلفت|سلفته|سلفتها|أديت|اديت|دينت|استلفت من)\s+([\u0621-\u064A]+(?:\s+[\u0621-\u064A]+){0,2})'),
  ];
  const stopWords = ['قيمه', 'قيمة', 'بقيمة', 'جنيه', 'جنية', 'دولار', 'ريال', 'يورو',
    'درهم', 'النهارده', 'النهاردة', 'بكرة', 'بكره', 'على', 'من', 'في', 'بـ'];
  for (final re in patterns) {
    final m = re.firstMatch(text);
    if (m == null) continue;
    final words = m.group(1)!.trim().split(RegExp(r'\s+')).where((w) {
      if (w.isEmpty) return false;
      if (stopWords.contains(w)) return false;
      if (RegExp(r'^[\d٠-٩]+$').hasMatch(w)) return false;
      return true;
    }).take(3).toList();
    if (words.isEmpty) continue;
    return words.join(' ');
  }
  return null;
}
