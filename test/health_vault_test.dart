// الخزنة الصحية: اللي بيتبعت، واللي بيترجع، وإن الجهاز بيكسب.
import 'package:fekra/features/cycle/cycle_models.dart';
import 'package:fekra/features/health/health_models.dart';
import 'package:fekra/features/health/health_vault_service.dart';
import 'package:fekra/features/medications/models/medication_models.dart';
import 'package:fekra/models/fekra_models.dart';
import 'package:fekra/providers/fekra_provider.dart';
import 'package:fekra/render/views_preview.dart';
import 'package:flutter_test/flutter_test.dart';

FekraState _base() => FekraState(
      profile: previewProfile,
      settings: AppSettings(lastSyncTime: DateTime(2026, 12, 14)),
      vault: const EmergencyVaultConfig(),
    );

void main() {
  test('اللي بيتبعت فيه الأربعة بس', () {
    final s = _base().copyWith(
      water: const WaterLog(byDay: {'2026-12-14': 500}),
      weight: WeightLog(entries: [WeightEntry(date: DateTime(2026, 12, 14), kg: 80.5)]),
    );
    final payload = healthPayloadOf(s);
    expect(payload.keys.toSet(), {'medications', 'cycle', 'water', 'weight'});
    expect(payload['water'], isNotNull);
    expect(payload['weight'], isNotNull);
    // ومفيش أي حاجة تانية من الحالة (فلوس، مواعيد، بروفايل)
    expect(payload.toString().contains('12000'), isFalse);
    expect(payload.toString().contains('مصطفى'), isFalse);
  });

  test('التغيير الصحي بس هو اللي بيتبعت', () {
    final a = _base();
    final b = a.copyWith(water: const WaterLog(byDay: {'2026-12-14': 250}));
    expect(healthChanged(a, b), isTrue);
    final c = a.copyWith(isGuest: !a.isGuest);
    expect(healthChanged(a, c), isFalse);
  });

  test('الاسترجاع بيرجّع الداتا زي ما هي', () {
    final source = _base().copyWith(
      water: const WaterLog(byDay: {'2026-12-14': 750}),
      weight: WeightLog(entries: [WeightEntry(date: DateTime(2026, 12, 14), kg: 80.5)]),
      cycle: CycleLog(lastStart: DateTime(2026, 12, 1)),
    );
    final payload = healthPayloadOf(source);
    final restored = applyHealthPayload(_base(), payload);
    expect(restored.water.byDay['2026-12-14'], 750);
    expect(restored.weight.latest, 80.5);
    expect(healthPayloadOf(restored), payload);
  });

  test('لو الجهاز فيه داتا، مش بنستورد', () {
    expect(hasLocalHealth(_base()), isFalse);
    expect(hasLocalHealth(_base().copyWith(water: const WaterLog(byDay: {'2026-12-14': 1}))), isTrue);
    expect(
        hasLocalHealth(_base().copyWith(
            weight: WeightLog(entries: [WeightEntry(date: DateTime(2026, 12, 14), kg: 80)]))),
        isTrue);
    expect(hasLocalHealth(_base().copyWith(cycle: CycleLog(lastStart: DateTime(2026, 12, 1)))), isTrue);
    expect(
        hasLocalHealth(_base().copyWith(
            medications: const MedicationBook(plans: [
              MedicationPlan(id: 'p1', name: 'دوا')
            ]))),
        isTrue);
  });
}
