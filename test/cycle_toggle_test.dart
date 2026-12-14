// متابعة الدورة: مقفولة افتراضيًا، والقفل مش بيمسح داتا.
import 'package:fekra/features/cycle/cycle_models.dart';
import 'package:fekra/models/fekra_models.dart';
import 'package:fekra/providers/fekra_provider.dart';
import 'package:fekra/render/views_preview.dart';
import 'package:flutter_test/flutter_test.dart';

FekraState _state({bool tracking = false, CycleLog? cycle}) => FekraState(
      profile: previewProfile,
      settings: AppSettings(
          lastSyncTime: DateTime(2026, 12, 14), cycleTrackingEnabled: tracking),
      vault: const EmergencyVaultConfig(),
      cycle: cycle,
    );

void main() {
  test('مقفولة افتراضيًا', () {
    final s = _state();
    expect(s.settings.cycleTrackingEnabled, isFalse);
  });

  test('القفل مش بيمسح البيانات المحلية', () {
    final log = CycleLog(lastStart: DateTime(2026, 12, 1));
    final on = _state(tracking: true, cycle: log);
    final off = on.copyWith(
        settings: on.settings.copyWith(cycleTrackingEnabled: false));
    expect(off.settings.cycleTrackingEnabled, isFalse);
    expect(off.cycle, isNotNull);
    expect(off.cycle!.lastStart, DateTime(2026, 12, 1));
  });

  test('التفعيل بيرجع زي ما هو', () {
    final on = _state(tracking: true);
    final again = on.copyWith(
        settings: on.settings.copyWith(cycleTrackingEnabled: true));
    expect(again.settings.cycleTrackingEnabled, isTrue);
  });
}
