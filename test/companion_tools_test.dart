import 'dart:io';

// أدوات ميرا والبوابات: الأرقام من السطور، ومفيش كتابة من غير موافقة.
import 'package:fekra/features/ai_companion/services/companion_gates.dart';
import 'package:fekra/features/ai_companion/services/companion_tools.dart';
import 'package:fekra/models/fekra_models.dart';
import 'package:fekra/providers/fekra_provider.dart';
import 'package:fekra/render/views_preview.dart';
import 'package:flutter_test/flutter_test.dart';

final _clock = DateTime(2026, 12, 10, 13, 0);

FekraState _state() => FekraState(
      profile: previewProfile,
      settings: AppSettings(lastSyncTime: DateTime(2026, 12, 9)),
      vault: const EmergencyVaultConfig(),
      clock: () => _clock,
      people: const [
        PersonAccount(
            id: 'p_ehab',
            name: 'إيهاب',
            phone: '01000000001',
            relationTag: 'صاحب',
            netBalance: 10000),
        PersonAccount(
            id: 'p_mahmoud',
            name: 'محمود منصور',
            phone: '01000000002',
            relationTag: 'زميل',
            netBalance: -800),
      ],
      transactions: [
        FekraTransaction(
          id: 't1',
          type: TransactionType.expense,
          amount: 10000,
          category: 'شخصي',
          date: DateTime(2026, 11, 2),
          description: 'سلفة',
          personName: 'إيهاب',
          debtDirection: 'theyOwe',
        ),
        FekraTransaction(
          id: 't2',
          type: TransactionType.income,
          amount: 500,
          category: 'شخصي',
          date: DateTime(2026, 10, 20),
          description: 'رجّع جزء',
          personName: 'إيهاب',
          debtDirection: 'theyOwe',
        ),
        FekraTransaction(
          id: 't3',
          type: TransactionType.expense,
          amount: 120,
          category: 'أكل',
          date: DateTime(2026, 12, 9),
          description: 'غدا',
        ),
      ],
      commitments: const [
        CommitmentItem(
          id: 'c1',
          title: 'جمعية',
          type: CommitmentType.gameya,
          monthlyAmount: 500,
          totalMonths: 10,
          remainingMonths: 4,
          dueDay: 5,
        ),
      ],
      goals: const [
        SavingsGoal(
          id: 'g1',
          title: 'لابتوب',
          targetAmount: 20000,
          savedAmount: 4000,
          planType: 'monthly',
          monthlyAllocation: 1000,
        ),
      ],
      projects: [
        FreelanceProject(
          id: 'pr1',
          client: 'شركة النور',
          title: 'موقع',
          startDate: DateTime(2026, 11, 1),
          dueDate: DateTime(2026, 12, 20),
          totalAmount: 6000,
          receivedAmount: 2000,
        ),
      ],
    );

