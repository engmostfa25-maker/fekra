// مواعيد الأكل المستخرجة من اللي التطبيق عارفه فعلاً.
//
// الفكرة: المستخدم مش المفروض يقولنا بياكل امتى. التطبيق عنده وقت موجزه
// الصباحي، ووقت تنبيه الليل، وساعات الهدوء، وساعات شغله، ووقت ما بيسجل
// مصاريف الأكل. من دول بنحسب الفطار والغدا والعشا والسناكس، وبنكتب لكل واحد
// سطر بيقول الوقت ده جه منين.
//
// مفيش رقم ثابت مخترع: أي مدخل مش موجود بنقول إنه مش موجود، وأي افتراض
// بيتكتب في السطر نفسه عشان المستخدم يشوفه ويعدّله.
import '../../../models/fekra_models.dart';

/// وجبة واحدة في الخطة.
class MealSlot {
  final String key;
  final String name;
  final DateTime start;
  final DateTime end;

  /// سطر واحد بيشرح الوقت ده جه منين.
  final String reason;

  /// مفتاح المدخل الأساسي اللي اتحسب منه: daily_brief | work_hours |
  /// quiet_hours | nightly_alert | food_log | midpoint | assumption.
  final String source;

  const MealSlot({
    required this.key,
    required this.name,
    required this.start,
    required this.end,
    required this.reason,
    required this.source,
  });

  int get startMinute => start.hour * 60 + start.minute;
}

/// خطة الأكل ليوم واحد، ومعاها المدخلات اللي اتستخدمت واللي كانت ناقصة.
class MealPlan {
  final List<MealSlot> slots;

  /// المدخلات اللي التطبيق عارفها فعلاً واتحسب عليها.
  final List<String> knownInputs;

  /// المدخلات اللي مش موجودة، وكل واحدة معاها اللي اتعمل بدالها.
  final List<String> missingInputs;

  const MealPlan({
    required this.slots,
    required this.knownInputs,
    required this.missingInputs,
  });
}

String _h(int minuteOfDay) {
  final h = (minuteOfDay ~/ 60) % 24;
  final m = minuteOfDay % 60;
  final period = h < 12 ? 'ص' : 'م';
  final h12 = h % 12 == 0 ? 12 : h % 12;
  return '$h12:${m.toString().padLeft(2, '0')} $period';
}

DateTime _at(DateTime day, int minuteOfDay) => DateTime(
    day.year, day.month, day.day, (minuteOfDay ~/ 60) % 24, minuteOfDay % 60);

/// ساعات الشغل بتتحسب بس لو المستخدم ظبطها فعلاً. القيمة الافتراضية
/// (0 لحد 22) معناها "لسه ما ظبطهاش"، مش إنه بيشتغل 22 ساعة.
bool _workHoursConfigured(UserProfile profile) {
  if (profile.workDays.isEmpty) return false;
  if (profile.workStartHour <= 0 && profile.workEndHour >= 22) return false;
  return profile.workEndHour - profile.workStartHour >= 2;
}

/// متوسط الساعة اللي بيسجل فيها مصاريف الأكل، لو عنده سجل كفاية.
int? _foodLogHour(List<FekraTransaction> transactions, DateTime now) {
  final hours = <int>[];
  for (final t in transactions) {
    if (t.type != TransactionType.expense) continue;
    if (!t.category.contains('طعام') && !t.category.contains('أكل')) continue;
    final when = t.createdAt ?? t.date;
    if (now.difference(when).inDays > 60) continue;
    final h = when.hour;
    if (h >= 11 && h <= 17) hours.add(h);
  }
  if (hours.length < 3) return null;
  hours.sort();
  return hours[hours.length ~/ 2];
}

