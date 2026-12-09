// اختبارات قسم الأولاد: الحساب، التوليد في «مواعيدي»، والمزامنة.
import 'package:fekra/features/sync/state_merge.dart';
import 'package:fekra/models/kids_models.dart';
import 'package:fekra/providers/fekra_provider.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _youssefLessons = <KidLesson>[
  KidLesson(id: 'a', kidId: 'y', subject: 'فيزياء', day: 'السبت', hour: 16, amount: 300),
  KidLesson(id: 'b', kidId: 'y', subject: 'كيمياء', day: 'الأحد', hour: 18, amount: 100),
  KidLesson(
      id: 'c', kidId: 'y', subject: 'رياضيات', day: 'الثلاثاء', hour: 17, amount: 250),
  KidLesson(id: 'd', kidId: 'y', subject: 'إنجليزي', day: 'الخميس', hour: 16, amount: 200),
  KidLesson(
      id: 'e', kidId: 'y', subject: 'رسم', day: 'الجمعة', hour: 12, amount: 90,
      billing: KidLesson.billingPerSession),
  KidLesson(id: 'f', kidId: 'm', subject: 'عربي', day: 'الأحد', hour: 17, amount: 300),
];

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('مجموع دروس الولد = حصص «كل شهر» بس', () {
    expect(kidMonthlyLessons(_youssefLessons, 'y'), 850);
    expect(kidMonthlyLessons(_youssefLessons, 'm'), 300);
    expect(kidsMonthlyLessons(_youssefLessons), 1150);
  });

  test('«كل جلسة» بتتحسب لوحدها', () {
    final session = KidLesson(
        id: 'x', kidId: 'y', subject: 'رسم', day: 'الجمعة', hour: 12, amount: 90,
        billing: KidLesson.billingPerSession);
    expect(session.isMonthly, isFalse);
    expect(session.billingLabel, 'كل جلسة');
    expect(kidMonthlyLessons([session], 'y'), 0);
  });

  test('الساعة بتتقري صح ص/م', () {
    expect(
        const KidLesson(id: 'a', kidId: 'y', subject: 'ف', day: 'السبت', hour: 16, amount: 1)
            .timeLabel,
        '4:00 م');
    expect(
        const KidLesson(
                id: 'b', kidId: 'y', subject: 'ف', day: 'السبت', hour: 9, minute: 5, amount: 1)
            .timeLabel,
        '9:05 ص');
  });

  test('أيام الأسبوع بالعربي', () {
    expect(weekdayFromArabic('السبت'), DateTime.saturday);
    expect(weekdayFromArabic('الأحد'), DateTime.sunday);
    expect(weekdayFromArabic('كلام مش يوم'), isNull);
  });

  test('الأولاد جزء من قايمة المزامنة', () {
    expect(kSyncedLists.contains('kids'), isTrue);
    expect(kSyncedLists.contains('kidLessons'), isTrue);
  });

  test('الحصة بتولّد ٨ مواعيد في مواعيدي، والمسح بيشيلهم', () {
    final n = FekraNotifier();
    final kid = n.addKid(name: 'يوسف');
    n.saveKidLesson(KidLesson(
        id: 'l1', kidId: kid.id, subject: 'فيزياء', teacher: 'مستر أحمد',
        place: 'سنتر النور', day: 'السبت', hour: 16, amount: 300));

    final saved = n.state.kidLessons.single;
    expect(saved.eventIds.length, 8);
    final events = n.state.events.where((e) => saved.eventIds.contains(e.id)).toList();
    expect(events.length, 8);
    expect(events.first.title, 'فيزياء — يوسف');
    expect(events.first.linkedAmount, 300);
    for (final e in events) {
      expect(e.startTime.weekday, DateTime.saturday);
      expect(e.startTime.hour, 16);
      expect(e.endTime.difference(e.startTime).inHours, 1);
    }
    expect(events.first.startTime.isAfter(DateTime.now()), isTrue);

    n.deleteKidLesson('l1');
    expect(n.state.kidLessons, isEmpty);
    expect(n.state.events.where((e) => saved.eventIds.contains(e.id)), isEmpty);
  });

  test('«دفعت دروس الشهر» بتسجل سطر واحد بالمجموع', () {
    final n = FekraNotifier();
    final kid = n.addKid(name: 'يوسف');
    n.saveKidLesson(KidLesson(
        id: 'l1', kidId: kid.id, subject: 'فيزياء', day: 'السبت', hour: 16, amount: 300));
    n.saveKidLesson(KidLesson(
        id: 'l2', kidId: kid.id, subject: 'كيمياء', day: 'الأحد', hour: 18, amount: 100));
    final before = n.state.transactions.length;
    n.payKidMonthlyLessons(kid.id);
    expect(n.state.transactions.length, before + 1);
    final tx = n.state.transactions.last;
    expect(tx.amount, 400);
    expect(tx.category, 'دروس');
    expect(tx.description, 'دروس يوسف');
  });

  test('مسح الولد بيمسح دروسه ومواعيدها', () {
    final n = FekraNotifier();
    final kid = n.addKid(name: 'يوسف');
    n.saveKidLesson(KidLesson(
        id: 'l1', kidId: kid.id, subject: 'فيزياء', day: 'السبت', hour: 16, amount: 300));
    n.deleteKid(kid.id);
    expect(n.state.kids, isEmpty);
    expect(n.state.kidLessons, isEmpty);
    expect(n.state.events.where((e) => e.title.contains('يوسف')), isEmpty);
  });

  test('الولد بيرجع زي ما اتخزن', () {
    const kid = Kid(id: 'k1', name: 'مريم', age: 7, school: 'مدرسة النيل',
        allowanceAmount: 200, allowanceMode: Kid.allowanceCommitment);
    final back = Kid.fromJson(kid.toJson());
    expect(back.name, 'مريم');
    expect(back.age, 7);
    expect(back.allowanceAmount, 200);
    expect(back.allowanceLabel, 'التزام جاي');
  });
}