void main() {
  test('get_person_ledger بيرجع السطور بالتاريخ والمبلغ والاتجاه', () {
    final state = _state();
    final r = executeCompanionTool(state, 'get_person_ledger', {'person': 'إيهاب'},
        now: _clock)!;
    expect(r.data['found'], true);
    expect(r.data['name'], 'إيهاب');
    final records = (r.data['records'] as List).cast<Map<String, dynamic>>();
    expect(records.length, 2);
    expect(records.first['date'], '2026-11-02');
    expect(records.first['amount'], 10000);
    expect(records.first['direction'], 'theyOwe');
    expect(r.data['first_recorded_date'], '2026-10-20');
  });

  test('get_person_ledger لشخص مش موجود بيقول مش لاقيه ومش بيخترع رقم', () {
    final state = _state();
    final r = executeCompanionTool(state, 'get_person_ledger', {'person': 'كريم'},
        now: _clock)!;
    expect(r.data['found'], false);
    expect(r.numbers.contains('10000'), false);
  });

  test('get_transactions بيفلتر بالفترة والنوع', () {
    final state = _state();
    final r = executeCompanionTool(
        state,
        'get_transactions',
        {'from': '2026-12-01', 'to': '2026-12-10', 'type': 'expense'},
        now: _clock)!;
    final rows = (r.data['rows'] as List).cast<Map<String, dynamic>>();
    expect(rows.length, 1);
    expect(rows.first['amount'], 120);
    expect(r.data['total'], 120);
  });

  test('get_debts_summary بيجمع من السطور', () {
    final state = _state();
    final r = executeCompanionTool(state, 'get_debts_summary', {}, now: _clock)!;
    expect(r.data['owed_to_user_total'], 10000);
    expect(r.data['user_owes_total'], 800);
    expect(r.data['net_total'], 9200);
    expect(r.data['people_count'], 2);
  });

  test('propose_transaction مش بيحفظ حاجة', () {
    final state = _state();
    final before = FekraNotifier().debugEncodeState(state);
    final r = executeCompanionTool(
        state,
        'propose_transaction',
        {'type': 'expense', 'amount': 50, 'note': 'قهوة'},
        now: _clock)!;
    expect(r.data['saved'], false);
    expect(r.data['summary'], contains('50'));
    final after = FekraNotifier().debugEncodeState(state);
    expect(after, before);
  });

  group('البوابات', () {
    test('G1: رقم في السجلات بيعدي', () {
      final state = _state();
      final r = executeCompanionTool(
          state, 'get_person_ledger', {'person': 'إيهاب'},
          now: _clock)!;
      final out = applyCompanionGates(
        draft: 'إيهاب ليك عنده 10000 جنيه، آخر سطر بتاريخ 2026-11-02.',
        results: [r],
        personName: 'إيهاب',
      );
      expect(out.clean, true, reason: out.violations.toString());
    });

    test('G1: رقم مش في السجلات بيتبدل بسطر فيه أحدث حركة', () {
      final state = _state();
      final r = executeCompanionTool(
          state, 'get_person_ledger', {'person': 'إيهاب'},
          now: _clock)!;
      final out = applyCompanionGates(
        draft: 'إيهاب ليك عنده 15000 جنيه.',
        results: [r],
        personName: 'إيهاب',
      );
      expect(out.replaced, true);
      expect(out.text, contains('10000'));
      expect(out.text.contains('15000'), false);
    });

    test('G2: ذكر شخص تاني في سؤال عن شخص بيتبدل', () {
      final state = _state();
      final r = executeCompanionTool(
          state, 'get_person_ledger', {'person': 'إيهاب'},
          now: _clock)!;
      final out = applyCompanionGates(
        draft: 'إيهاب عنده 10000، ومحمود منصور كمان عنده حساب.',
        results: [r],
        personName: 'إيهاب',
        otherPeopleNames: ['محمود منصور'],
      );
      expect(out.replaced, true);
      expect(out.text, contains('إيهاب'));
    });

    test('G3: ادعاء الحفظ من غير حفظ بيتحول لسؤال', () {
      final state = _state();
      final r = executeCompanionTool(
          state,
          'propose_transaction',
          {'type': 'expense', 'amount': 50, 'note': 'قهوة'},
          now: _clock)!;
      final out = applyCompanionGates(
        draft: 'سجلت المصروف 50 جنيه.',
        results: [r],
      );
      expect(out.replaced, true);
      expect(out.text, contains('أثبتها'));
    });

    test('G4: نفي السجل وهو موجود بيتبدل', () {
      final state = _state();
      final r = executeCompanionTool(
          state, 'get_person_ledger', {'person': 'إيهاب'},
          now: _clock)!;
      final out = applyCompanionGates(
        draft: 'المعلومة دي مش مسجلة عندي.',
        results: [r],
        personName: 'إيهاب',
      );
      expect(out.replaced, true);
      expect(out.text.contains('مش مسجلة'), false);
      expect(out.text, contains('سطور'));
    });

    test('رد نضيف بيعدي زي ما هو', () {
      final state = _state();
      final r = executeCompanionTool(state, 'get_goals', {}, now: _clock)!;
      const draft = 'محوّش للابتوب 4000 من 20000.';
      final out = applyCompanionGates(draft: draft, results: [r]);
      expect(out.replaced, false);
      expect(out.text, draft);
    });
  });

  test('الأرقام العربية الهندية بتتحول قبل المقارنة', () {
    expect(numbersIn('١٠٬٠٠٠ جنيه'), ['10000']);
    expect(normalizeDigits('٥٠'), '50');
  });

  test('cost_ceiling: نفس أرقام plan_quotas بالظبط (المدفوع 200، المجاني 30)', () {
    // الأرقام بتتقري من ملف الهجرة اللي بيعمل update للجدول، مش مكتوبة هنا،
    // فمستحيل الاختبار والفاتورة يختلفوا.
    final sql = File('supabase/migrations/20261210_plan_quotas_200_30.sql')
        .readAsStringSync();
    int quota(String pattern) {
      final m = RegExp(pattern).firstMatch(sql);
      expect(m, isNotNull, reason: 'مفيش $pattern في ملف الهجرة');
      return int.parse(m!.group(1)!);
    }

    final freeUnits = quota(r"monthly_messages = (\d+)[^;]*?plan = 'free'");
    final paidUnits = quota(
        r"monthly_messages = (\d+)[^;]*?plan IN \('monthly', 'yearly'\)");
    final priceEgp = quota(r'at (\d+) EGP');
    expect(freeUnits, 30, reason: 'المجاني');
    expect(paidUnits, 200, reason: 'المدفوع');
    expect(priceEgp, 69, reason: 'سعر الباقة');

    // نفس أسعار الـ edge function بالظبط.
    const liteIn = 0.30, liteOut = 2.50;
    const strongIn = 0.75, strongOut = 3.75;
    const inTokens = 1100;
    const outTokens = 110;
    const strongShare = 0.30;
    double turnCost(double i, double o) =>
        inTokens * i / 1e6 + outTokens * o / 1e6;
    final blended = strongShare * turnCost(strongIn, strongOut) +
        (1 - strongShare) * turnCost(liteIn, liteOut);

    // الصوت بيتحسب ضعف، و60% من الوحدات صوت: v = 0.3U، t = 0.4U.
    const ttsSeconds = 2.5;
    const ttsPerSecond = 0.00025;
    const egp = 54.07;
    double monthEgp(int units) {
      final voice = units * 0.3;
      final typed = units * 0.4;
      final chat = (voice + typed) * blended;
      final tts = voice * ttsSeconds * ttsPerSecond;
      return (chat + tts) * egp;
    }

    final paidCost = monthEgp(paidUnits);
    final netPerUser = priceEgp * 0.85; // بعد 15% جوجل
    expect(paidCost, lessThan(10.0), reason: 'تكلفة شهر مدفوع بالجنيه');
    expect(netPerUser - paidCost, greaterThan(45.0), reason: 'الهامش');

    final freeCost = monthEgp(freeUnits);
    expect(freeCost, lessThan(2.0), reason: 'تكلفة شهر مجاني بالجنيه');
  });
}
