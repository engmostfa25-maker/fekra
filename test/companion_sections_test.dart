import 'package:fekra/features/ai_companion/services/companion_context.dart';
import 'package:fekra/features/goal_plan/goal_plan_models.dart';
import 'package:fekra/models/fekra_models.dart';
import 'package:fekra/models/kids_models.dart';
import 'package:fekra/providers/fekra_provider.dart';
import 'package:flutter_test/flutter_test.dart';

UserProfile _profile() => const UserProfile(
      fullName: 'مصطفى',
      profession: 'مهندس',
      monthlySalary: 20000,
      salaryDay: 28,
      workDays: ['الأحد', 'الاثنين'],
      workStartHour: 9,
      workEndHour: 17,
      targetSkill: 'فلاتر',
    );

void main() {
  final now = DateTime(2026, 12, 3, 16, 0);

  test('الالتزامات بتيجي واحدة واحدة، مش إجمالي بس', () {
    final state = FekraState(
      profile: _profile(),
      settings: AppSettings(lastSyncTime: DateTime(2026, 12, 1)),
      vault: const EmergencyVaultConfig(),
      commitments: const [
        CommitmentItem(
          id: 'c1',
          title: 'قسط التلاجة',
          type: CommitmentType.installment,
          monthlyAmount: 900,
          totalMonths: 12,
          remainingMonths: 5,
          dueDay: 10,
        ),
      ],
    );
    final ctx = buildCompanionContext(state, now);
    final list = (ctx['commitments_detail'] as List).cast<Map>();
    expect(list.length, 1);
    expect(list.first['title'], 'قسط التلاجة');
    expect(list.first['monthly_amount'], 900);
    expect(list.first['months_left'], 5);
    expect(list.first['due_day'], 10);
  });

  test('شغل الحر: العميل والمتبقي', () {
    final state = FekraState(
      profile: _profile(),
      settings: AppSettings(lastSyncTime: DateTime(2026, 12, 1)),
      vault: const EmergencyVaultConfig(),
      projects: [
        FreelanceProject(
          id: 'pr1',
          client: 'شركة النور',
          title: 'تطبيق توصيل',
          startDate: DateTime(2026, 11, 1),
          dueDate: DateTime(2026, 12, 20),
          totalAmount: 15000,
          receivedAmount: 6000,
        ),
      ],
    );
    final ctx = buildCompanionContext(state, now);
    final p = (ctx['projects'] as List).cast<Map>().single;
    expect(p['client'], 'شركة النور');
    expect(p['total'], 15000);
    expect(p['received'], 6000);
    expect(p['remaining'], 9000);
    expect(p['delivered'], false);
  });

  test('الأولاد ودروسهم بمبلغ كل درس ويومه', () {
    final state = FekraState(
      profile: _profile(),
      settings: AppSettings(lastSyncTime: DateTime(2026, 12, 1)),
      vault: const EmergencyVaultConfig(),
      kids: const [Kid(id: 'k1', name: 'يوسف', age: 9)],
      kidLessons: const [
        KidLesson(
          id: 'l1',
          kidId: 'k1',
          subject: 'رياضيات',
          teacher: 'أستاذ سامي',
          place: 'السنتر',
          day: 'السبت',
          hour: 16,
          minute: 30,
          amount: 300,
          billing: 'monthly',
          eventIds: [],
        ),
      ],
    );
    final ctx = buildCompanionContext(state, now);
    final kid = (ctx['kids'] as List).cast<Map>().single;
    expect(kid['name'], 'يوسف');
    final lesson = (kid['lessons'] as List).cast<Map>().single;
    expect(lesson['subject'], 'رياضيات');
    expect(lesson['amount'], 300);
    expect(lesson['day'], 'السبت');
    expect(lesson['time'], '16:30');
    expect(lesson['billing'], 'monthly');
  });

  test('الاشتراك والإعدادات والشهور اللي فاتت', () {
    final state = FekraState(
      profile: _profile(),
      settings: AppSettings(
        lastSyncTime: DateTime(2026, 12, 1),
        isPro: true,
        proExpiresAt: '2027-12-08',
        mealsEnabled: true,
      ),
      vault: const EmergencyVaultConfig(),
      muslim: const {'cityName': 'المنصورة', 'isEnabled': true, 'enableAdhanSound': true},
      transactions: [
        FekraTransaction(
          id: 't1',
          type: TransactionType.expense,
          amount: 4000,
          category: 'أكل',
          description: 'شهر فات',
          date: DateTime(2026, 11, 10),
        ),
      ],
    );
    final ctx = buildCompanionContext(state, now);
    expect((ctx['subscription'] as Map)['is_pro'], true);
    expect((ctx['subscription'] as Map)['expires_at'], '2027-12-08');
    expect((ctx['work'] as Map)['salary_day'], 28);
    expect((ctx['work'] as Map)['days'], ['الأحد', 'الاثنين']);
    expect((ctx['meals'] as Map)['enabled'], true);
    expect((ctx['muslim'] as Map)['city'], 'المنصورة');
    final history = (ctx['monthly_history'] as List).cast<Map>();
    expect(history.single['month'], '2026-11');
    expect(history.single['spent'], 4000);
  });
}
