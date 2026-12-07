import 'package:fekra/features/ai_router/models/parsed_command_models.dart';
import 'package:fekra/features/ai_router/save_summary.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('summary names what was saved', () {
    final r = ParsedCommandResponse(
      transcribedText: 'x',
      transactions: [ParsedTransactionItem(type: 'expense', amount: 250, category: 'food', note: 'غداء')],
      events: [ParsedEventItem(title: 'دكتور', category: 'appointment', startTime: DateTime(2026, 12, 3, 16, 0), durationMinutes: 30, reminderType: 'notification')],
    );
    expect(buildSaveSummary(r), 'تم حفظ: مصروف 250 ج.م (غداء) • دكتور 4:00 م');
    expect(buildSaveSummary(ParsedCommandResponse(transcribedText: 'x')), 'تم الحفظ');
  });
}
