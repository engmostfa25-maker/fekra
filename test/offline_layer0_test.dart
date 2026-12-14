import 'package:flutter_test/flutter_test.dart';
import 'package:fekra/features/ai_companion/services/offline_layer0.dart';

void main() {
  final ctx = {
    'first_name': 'مصطفى',
    'spent_today': 120,
    'available_balance': 3400,
    'days_until_salary': 12,
    'spent_this_month': 5200,
    'top_categories_this_month': [
      {'category': 'أكل', 'amount': 2000}
    ],
  };
  test('balance and spending', () {
    expect(offlineLayer0('صرفت كام النهارده', ctx)!.reply, 'صرفت 120 جنيه النهارده.');
    expect(offlineLayer0('فاضل كام؟', ctx)!.reply, 'فاضل معاك 3400 جنيه لحد القبض (12 يوم).');
    expect(offlineLayer0('الشهر ده إزاي', ctx)!.reply, contains('أغلبها أكل'));
  });
  test('log expense and income', () {
    final e = offlineLayer0('سجل 50 قهوة', ctx)!;
    expect(e.actionText, 'سجل مصروف 50 جنيه قهوة');
    expect(offlineLayer0('قبضت 5000', ctx)!.actionText, 'سجل دخل 5000 جنيه');
  });
  test('open chat falls through', () {
    expect(offlineLayer0('محتار أشتري موبايل', ctx), isNull);
    expect(offlineLayer0('فاضل كام', {}), isNull);
  });
  test('commands and amounts', () {
    expect(offlineLayer0('سجل جمعية 50,000 جنيه 10 شهور', ctx)!.actionText, contains('50000'));
    final ask = offlineLayer0('سجل جمعية 5000 جنيه', ctx)!;
    expect(ask.actionText, isEmpty);
    expect(ask.reply, contains('كام شهر'));
    final a = offlineLayer0('عندي موعد دكتور بكرة الساعة 10', ctx)!;
    expect(a.actionText, contains('دكتور'));
    expect(offlineLayer0('فكرني أكلم أحمد بكرة', ctx), isNotNull);
    expect(offlineLayer0('صرفت 15 جنيه على قهوة', ctx)!.actionText, contains('15'));
    expect(offlineLayer0('سجل دخل ٥٠٠٠', ctx)!.actionText, 'سجل دخل 5000 جنيه');
  });
  test('open topics and planning go to the model', () {
    expect(offlineLayer0('إيه فوايد دراسة الطب؟', ctx), isNull);
    expect(offlineLayer0('نظم لي يومي بكرة', ctx), isNull);
    expect(offlineLayer0('رأيك أجيب موبايل بـ 15000؟', ctx), isNull);
  });

  test('freelance hand-off and ask for delivery', () {
    final ok = offlineLayer0('أخدت مشروع من العميل أحمد واستلمت 2000 جنيه وهسلم بعد 3 أيام', ctx)!;
    expect(ok.actionText, isNotEmpty);
    final ask = offlineLayer0('أخدت مشروع من العميل أحمد واستلمت 2000 جنيه', ctx);
    expect(ask == null || ask.actionText.isNotEmpty, true); // no delivery word: not a project rule
    final ask2 = offlineLayer0('عندي مشروع هسلمه وقبضت 2000', ctx)!;
    expect(ask2.actionText, isEmpty);
    expect(ask2.reply, contains('إمتى'));
  });

  test('أمر تسجيل مش بيتحول لرد عن شخص', () {
    final withFocus = Map<String, dynamic>.from(ctx)
      ..['person_focus'] = {
        'name': 'محمود منصور',
        'net_balance': 20000,
        'movements': [],
      };
    final income = offlineLayer0('سجل 100 جنيه شغل كاميرات ايراد', withFocus)!;
    expect(income.reply, isNot(contains('محمود')));
    expect(income.actionText, contains('100'));
    final smoke = offlineLayer0('النهارده ايه جاري دخان 100 جنيه', withFocus)!;
    expect(smoke.reply, isNot(contains('محمود')));
    expect(smoke.reply, isNot(contains('مش لاقي')));
    expect(smoke.actionText, contains('100'));
    // السؤال عن الشخص لسه بيجاوب عنه.
    expect(offlineLayer0('محمود منصور حسابي معاه كام', withFocus)!.reply,
        contains('محمود'));
  });
}
