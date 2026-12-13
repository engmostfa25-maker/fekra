/// نية الرسالة قبل أي مسار فلوس: أمر تسجيل، سؤال، ولا كلام عادي.
///
/// اللي حصل على ٢٨٢: «بتاعه ايه ال 20 الف اللي عند محمود منصور» كان سؤال،
/// والمحرك شاف رقم وجنيه وعمل منه مصروف. الفصل ده بيحصل محليًا وببلاش، قبل
/// أي نداء موديل، عشان السؤال ما يتحولش لعملية.
library;

enum ChatIntent { command, question, smallTalk }

const _questionWords = r'(ايه|إيه|كام|مين|امتى|إمتى|فين|ليه|ازاي|إزاي|هل|قد ايه|قد إيه|'
    r'بتاعه|بتاع|رصيد|فاضل|باقي|اللي عند|اللي معايا|عنده ايه|عندي كام|حسابه ايه|ممكن)';

const _imperativeVerbs = r'(سجل|سجّل|سجللي|ضيف|أضف|اضف|احجز|احجزلي|فكرني|ذكرني|'
    r'حولي|ابعت|كلم)';

const _recordVerbs = r'(سجل|سجّل|سجللي|ضيف|أضف|اضف|صرفت|دفعت|اشتريت|قبضت|خدت|'
    r'أديت|اديت|حولت|حجزت|استلفت|سلفت|رجعت)';

const _moneyWords = r'(جنيه|جنية|دولار|ريال|يورو|درهم|ج\.م|الف|ألف)';

bool _has(String text, String pattern) => RegExp(pattern).hasMatch(text);

/// الترتيب مقصود: السؤال بيكسب لما مفيش أمر صريح، والأمر بيكسب لما فيه فعل
/// تسجيل، والباقي كلام عادي.
ChatIntent classifyChatIntent(String raw) {
  final text = raw.trim();
  if (text.isEmpty) return ChatIntent.smallTalk;

  final asks = _has(text, _questionWords);
  final imperative = _has(text, _imperativeVerbs);
  final records = _has(text, _recordVerbs);
  final amount = RegExp(r'\d').hasMatch(text) && _has(text, _moneyWords);

  // سؤال صريح من غير أمر: "صرفت كام"، "بتاعه ايه الـ20 الف"، "حساب محمود كام".
  if (asks && !imperative) return ChatIntent.question;
  // أمر صريح: "سجل 5000 جنيه"، "فكرني بكرة".
  if (imperative) return ChatIntent.command;
  // فعل ماضي أو مبلغ: "صرفت 200"، "5000 جنيه".
  if (records || amount) return ChatIntent.command;
  return ChatIntent.smallTalk;
}