MealPlan planMealTimes({
  required UserProfile profile,
  required AppSettings settings,
  required List<FekraTransaction> transactions,
  required DateTime day,
  DateTime? now,
}) {
  final known = <String>[];
  final missing = <String>[];

  // 1) وقت الصحيان.
  int wake;
  String wakeReason;
  // جملة تتقرا صح بعد "نص ساعة بعد ما تصحى ...".
  String wakePhrase;
  String wakeSource;
  if (settings.quietHoursEnabled) {
    wake = settings.quietEndHour * 60;
    wakeReason = 'آخر ساعات الهدوء عندك (${_h(wake)})';
    wakePhrase = 'من آخر ساعات الهدوء عندك (${_h(wake)})';
    wakeSource = 'quiet_hours';
    known.add(
        'ساعات الهدوء (من ${_h(settings.quietStartHour * 60)} لـ ${_h(wake)})');
  } else if (settings.dailyBriefEnabled) {
    wake = settings.dailyBriefMinuteOfDay;
    wakeReason = 'موجزك الصباحي (${_h(wake)})';
    wakePhrase = 'على موجزك الصباحي (${_h(wake)})';
    wakeSource = 'daily_brief';
    known.add('وقت الموجز الصباحي (${_h(wake)})');
  } else if (_workHoursConfigured(profile)) {
    wake = (profile.workStartHour - 1) * 60;
    wakeReason = 'قبل شغلك بساعة (${_h(profile.workStartHour * 60)})';
    wakePhrase = 'قبل شغلك بساعة (${_h(wake)})';
    wakeSource = 'work_hours';
    known.add(
        'ساعات الشغل (من ${_h(profile.workStartHour * 60)} لـ ${_h(profile.workEndHour * 60)})');
  } else {
    wake = 7 * 60;
    wakePhrase = 'على 7:00 ص كافتراض';
    wakeReason = 'مفيش حاجة عندنا بتقول بتصحى امتى، فحطينا 7:00 ص كافتراض';
    wakeSource = 'assumption';
    missing.add('وقت الصحيان: مفروض 7:00 ص لحد ما يتظبط');
  }

  // 2) وقت العشا: قبل تنبيه الليل، أو قبل النوم بساعتين ونص.
  int dinner;
  String dinnerReason;
  String dinnerSource;
  if (settings.nightlyCheckIn) {
    dinner = settings.nightlyHour * 60 - 30;
    dinnerReason =
        'بنص ساعة قبل تنبيه الليل بتاعك (${_h(settings.nightlyHour * 60)})';
    dinnerSource = 'nightly_alert';
    known.add('وقت تنبيه الليل (${_h(settings.nightlyHour * 60)})');
  } else if (settings.quietHoursEnabled) {
    dinner = settings.quietStartHour * 60 - 150;
    dinnerReason =
        'ساعتين ونص قبل ساعات الهدوء (${_h(settings.quietStartHour * 60)})';
    dinnerSource = 'quiet_hours';
  } else {
    dinner = 21 * 60;
    dinnerReason = 'مفيش تنبيه ليل ولا ساعات هدوء، فحطينا 9:00 م كافتراض';
    dinnerSource = 'assumption';
    missing.add('وقت العشا: مفروض 9:00 م لحد ما يتظبط');
  }

  // 3) الفطار: نص ساعة بعد الصحيان، وبعيد عن أول الشغل لو الشغل متظبط.
  var breakfast = wake + 30;
  var breakfastReason = 'نص ساعة بعد ما تصحى $wakePhrase';
  var breakfastSource = wakeSource;
  final workOk = _workHoursConfigured(profile);
  if (workOk) {
    final workLabel =
        'ساعات الشغل (من ${_h(profile.workStartHour * 60)} لـ ${_h(profile.workEndHour * 60)})';
    if (!known.contains(workLabel)) known.add(workLabel);
  }
  if (workOk) {
    final workStart = profile.workStartHour * 60;
    if (breakfast > workStart - 30) {
      breakfast = workStart - 30;
      breakfastReason =
          'قبل شغلك (${_h(workStart)}) بنص ساعة، لأن صحيانك متأخر على الشغل';
      breakfastSource = 'work_hours';
    }
  }

  // 4) الغدا: نص اليوم بين الفطار والعشا، وبيتقرب لوقت ما بيسجل أكل فعلاً.
  var lunch = ((breakfast + dinner) ~/ 2);
  var lunchReason =
      'نص اليوم بين فطارك (${_h(breakfast)}) وعشاك (${_h(dinner)})';
  var lunchSource = 'midpoint';
  if (workOk) {
    // ساعات الشغل أقوى إشارة من نص اليوم، فبنحسب عليها.
    lunch = (profile.workStartHour + profile.workEndHour) * 30;
    lunchReason =
        'نص يوم شغلك (من ${_h(profile.workStartHour * 60)} لـ ${_h(profile.workEndHour * 60)})';
    lunchSource = 'work_hours';
  } else {
    final foodHour = _foodLogHour(transactions, now ?? day);
    if (foodHour != null) {
      final logged = foodHour * 60 + 30;
      if ((logged - lunch).abs() <= 60) {
        lunch = logged;
        lunchReason = 'الوقت اللي بتسجل فيه أكل غالباً (${_h(logged)})';
        lunchSource = 'food_log';
        known.add('وقت مصاريف الأكل في سجلك (${_h(logged)})');
      }
    }
  }

  // 5) السناكس: نص المسافة بين الوجبات.
  final snackMorning = (breakfast + lunch) ~/ 2;
  final snackAfternoon = (lunch + dinner) ~/ 2;

  if (!workOk) {
    missing.add(
        'ساعات الشغل: مسجلة 0:00 - 22:00 يعني لسه ما اتظبطتش، فمش بنحسب عليها');
  }
  if (!settings.quietHoursEnabled) {
    missing.add('ساعات الهدوء متسجلة بس مطفية، فمش بنستخدمها كوقت نوم');
  }

  MealSlot slot(String key, String name, int startMinute, String reason,
          String source) =>
      MealSlot(
        key: key,
        name: name,
        start: _at(day, startMinute),
        end: _at(day, startMinute + 30),
        reason: reason,
        source: source,
      );

  return MealPlan(
    slots: [
      slot('breakfast', 'فطار', breakfast, breakfastReason, breakfastSource),
      slot('snack_morning', 'سناك', snackMorning, 'نص الطريق بين الفطار والغدا',
          'midpoint'),
      slot('lunch', 'غدا', lunch, lunchReason, lunchSource),
      slot('snack_afternoon', 'سناك', snackAfternoon,
          'نص الطريق بين الغدا والعشا', 'midpoint'),
      slot('dinner', 'عشا', dinner, dinnerReason, dinnerSource),
    ],
    knownInputs: known,
    missingInputs: missing,
  );
}

/// تأجيل وجبة: بيحرّك الميعاد نفسه بنفس المدة، عشان اللي في مواعيدي
/// وسجل السعرات يفضلوا متطابقين مع اللي حصل فعلاً.
MealSlot postponeMeal(MealSlot slot, Duration by) {
  final start = slot.start.add(by);
  return MealSlot(
    key: slot.key,
    name: slot.name,
    start: start,
    end: start.add(slot.end.difference(slot.start)),
    reason:
        'اتأجلت ${by.inMinutes} دقيقة عن ${_h(slot.start.hour * 60 + slot.start.minute)}',
    source: 'postponed',
  );
}
