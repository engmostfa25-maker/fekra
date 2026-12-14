/// نية الرسالة قبل أي مسار فلوس: أمر تسجيل، سؤال، ولا كلام عادي.
///
/// اللي حصل على ٢٨٢: «بتاعه ايه ال 20 الف اللي عند محمود منصور» كان سؤال،
/// والمحرك شاف رقم وجنيه وعمل منه مصروف. الفصل ده بيحصل محليًا وببلاش، قبل
/// أي نداء موديل، عشان السؤال ما يتحولش لعملية.
library;

enum ChatIntent { command, question, smallTalk }

const _questionWords = r'(ايه|إيه|كام|بكام|وكام|فكام|لكام|مين|امتى|إمتى|فين|ليه|ازاي|إزاي|هل|قد ايه|قد إيه|'
    r'بتاعه|بتاع|رصيد|فاضل|باقي|اللي عند|اللي معايا|عنده ايه|عندي كام|حسابه ايه|ممكن)';

const _imperativeVerbs = r'(سجل|سجّل|سجللي|ضيف|أضف|اضف|احجز|احجزلي|فكرني|ذكرني|'
    r'حولي|ابعت|كلم)';

const _recordVerbs = r'(سجل|سجّل|سجللي|ضيف|أضف|اضف|صرفت|دفعت|اشتريت|قبضت|خدت|'
    r'أديت|اديت|حولت|حجزت|استلفت|سلفت|رجعت)';

/// أفعال تسجيل مابتقفش لوحدها في الكلام العادي: «الشغل جاري» مش أمر. بتتحسب
/// أمر بس لما يبقى معاها رقم.
const _flowVerbs = r'(جاري|جارى|احسب|احسبلي)';

const _moneyWords = r'(جنيه|جنية|دولار|ريال|يورو|درهم|ج\.م|الف|ألف)';

/// حدود الكلمة العربية: «كام» جوه «كاميرات» مش سؤال عن مبلغ، و«سجل» جوه
/// «مسجل» مش أمر. المطابقة من غير حدود هي اللي كانت بتقلب أوامر كتابة ردود
/// عن حاجة تانية خالص.
const _b = r'[\u0621-\u064A]';

bool _has(String text, String pattern) => RegExp(pattern).hasMatch(text);

bool _hasWord(String text, String pattern) =>
    RegExp('(?<!$_b)(?:$pattern)(?!$_b)').hasMatch(text);

/// الترتيب مقصود: فعل تسجيل + رقم = أمر كتابة حتى لو في الجملة كلمة سؤال،
/// والسؤال بيكسب لما مفيش فعل، والباقي كلام عادي.
ChatIntent classifyChatIntent(String raw) {
  final text = raw.trim();
  if (text.isEmpty) return ChatIntent.smallTalk;

  final asks = _hasWord(text, _questionWords);
  final imperative = _hasWord(text, _imperativeVerbs);
  final records = _hasWord(text, _recordVerbs);
  final flow = _hasWord(text, _flowVerbs);
  final number = RegExp(r'\d').hasMatch(text);
  final amount = number && _has(text, _moneyWords);

  // أمر كتابة صريح: «سجل 100 جنيه شغل كاميرات ايراد»، «النهارده ايه جاري
  // دخان 100 جنيه». الرقم هنا مبلغ يتسجل، مش رقم بندور عليه.
  if ((imperative || records || flow) && number) return ChatIntent.command;
  // سؤال صريح من غير أمر: "صرفت كام"، "بتاعه ايه الـ20 الف"، "حساب محمود كام".
  if (asks && !imperative) return ChatIntent.question;
  // أمر صريح: "سجل 5000 جنيه"، "فكرني بكرة".
  if (imperative) return ChatIntent.command;
  // فعل ماضي أو مبلغ: "صرفت 200"، "5000 جنيه".
  if (records || amount) return ChatIntent.command;
  return ChatIntent.smallTalk;
}
