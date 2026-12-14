import 'package:flutter/foundation.dart';

/// حالة جرعة واحدة في يوم معيّن.
enum DoseStatus { taken, away, upcoming, due, late }

/// جرعة محسوبة لليوم الحالي: الدوا والوقت والحالة.
class Dose {
  final String planId;
  final String planName;
  final String amount;
  final String time;

  /// الوقت المجدول فعلًا في اليوم اللي بنحسب عليه.
  final DateTime scheduledAt;
  final DoseStatus status;
  final DateTime? takenAt;

  const Dose({
    required this.planId,
    required this.planName,
    required this.amount,
    required this.time,
    required this.scheduledAt,
    required this.status,
    this.takenAt,
  });

  bool get needsAction =>
      status == DoseStatus.upcoming || status == DoseStatus.due || status == DoseStatus.late;
}

/// دواء واحد: اسمه وجرعته والمواعيد اللي بيتاخد فيها كل يوم.
///
/// السجل بيتخزن بمفتاح «اليوم|الوقت» عشان جرعة يوم معيّن تتعرف لوحدها، والسجل
/// محلي بالكامل ومتزامن مع الحالة: مفيش أي نداء سيرفر ولا استدعاء موديل.
class MedicationPlan {
  final String id;
  final String name;

  /// «قرص»، «نص قرص»، «٥ مل».
  final String amount;

  /// مواعيد يومية بصيغة HH:mm.
  final List<String> times;
  final String note;

  /// 'diabetes' أو 'pressure' أو 'other' أو فاضي.
  final String condition;
  final bool active;

  /// مفتاح الجرعة -> وقت ما اتاخدت فعلًا (ISO).
  final Map<String, String> taken;

  /// مفتاح الجرعة -> وقت ما المستخدم قال «أنا بره ومعييش العلاج».
  final Map<String, String> away;

  const MedicationPlan({
    required this.id,
    required this.name,
    this.amount = 'قرص',
    this.times = const ['08:00'],
    this.note = '',
    this.condition = '',
    this.active = true,
    this.taken = const {},
    this.away = const {},
  });

  static String dayKey(DateTime now) {
    final m = now.month.toString().padLeft(2, '0');
    final d = now.day.toString().padLeft(2, '0');
    return '${now.year}-$m-$d';
  }

  static String doseKey(DateTime now, String time) => '${dayKey(now)}|$time';

  MedicationPlan copyWith({
    String? name,
    String? amount,
    List<String>? times,
    String? note,
    String? condition,
    bool? active,
    Map<String, String>? taken,
    Map<String, String>? away,
  }) {
    return MedicationPlan(
      id: id,
      name: name ?? this.name,
      amount: amount ?? this.amount,
      times: times ?? this.times,
      note: note ?? this.note,
      condition: condition ?? this.condition,
      active: active ?? this.active,
      taken: taken ?? this.taken,
      away: away ?? this.away,
    );
  }

  /// جرعات النهاردة مرتبة بالساعة.
  List<Dose> dosesOn(DateTime now, {Duration grace = const Duration(minutes: 45)}) {
    final list = <Dose>[];
    for (final time in times) {
      final parts = time.split(':');
      final hour = int.tryParse(parts.first) ?? 8;
      final minute = parts.length > 1 ? int.tryParse(parts[1]) ?? 0 : 0;
      final at = DateTime(now.year, now.month, now.day, hour, minute);
      final key = doseKey(now, time);
      final takenIso = taken[key];
      final awayIso = away[key];
      DoseStatus status;
      DateTime? takenAt;
      if (takenIso != null) {
        status = DoseStatus.taken;
        takenAt = DateTime.tryParse(takenIso);
      } else if (awayIso != null) {
        status = DoseStatus.away;
      } else if (now.isBefore(at)) {
        status = DoseStatus.upcoming;
      } else if (now.difference(at) <= grace) {
        status = DoseStatus.due;
      } else {
        status = DoseStatus.late;
      }
      list.add(Dose(
        planId: id,
        planName: name,
        amount: amount,
        time: time,
        scheduledAt: at,
        status: status,
        takenAt: takenAt,
      ));
    }
    list.sort((a, b) => a.scheduledAt.compareTo(b.scheduledAt));
    return list;
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'amount': amount,
        'times': times,
        'note': note,
        'condition': condition,
        'active': active,
        'taken': taken,
        'away': away,
      };

  static MedicationPlan fromJson(Map<String, dynamic> json) {
    Map<String, String> stringMap(dynamic raw) {
      if (raw is! Map) return const {};
      return raw.map((k, v) => MapEntry(k.toString(), v.toString()));
    }

    return MedicationPlan(
      id: (json['id'] ?? '').toString(),
      name: (json['name'] ?? '').toString(),
      amount: (json['amount'] ?? 'قرص').toString(),
      times: (json['times'] as List?)?.map((e) => e.toString()).toList() ?? const ['08:00'],
      note: (json['note'] ?? '').toString(),
      condition: (json['condition'] ?? '').toString(),
      active: json['active'] as bool? ?? true,
      taken: stringMap(json['taken']),
      away: stringMap(json['away']),
    );
  }

  static List<MedicationPlan> listFromJson(dynamic raw) {
    if (raw is! List) return const [];
    return raw
        .whereType<Map>()
        .map((e) => MedicationPlan.fromJson(Map<String, dynamic>.from(e)))
        .where((p) => p.id.isNotEmpty && p.name.trim().isNotEmpty)
        .toList();
  }
}

/// دفتر الأدوية: كل الخطط، وجرعات النهاردة كلها في لستة واحدة مرتبة.
class MedicationBook {
  final List<MedicationPlan> plans;

  const MedicationBook({this.plans = const []});

  List<MedicationPlan> get active => plans.where((p) => p.active).toList();

  List<Dose> dosesOn(DateTime now) {
    final list = <Dose>[];
    for (final plan in active) {
      list.addAll(plan.dosesOn(now));
    }
    list.sort((a, b) => a.scheduledAt.compareTo(b.scheduledAt));
    return list;
  }

  int takenCount(DateTime now) =>
      dosesOn(now).where((d) => d.status == DoseStatus.taken).length;

  /// جرعات محتاجة تصرّف دلوقتي: واجبة أو متأخرة.
  List<Dose> pendingNow(DateTime now) => dosesOn(now)
      .where((d) => d.status == DoseStatus.due || d.status == DoseStatus.late)
      .toList();

  Dose? nextDose(DateTime now) {
    for (final dose in dosesOn(now)) {
      if (dose.status == DoseStatus.upcoming) return dose;
    }
    return null;
  }

  Map<String, dynamic> toJson() => {'plans': plans.map((p) => p.toJson()).toList()};

  static MedicationBook fromJson(dynamic raw) {
    if (raw is Map) {
      return MedicationBook(plans: MedicationPlan.listFromJson(raw['plans']));
    }
    return const MedicationBook();
  }
}

/// مواصفة تنبيه جرعة، بتروح لخدمة التنبيهات من غير ما تعرف الشاشات.
@immutable
class MedAlarmSpec {
  final String planId;
  final String name;
  final String amount;
  final String time;

  const MedAlarmSpec({
    required this.planId,
    required this.name,
    required this.amount,
    required this.time,
  });
}
