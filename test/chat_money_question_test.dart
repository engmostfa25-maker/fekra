// اللي حصل على ٢٨٢: "بتاعه ايه ال 20 الف" اتقرا مصروف ٢٠ جنيه، و"حساب محمود
// منصور" ضيّع العملية المعلّقة.
import 'package:fekra/features/ai_companion/services/companion_context.dart';
import 'package:fekra/features/ai_companion/services/offline_layer0.dart';
import 'package:fekra/models/fekra_models.dart';
import 'package:fekra/providers/fekra_provider.dart';
import 'package:fekra/render/views_preview.dart';
import 'package:flutter_test/flutter_test.dart';

const _mahmoud = PersonAccount(
    id: 'p1', name: 'محمود منصور', phone: '0100', relationTag: 'زميل', netBalance: 20000);

FekraState _state() => FekraState(
      profile: previewProfile,
      settings: AppSettings(lastSyncTime: DateTime(2026, 12, 13, 7, 0)),
      vault: const EmergencyVaultConfig(),
      people: const [_mahmoud],
    );

Map<String, dynamic> _ctx(FekraState s, String text) {
  final ctx = buildCompanionContext(s, DateTime(2026, 12, 13, 7, 0));
  final focus = buildPersonFocus(s, text);
  if (focus != null) {
    ctx['person_focus'] = focus;
    ctx.remove('debts_owed_to_user');
    ctx.remove('debts_user_owes');
  }
  return ctx;
}

void main() {
  test('سؤال عن الـ20 الف بيرد رصيد، مش مصروف', () {
    final s = _state();
    const q = 'بتاعه ايه ال 20 الف جنيه اللي عند محمود منصور';
    final r = offlineLayer0(q, _ctx(s, q));
    expect(r, isNotNull, reason: 'لازم يرد رصيد من البيانات المحلية');
    expect(r!.reply, contains('محمود منصور'));
    expect(r.reply, contains('20000'));
    expect(r.actionText, isEmpty, reason: 'مفيش عملية تتسجل من سؤال');
  });

  test('أمر تسجيل بالاسم لسه بيعمل اقتراح', () {
    final s = _state();
    const q = 'وعايز اسجل 5000 جنيه';
    final r = offlineLayer0(q, _ctx(s, q));
    expect(r, isNotNull);
    expect(r!.actionText, isNotEmpty);
    expect(r.actionText, contains('5000'));
  });

  test('"20 الف" في أمر بقت 20000', () {
    final s = _state();
    const q = 'سجل مصروف 20 الف جنيه';
    final r = offlineLayer0(q, _ctx(s, q));
    expect(r, isNotNull);
    expect(r!.actionText, contains('20000'));
    expect(r.actionText, isNot(contains('20 ')));
  });
}
