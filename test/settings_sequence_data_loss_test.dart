// «لما بحدد مواعيد العمل وأيام الإجازة وقفل التطبيق كل حاجة تروح».
// الاختبار ده بيعمل نفس الترتيب بالظبط، ويسأل بعد كل خطوة: البيانات لسه مكانها؟
import 'dart:convert';

import 'package:fekra/models/fekra_models.dart';
import 'package:fekra/providers/fekra_provider.dart';
import 'package:fekra/render/views_preview.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _storageKey = 'fekra_app_state_v1';

FekraEvent _event(String id, DateTime at) => FekraEvent(
      id: id,
      title: 'ميعاد $id',
      type: EventType.personal,
      startTime: at,
      endTime: at.add(const Duration(hours: 1)),
    );

FekraTransaction _tx(String id) => FekraTransaction(
      id: id,
      type: TransactionType.expense,
      amount: 120,
      category: 'أكل',
      description: 'غدا',
      date: DateTime(2026, 12, 9),
    );

FekraNotifier _seeded() {
  SharedPreferences.setMockInitialValues({});
  final now = DateTime(2026, 12, 9, 10);
  return PreviewNotifier(
    FekraState(
      profile: const UserProfile(
        fullName: 'مصطفى',
        profession: 'مبرمج',
        currency: 'ج.م',
        monthlySalary: 12000,
        salaryDay: 28,
        workDays: ['الأحد', 'الثلاثاء'],
        workStartHour: 9,
        workEndHour: 17,
        targetSkill: 'فلاتر',
        vacationStudyMinutes: 60,
      ),
      settings: AppSettings(lastSyncTime: now),
      vault: const EmergencyVaultConfig(),
      events: [_event('e1', now.add(const Duration(days: 1))), _event('e2', now.add(const Duration(days: 2)))],
      transactions: [_tx('t1'), _tx('t2')],
      people: const [
        PersonAccount(id: 'p1', name: 'محمود', phone: '', relationTag: 'صديق', netBalance: 20000),
      ],
      goals: const [
        SavingsGoal(id: 'g1', title: 'لابتوب', targetAmount: 60000, savedAmount: 10000, planType: 'monthly', monthlyAllocation: 2000),
      ],
    ),
  );
}

