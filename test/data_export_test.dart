import 'package:fekra/core/services/data_export.dart';
import 'package:fekra/models/fekra_models.dart';
import 'package:fekra/providers/fekra_provider.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('buildCsv contains transactions and events with escaping', () {
    final state = FekraState(
      profile: const UserProfile(
        fullName: 'مستعبدة',
        profession: '',
        currency: 'ج.م',
        monthlySalary: 0,
        salaryDay: 1,
        workDays: ['الأحد'],
        workStartHour: 9,
        workEndHour: 17,
        targetSkill: '',
      ),
      settings: AppSettings(lastSyncTime: DateTime(2026,12,3)),
      vault: const EmergencyVaultConfig(),
      transactions: [
        FekraTransaction(
          id: '1',
          type: TransactionType.expense,
          amount: 250.5,
          category: 'أكل',
          description: 'قال "أهلا", وراح',
          date: DateTime(2026, 12, 1, 14, 30),
        ),
      ],
      events: [
        FekraEvent(
          id: 'e1',
          title: 'محاضرة',
          type: EventType.personal,
          startTime: DateTime(2026, 12, 2, 10),
          endTime: DateTime(2026, 12, 2, 12),
        ),
      ],
    );
    final csv = DataExport.buildCsv(state);
    expect(csv.contains('المعاملات'), true);
    expect(csv.contains('المواعيد'), true);
    expect(csv.contains('250.50'), true);
    // quotes doubled and field quoted
    expect(csv.contains('"قال ""أهلا"", وراح"'), true);
    expect(csv.contains('محاضرة'), true);
  });
}
