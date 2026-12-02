import 'package:flutter_test/flutter_test.dart';
import 'package:fekra/features/ai_companion/models/companion_message.dart';

void main() {
  test('companion message keeps diary, progress, and next step when persisted', () {
    final original = CompanionMessage(
      role: 'assistant',
      text: 'واضح إنك اتقدمت النهارده.',
      createdAt: DateTime(2026, 12, 2, 18, 30),
      journalEntry: 'خلصت أول خطوة من خطتك.',
      progressNote: 'أنجزت أول درس.',
      nextStep: 'راجع الملاحظات لمدة عشر دقائق.',
    );

    final restored = CompanionMessage.fromJson(original.toJson());

    expect(restored.role, original.role);
    expect(restored.text, original.text);
    expect(restored.createdAt, original.createdAt);
    expect(restored.journalEntry, original.journalEntry);
    expect(restored.progressNote, original.progressNote);
    expect(restored.nextStep, original.nextStep);
  });
}
