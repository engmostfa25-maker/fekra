// نطاق السؤال عن شخص واحد: رد عن الشخص اللي اتسأل عنه بس، من غير دفتر الناس كله.
import 'package:fekra/features/ai_companion/services/companion_context.dart';
import 'package:fekra/features/ai_companion/services/offline_layer0.dart';
import 'package:fekra/models/fekra_models.dart';
import 'package:fekra/providers/fekra_provider.dart';
import 'package:fekra/render/views_preview.dart';
import 'package:flutter_test/flutter_test.dart';

const _ehab = PersonAccount(
  id: 'p_ehab',
  name: 'إيهاب',
  phone: '01000000001',
  relationTag: 'صاحب',
  netBalance: 350,
);
const _mahmoud = PersonAccount(
  id: 'p_mahmoud',
  name: 'محمود منصور',
  phone: '01000000002',
  relationTag: 'زميل',
  netBalance: -800,
);
const _sara = PersonAccount(
  id: 'p_sara',
  name: 'سارة',
  phone: '01000000003',
  relationTag: 'أخت',
  netBalance: 1200,
);

FekraState _state([List<PersonAccount> people = const [_ehab, _mahmoud, _sara]]) =>
    FekraState(
      profile: previewProfile,
      settings: AppSettings(lastSyncTime: DateTime(2026, 12, 9, 16, 0)),
      vault: const EmergencyVaultConfig(),
      people: people,
    );

/// نفس اللي الشات بيعمله: بيبني السياق، ولو الكلام فيه اسم شخص بيركّز عليه
/// ويشيل دفتر الناس كله.
Map<String, dynamic> _contextFor(FekraState state, String text) {
  final ctx = buildCompanionContext(state, DateTime(2026, 12, 9, 16, 0));
  final focus = buildPersonFocus(state, text);
  if (focus != null) {
    ctx['person_focus'] = focus;
    ctx.remove('debts_owed_to_user');
    ctx.remove('debts_user_owes');
  }
  return ctx;
}

String? _answer(FekraState state, String text) =>
    offlineLayer0(text, _contextFor(state, text))?.reply;

void main() {
  test('سؤال عن إيهاب بيرد عن إيهاب بس', () {
    final state = _state();
    for (final q in [
      'إيهاب مديونلي كام؟',
      'إيهاب عليه كام؟',
      'حساب إيهاب كام؟',
    ]) {
      final a = _answer(state, q);
      // ignore: avoid_print
      print('Q: $q\nA: $a\n');
      expect(a, isNotNull, reason: 'لازم يرد محلياً مش يسيبها للموديل');
      expect(a, contains('إيهاب'));
      expect(a, isNot(contains('محمود')));
      expect(a, isNot(contains('سارة')));
    }
  });

  test('محمود منصور بالاسم الكامل بيرد عنه هو بس', () {
    final a = _answer(_state(), 'محمود منصور حسابه كام؟');
    // ignore: avoid_print
    print('Q: محمود منصور حسابه كام؟\nA: $a\n');
    expect(a, contains('محمود منصور'));
    expect(a, isNot(contains('إيهاب')));
    expect(a, isNot(contains('سارة')));
  });

  test('الاسم اللي بين اتنين بيسأل مين، من غير أرصدة', () {
    final state = _state(const [
      _ehab,
      PersonAccount(
        id: 'p_ehab2',
        name: 'إيهاب حسن',
        phone: '01000000009',
        relationTag: 'جار',
        netBalance: -60,
      ),
      _mahmoud,
    ]);
    final a = _answer(state, 'إيهاب مديونلي كام؟');
    // ignore: avoid_print
    print('Q: إيهاب مديونلي كام؟ (اسم متكرر)\nA: $a\n');
    expect(a, contains('تقصد مين'));
    expect(a, isNot(contains('350')));
    expect(a, isNot(contains('60')));
  });

  test('سؤال عام لسه بيجيب القايمة كلها', () {
    final state = _state();
    final ctx = _contextFor(state, 'مين مديونلي في الحسابات كلها؟');
    expect(ctx['debts_owed_to_user'], isNotNull);
    expect(ctx['person_focus'], isNull);
  });
}
