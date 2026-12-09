import 'dart:io';

import 'package:fekra/features/ai_companion/services/companion_context.dart';
import 'package:fekra/models/fekra_models.dart';
import 'package:fekra/providers/fekra_provider.dart';
import 'package:flutter_test/flutter_test.dart';

/// الحارس على العقد بين التطبيق وسيرفر companion-chat.
///
/// السبب: العميل كان بيبعت upcoming_events_7d و top_categories_this_month و
/// budget_used_percent، والسيرفر كان بيقرأ upcoming_events و top_category و
/// budget_used_pct. النتيجة إن الموديل كان بياخد later_events_count رقم من غير
/// عنوان موعد واحد، ومحدش لاحظ لأن layer0 على الجهاز كان بيرد من نفس الـJSON.
/// الاختبارات دي بتفشل لو الاسمين اختلفوا تاني في أي اتجاه.
void main() {
  final serverFile = File('supabase/functions/companion-chat/index.ts');
  final serverSrc = serverFile.readAsStringSync();
  final clientSrc = File('lib/features/ai_companion/services/companion_context.dart')
          .readAsStringSync() +
      File('lib/features/ai_companion/screens/voice_companion_screen.dart')
          .readAsStringSync();

  List<String> contractKeys() {
    final m = RegExp(r'CLIENT_CONTEXT_KEYS\s*=\s*\[([\s\S]*?)\]').firstMatch(serverSrc);
    expect(m, isNotNull, reason: 'مفيش قايمة CLIENT_CONTEXT_KEYS في السيرفر');
    return RegExp(r'"([a-z_0-9]+)"')
        .allMatches(m!.group(1)!)
        .map((e) => e.group(1)!)
        .toList();
  }

  List<String> derivedKeys() {
    final m = RegExp(r'SERVER_DERIVED_KEYS\s*=\s*\[([\s\S]*?)\]').firstMatch(serverSrc);
    expect(m, isNotNull, reason: 'مفيش قايمة SERVER_DERIVED_KEYS في السيرفر');
    return RegExp(r'"([a-z_0-9]+)"')
        .allMatches(m!.group(1)!)
        .map((e) => e.group(1)!)
        .toList();
  }

  test('السيرفر مبيقرأش أي مفتاح مش في العقد', () {
    final contract = contractKeys().toSet();
    final derived = derivedKeys().toSet();
    final reads = RegExp(r'ctxObj\.([a-z_0-9]+)')
        .allMatches(serverSrc)
        .map((m) => m.group(1)!)
        .toSet();
    final missing = reads.difference(contract).difference(derived);
    expect(missing, isEmpty,
        reason: 'السيرفر بيقرأ مفاتيح مش في العقد ومش بيبنيها بنفسه: $missing');
  });

  test('كل مفتاح في العقد العميل بيبعته فعلاً بنفس الاسم', () {
    final missing = [
      for (final k in contractKeys())
        if (!clientSrc.contains("'$k'")) k
    ];
    expect(missing, isEmpty,
        reason: 'مفاتيح في عقد السيرفر ومش موجودة في كود العميل: $missing');
  });

  test('المفاتيح اللي كانت بتضيع بتوصل ببيانات حقيقية', () {
    final now = DateTime(2026, 12, 3, 16, 0);
    FekraEvent event(String id, DateTime s) => FekraEvent(
          id: id,
          title: 'موعد $id',
          type: EventType.personal,
          startTime: s,
          endTime: s.add(const Duration(hours: 1)),
        );
    final state = FekraState(
      profile: const UserProfile(
        fullName: 'Mr مصطفى أبو الدهب',
        profession: 'مبرمج',
        monthlySalary: 20000,
        salaryDay: 28,
        workDays: ['الأحد'],
        workStartHour: 9,
        workEndHour: 17,
        targetSkill: 'فلاتر',
      ),
      settings: AppSettings(
        lastSyncTime: DateTime(2026, 11, 30),
        monthlyBudgetLimit: 10000,
      ),
      vault: const EmergencyVaultConfig(),
      transactions: [
        FekraTransaction(
          id: '1',
          type: TransactionType.expense,
          amount: 400,
          category: 'مواصلات',
          description: 'تاكسي',
          date: now,
        ),
      ],
      events: [event('a', now.add(const Duration(days: 2)))],
      people: const [
        PersonAccount(
            id: 'p', name: 'أحمد', phone: '', relationTag: '', netBalance: 200),
      ],
      goals: const [
        SavingsGoal(
          id: 'g',
          title: 'لابتوب',
          targetAmount: 40000,
          savedAmount: 10000,
          planType: 'x',
          monthlyAllocation: 2000,
        ),
      ],
    );

    final ctx = buildCompanionContext(state, now);

    // الأسماء اللي السيرفر بيقرأها.
    expect(ctx['upcoming_events_7d'], isNotEmpty);
    expect((ctx['upcoming_events_7d'] as List).first['title'], 'موعد a');
    expect(ctx['top_categories_this_month'], isNotEmpty);
    expect(ctx['budget_used_percent'], isA<int>());

    // الاسم من غير لقب.
    expect(ctx['first_name'], 'مصطفى');
  });

  test('اسم فاضي أو ألقاب بس بيرجع فاضي، مش اسم مخترع', () {
    expect(companionFirstName('Mr'), '');
    expect(companionFirstName('   '), '');
    expect(companionFirstName('أ.د محمد'), 'محمد');
    expect(companionFirstName('Eng. Mostafa Abo Eldahab'), 'Mostafa');
    expect(companionFirstName('مصطفى'), 'مصطفى');
  });
}
