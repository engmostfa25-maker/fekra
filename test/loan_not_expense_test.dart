// باج من موبايله على ٢٨٦: «عايزك تعمل لي سلفه باسم محمد نزار قيمه 500 جنيه»
// اتقرت «فهمتها 500 جنيه مصروف». السلفة مش مصروف، ومكانها دفتر الشخص.
import 'package:fekra/features/ai_companion/services/companion_context.dart';
import 'package:fekra/features/ai_companion/services/offline_layer0.dart';
import 'package:fekra/models/fekra_models.dart';
import 'package:fekra/providers/fekra_provider.dart';
import 'package:fekra/render/views_preview.dart';
import 'package:flutter_test/flutter_test.dart';

FekraState _state() => FekraState(
      profile: previewProfile,
      settings: AppSettings(lastSyncTime: DateTime(2026, 12, 13, 7, 0)),
      vault: const EmergencyVaultConfig(),
      people: const [],
    );

Map<String, dynamic> _ctx(FekraState s, String text) =>
    buildCompanionContext(s, DateTime(2026, 12, 13, 7, 0));

void main() {
  final cases = <String, String>{
    'عايزك تعمل لي سلفه باسم محمد نزار قيمه 500 جنيه': 'محمد نزار',
    'سلفت محمود ٣٠٠ جنيه': 'محمود',
    'سلفته ٢٠٠ جنيه': '',
    'قرض ١٠٠٠ جنيه لمحمود منصور': 'محمود منصور',
    'دين ٥٠٠ جنيه على كريم': '',
    'خد مني ٢٠٠ جنيه': '',
    'أديت فلوس لسارة ٤٠٠ جنيه': 'سارة',
  };

  cases.forEach((sentence, person) {
    test('سلفة مش مصروف: $sentence', () {
      final s = _state();
      final r = offlineLayer0(sentence, _ctx(s, sentence));
      expect(r, isNotNull, reason: 'الجملة لازم تتقرا محليًا مش تروح مصروف');
      final reply = r!.reply;
      final action = r.actionText;
      expect(reply.contains('مصروف'), isFalse,
          reason: 'السلفة ما تتقراش مصروف. الرد كان: $reply');
      expect(action.contains('سجل مصروف'), isFalse,
          reason: 'الأمر ما يبقاش مصروف. الأمر كان: $action');
      if (person.isNotEmpty) {
        expect('$reply $action', contains(person),
            reason: 'اسم الشخص لازم يفضل في الاقتراح');
      }
    });
  });

  test('السلفة بتتسجل على جهة الشخص في الأمر', () {
    final s = _state();
    const sentence = 'عايزك تعمل لي سلفه باسم محمد نزار قيمه 500 جنيه';
    final r = offlineLayer0(sentence, _ctx(s, sentence))!;
    expect(r.actionText, startsWith('سلفت محمد نزار'));
    expect(r.actionText, contains('500'));
  });
}
