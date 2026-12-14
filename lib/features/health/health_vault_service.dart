import 'dart:convert';

import 'package:supabase_flutter/supabase_flutter.dart';

import '../../providers/fekra_provider.dart';
import '../cycle/cycle_models.dart';
import '../health/health_models.dart';
import '../medications/models/medication_models.dart';

/// خزنة الداتا الصحية على السيرفر.
///
/// الجهاز هو المصدر الأساسي: الداتا بتتكتب محليًا الأول، ولو النت موجود
/// بتتبعت للسيرفر مشفّرة (التشفير على السيرفر بمفتاح في الخزنة، والدوال هي
/// اللي بتشفّر وتفك، والجدول نفسه مقفول على العميل).
class HealthVaultService {
  HealthVaultService([SupabaseClient? client])
      : supabase = client ?? Supabase.instance.client;

  final SupabaseClient supabase;

  /// مهلة قصيرة: لو السيرفر اتأخر، الحياة بتكمل من غير المزامنة.
  static const Duration timeout = Duration(seconds: 5);

  Future<int?> save(Map<String, dynamic> payload) async {
    final data = await supabase
        .rpc('health_save', params: {'p_payload': payload})
        .timeout(timeout);
    if (data is int) return data;
    return int.tryParse('$data');
  }

  /// بيرجّع الـpayload مفكوك، أو null لو مفيش نسخة.
  Future<Map<String, dynamic>?> load() async {
    final data = await supabase.rpc('health_load').timeout(timeout);
    if (data == null) return null;
    final map = Map<String, dynamic>.from(data as Map);
    final payload = map['payload'];
    if (payload is! Map) return null;
    return Map<String, dynamic>.from(payload);
  }
}

/// الجزء الصحي من الحالة، وده اللي بيتشفّر ويترفع.
Map<String, dynamic> healthPayloadOf(FekraState s) => {
      'medications': s.medications.toJson(),
      'cycle': s.cycle?.toJson(),
      'water': s.water.toJson(),
      'weight': s.weight.toJson(),
    };

/// هل الحالة الصحية اتغيرت؟ (عشان منبعتش على السيرفر مع كل تعديل تاني)
bool healthChanged(FekraState a, FekraState b) =>
    jsonEncode(healthPayloadOf(a)) != jsonEncode(healthPayloadOf(b));

/// كل جزء صحي وفاضي على الجهاز، لوحده.
///
/// قبل كده كان فيه حكم واحد لكل الداتا الصحية: لو الجهاز فيه أي حاجة،
/// مبنستوردش أي حاجة. فموبايل جديد عليه كوباية مية واحدة كان بيقفل استرجاع
/// الدوا وسجل الدورة من السيرفر. الفصل بقى لكل مفتاح لوحده.
bool _emptyMeds(FekraState s) => s.medications.plans.isEmpty;
bool _emptyCycle(FekraState s) => s.cycle == null;
bool _emptyWater(FekraState s) => s.water.byDay.isEmpty;
bool _emptyWeight(FekraState s) => s.weight.entries.isEmpty;

/// فيه أي داتا صحية على الجهاز؟
bool hasLocalHealth(FekraState s) =>
    !_emptyMeds(s) || !_emptyCycle(s) || !_emptyWater(s) || !_emptyWeight(s);

/// اللي ناقص على الجهاز من نسخة السيرفر، مفتاح مفتاح.
///
/// الجهاز بيكسب في المفتاح اللي عنده، والسيرفر بيكمّل اللي فاضي. يعني الدوا
/// بيرجع على موبايل جديد حتى لو المية أو الوزن اتسجلوا عليه قبل الاسترجاع.
Map<String, dynamic> missingHealthFrom(
    FekraState s, Map<String, dynamic> payload) {
  final out = <String, dynamic>{};
  if (_emptyMeds(s) && payload['medications'] != null) {
    out['medications'] = payload['medications'];
  }
  if (_emptyCycle(s) && payload['cycle'] != null) {
    out['cycle'] = payload['cycle'];
  }
  if (_emptyWater(s) && payload['water'] != null) {
    out['water'] = payload['water'];
  }
  if (_emptyWeight(s) && payload['weight'] != null) {
    out['weight'] = payload['weight'];
  }
  return out;
}

/// بيدمج اللي جاي من السيرفر في الحالة.
FekraState applyHealthPayload(FekraState s, Map<String, dynamic> payload) {
  var next = s;
  final meds = payload['medications'];
  if (meds != null) {
    next = next.copyWith(medications: MedicationBook.fromJson(meds));
  }
  final cycle = payload['cycle'];
  if (cycle != null) {
    final parsed = CycleLog.fromJson(cycle);
    if (parsed != null) next = next.copyWith(cycle: parsed);
  }
  final water = payload['water'];
  if (water != null) {
    next = next.copyWith(water: WaterLog.fromJson(water));
  }
  final weight = payload['weight'];
  if (weight != null) {
    next = next.copyWith(weight: WeightLog.fromJson(weight));
  }
  return next;
}