void _expectNothingLost(FekraNotifier n, String after) {
  expect(n.state.events.map((e) => e.id), ['e1', 'e2'], reason: 'المواعيد ضاعت بعد $after');
  expect(n.state.transactions.map((t) => t.id), ['t1', 't2'], reason: 'الحركات ضاعت بعد $after');
  expect(n.state.people.map((p) => p.id), ['p1'], reason: 'الناس ضاعوا بعد $after');
  expect(n.state.goals.map((g) => g.id), ['g1'], reason: 'الأهداف ضاعت بعد $after');
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('ساعات العمل ثم الإجازة ثم القفل: مفيش حاجة بتضيع', () async {
    final n = _seeded();
    final p0 = n.state.profile;
    final s0 = n.state.settings;

    // ١) مواعيد العمل
    n.updateProfile(p0.copyWith(workStartHour: 8, workEndHour: 15));
    await Future<void>.delayed(const Duration(milliseconds: 50));
    _expectNothingLost(n, 'مواعيد العمل');
    expect(n.state.profile.workStartHour, 8);

    // ٢) أيام الإجازة (مدة المذاكرة في الإجازة)
    n.updateProfile(n.state.profile.copyWith(vacationStudyMinutes: 120));
    await Future<void>.delayed(const Duration(milliseconds: 50));
    _expectNothingLost(n, 'أيام الإجازة');
    expect(n.state.profile.vacationStudyMinutes, 120);
    expect(n.state.profile.workStartHour, 8, reason: 'الإجازة بتمسح مواعيد العمل');

    // ٣) قفل التطبيق
    n.updateSettings(n.state.settings.copyWith(appLockEnabled: true));
    await Future<void>.delayed(const Duration(milliseconds: 50));
    _expectNothingLost(n, 'قفل التطبيق');
    expect(n.state.settings.appLockEnabled, isTrue);
    expect(n.state.profile.workStartHour, 8, reason: 'القفل بيمسح مواعيد العمل');
    expect(n.state.profile.vacationStudyMinutes, 120);

    // والملف المحفوظ على الجهاز لازم يكون فيه كل حاجة، مش الحالة القديمة.
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_storageKey);
    expect(raw, isNotNull, reason: 'مفيش نسخة محفوظة على الجهاز خالص');
    final saved = jsonDecode(raw!) as Map<String, dynamic>;
    expect((saved['events'] as List).length, 2, reason: 'المواعيد مش في النسخة المحفوظة');
    expect((saved['transactions'] as List).length, 2, reason: 'الحركات مش في النسخة المحفوظة');
    expect((saved['people'] as List).length, 1, reason: 'الناس مش في النسخة المحفوظة');
    final savedProfile = saved['profile'] as Map<String, dynamic>;
    expect(savedProfile['workStartHour'], 8, reason: 'ساعات العمل مش في النسخة المحفوظة');
    expect(savedProfile['vacationStudyMinutes'], 120, reason: 'الإجازة مش في النسخة المحفوظة');
    final savedSettings = saved['settings'] as Map<String, dynamic>;
    expect(savedSettings['appLockEnabled'], isTrue, reason: 'القفل مش في النسخة المحفوظة');
  });

  test('نفس الترتيب، وبعدها إعادة تشغيل: كل حاجة لسه موجودة', () async {
    final n = _seeded();
    // أرقامه هو: من ١١ لـ ١٠، والجمعة بس يوم إجازة (يعني الشغل سبت لحد خميس).
    n.updateProfile(n.state.profile.copyWith(
      workStartHour: 11,
      workEndHour: 22,
      workDays: const ['السبت', 'الأحد', 'الإثنين', 'الثلاثاء', 'الأربعاء', 'الخميس'],
    ));
    n.updateProfile(n.state.profile.copyWith(vacationStudyMinutes: 120));
    n.updateSettings(n.state.settings.copyWith(appLockEnabled: true));
    await Future<void>.delayed(const Duration(milliseconds: 300));

    // «إعادة تشغيل»: نوتيفاير جديد بيقرأ من نفس النسخة المحفوظة.
    final restarted = FekraNotifier();
    await restarted.hydrateFromLocalAndDb();
    expect(restarted.state.events.map((e) => e.id), ['e1', 'e2'],
        reason: 'المواعيد ضاعت بعد إعادة التشغيل');
    expect(restarted.state.transactions.length, 2,
        reason: 'الحركات ضاعت بعد إعادة التشغيل');
    expect(restarted.state.people.length, 1);
    expect(restarted.state.profile.workStartHour, 11,
        reason: 'ساعات العمل رجعت لقيمتها القديمة بعد إعادة التشغيل');
    expect(restarted.state.profile.workEndHour, 22,
        reason: 'نهاية الشغل رجعت ١٧ بدل ٢٢ بعد إعادة التشغيل');
    expect(restarted.state.profile.workDays, isNot(contains('الجمعة')),
        reason: 'الجمعة رجعت يوم شغل بعد إعادة التشغيل');
    expect(restarted.state.profile.workDays.length, 6);
    expect(restarted.state.profile.vacationStudyMinutes, 120,
        reason: 'الإجازة رجعت لقيمتها القديمة بعد إعادة التشغيل');
    expect(restarted.state.settings.appLockEnabled, isTrue,
        reason: 'قفل التطبيق اتشال بعد إعادة التشغيل');
  });

  test('حفظين ورا بعض بسرعة: النسخة المحفوظة الأخيرة فيها الاتنين', () async {
    final n = _seeded();
    final p0 = n.state.profile;

    // ضغطتين على «حفظ» بفارق ضئيل: دي الحالة اللي بتعمل سباق بين حفظين.
    n.updateProfile(p0.copyWith(workStartHour: 7, workEndHour: 14));
    n.updateProfile(n.state.profile.copyWith(vacationStudyMinutes: 180));
    await Future<void>.delayed(const Duration(milliseconds: 300));

    final prefs = await SharedPreferences.getInstance();
    final saved = jsonDecode(prefs.getString(_storageKey)!) as Map<String, dynamic>;
    final savedProfile = saved['profile'] as Map<String, dynamic>;
    expect(savedProfile['workStartHour'], 7);
    expect(savedProfile['vacationStudyMinutes'], 180,
        reason: 'الحفظ اللي بعده كتب نسخة قديمة فوق الجديدة');
    _expectNothingLost(n, 'حفظين ورا بعض');
  });
}
