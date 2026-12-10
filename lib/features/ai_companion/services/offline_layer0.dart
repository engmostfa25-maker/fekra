/// On-device "layer 0": scripted replies and command hand-offs with no network
/// and no model tokens. Runs before the server for every message.
///
/// Query rules mirror supabase/functions/companion-chat/index.ts (keep in
/// sync). Command rules (appointments, reminders, gam'eya, expenses, income)
/// hand the original text to the confirm sheet, whose local parser does the
/// real extraction. Anything unmatched returns null and goes to the model.
/// Pure Dart, no I/O.

import '../../../core/utils/time_format.dart';
import '../../../core/utils/iso_time.dart';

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
  final text = _normalize(raw.trim());
  if (text.isEmpty) return null;
  double? num0(Object? v) => v is num ? v.toDouble() : double.tryParse('${v ?? ''}');
  String egp(double n) => '${n.round()} جنيه';
  final first = (ctx['first_name'] ?? '').toString().trim();
  final name0 = first.isEmpty ? 'يا صاحبي' : first;
  // الساعة مش مبلغ: «12:00» و«الساعة 12» بتتشال قبل ما نقرا أي رقم كمبلغ.
  final moneyText = text
      .replaceAll(RegExp(r'\d{1,2}\s*[:٫]\s*\d{2}'), ' ')
      .replaceAll(RegExp(r'(?:الساعة|الساعه|الساعة)\s*\d{1,2}'), ' ');
  final m = RegExp(r'(\d+(?:\.\d+)?)').firstMatch(moneyText.replaceAll(RegExp(r'(?<=\d),(?=\d)'), '.'));
  final amount = m == null ? null : double.tryParse(m.group(1)!);
  final hasQ = RegExp(r'[؟?]').hasMatch(text);
  bool has(String p) => RegExp(p).hasMatch(text);
  String amt(double a) => a == a.roundToDouble() ? '${a.round()}' : '$a';
  String topCat() {
    final cats = ctx['top_categories_this_month'];
    return (cats is List && cats.isNotEmpty && cats.first is Map)
        ? (cats.first as Map)['category']?.toString() ?? ''
        : '';
  }

  OfflineReply handOff(String reply) =>
      OfflineReply(reply, text.length > 200 ? text.substring(0, 200) : text);

  // Open advice / planning goes to the model.
  final advice = has(
      r'(رأيك|رايك|نصيحة|انصحني|خطة|قرار|مش عارف|محتار|إزاي أ|ازاي ا|أحوش|احوش|أوفر|اوفر|ميزانية|استثمر|نظم|نظّم|رتب يومي|جدول يومي|جدولة|فوايد|فوائد|مميزات)');
  final spendVerb = has(r'(صرفت|دفعت|اشتريت)');

  // ---- Queries (answered from local data) ----
  if (has(r'(صرفت كام|كام النهارده|مصروفي النهارده|صرفت قد إيه|صرفت قد ايه)')) {
    final spent = num0(ctx['spent_today']);
    if (spent != null) return OfflineReply('صرفت ${egp(spent)} النهارده.', '');
  } else if (has(r'(فاضل كام|المتبقي|فاضل معايا|باقي كام|رصيدي|الرصيد)')) {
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
  } else if (ctx['person_focus'] is Map &&
      has(r'(كام|قد ايه|قد إيه|حساب|حسابه|حسابها|فلوس|مديون|عليه|عليها|ليا|ليك|بيننا)')) {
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
    // سؤال «امتى»: بنجاوب من الحركات نفسها بتاريخها، مش من الرصيد.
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
  } else if (has(r'(فاضل كام يوم|باقي كام يوم|كام يوم للقبض|كام يوم على القبض)')) {
    final days = num0(ctx['days_until_salary']);
    if (days != null) return OfflineReply('فاضل ${days.round()} يوم على القبض.', '');
  } else if (has(r'(راتبي|مرتبي|الراتب|المرتب)') && has(r'(كام|قد ايه|قد إيه)')) {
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
  if (hasQ || advice) return null;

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
  // Appointment / reminder entry (needs a time hint, no spending verb).
  if (!spendVerb &&
      has(r'(موعد|ميعاد|كشف|دكتور|عيادة|اجتماع|محاضرة|امتحان|مقابلة|حجز|حقنة|حقنه|تحليل|تحاليل|علاج|دواء|أشعة|اشعة|سونار|تطعيم|فحص|عملية|فكرني|فكّرني|ذكرني|ذكّرني)') &&
      has(r'(بكرة|بكره|النهارده|النهاردة|الساعة|الساعه|يوم|بعد|الأسبوع|الاسبوع|\d)')) {
    return handOff('تمام يا $name0، جهزته. أثبته؟');
  }
  if (amount != null && has(r'(قبضت|سجل دخل|سجّل دخل|دخل|راتب|مرتب)')) {
    return OfflineReply('تمام يا $name0، جهزت تسجيل دخل ${egp(amount)}. أثبته؟',
        'سجل دخل ${amt(amount)} جنيه');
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
    return OfflineReply('تمام يا $name0، جهزت تسجيل ${egp(amount)}. أثبتها؟',
        'سجل مصروف ${amt(amount)} جنيه${title.isNotEmpty ? ' $title' : ''}');
  }
  return null;
}

/// رد بنعم على اقتراح لسه مفتوح («اه ثبته»، «ماشي»، «تمام»).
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
