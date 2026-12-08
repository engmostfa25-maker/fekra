/// خطة تكاليف الهدف الكبير: مراحل، كل مرحلة فيها بنود بأسعار تقديرية
/// المستخدم بيقدر يغيّرها. الخطة نفسها مش بتلمس أي فلوس:
/// بتكتب `targetAmount` و`monthlyAllocation` على الهدف وخلاص.
library;

import 'dart:math' as math;

class PlanItem {
  final String id;
  final String title;
  final double amount;
  /// الرقم ده المستخدم غيّره بنفسه (مش تقدير جاهز).
  final bool edited;

  const PlanItem({
    required this.id,
    required this.title,
    required this.amount,
    this.edited = false,
  });

  PlanItem copyWith({String? title, double? amount, bool? edited}) => PlanItem(
        id: id,
        title: title ?? this.title,
        amount: amount ?? this.amount,
        edited: edited ?? this.edited,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'amount': amount,
        'edited': edited,
      };

  static PlanItem? fromJson(Map<String, dynamic> map) {
    final id = map['id'] as String?;
    final title = map['title'] as String?;
    if (id == null || title == null) return null;
    return PlanItem(
      id: id,
      title: title,
      amount: (map['amount'] as num?)?.toDouble() ?? 0,
      edited: map['edited'] == true,
    );
  }
}

class PlanStage {
  final String id;
  final String title;
  /// «جاهز» = اتقرر وخلص، مش إنه مدفوع. مفيش أي حركة فلوس هنا.
  final bool ready;
  final List<PlanItem> items;

  const PlanStage({
    required this.id,
    required this.title,
    required this.items,
    this.ready = false,
  });

  double get total => items.fold(0.0, (sum, item) => sum + item.amount);

  PlanStage copyWith({String? title, bool? ready, List<PlanItem>? items}) =>
      PlanStage(
        id: id,
        title: title ?? this.title,
        ready: ready ?? this.ready,
        items: items ?? this.items,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'ready': ready,
        'items': items.map((i) => i.toJson()).toList(),
      };

  static PlanStage? fromJson(Map<String, dynamic> map) {
    final id = map['id'] as String?;
    final title = map['title'] as String?;
    if (id == null || title == null) return null;
    final items = <PlanItem>[];
    final raw = map['items'];
    if (raw is List) {
      for (final row in raw) {
        if (row is Map) {
          final item = PlanItem.fromJson(Map<String, dynamic>.from(row));
          if (item != null) items.add(item);
        }
      }
    }
    return PlanStage(
      id: id,
      title: title,
      ready: map['ready'] == true,
      items: items,
    );
  }
}

class GoalPlan {
  final String id;
  final String goalId;
  final String presetId;
  final String kind; // personal | business
  final String title;
  final List<PlanStage> stages;
  final double monthlyAmount;

  const GoalPlan({
    required this.id,
    required this.goalId,
    required this.presetId,
    required this.kind,
    required this.title,
    required this.stages,
    required this.monthlyAmount,
  });

  double get total => stages.fold(0.0, (sum, stage) => sum + stage.total);

  double get readyTotal => stages
      .where((stage) => stage.ready)
      .fold(0.0, (sum, stage) => sum + stage.total);

  double get notReadyTotal => stages
      .where((stage) => !stage.ready)
      .fold(0.0, (sum, stage) => sum + stage.total);

  int get readyCount => stages.where((stage) => stage.ready).length;

  /// الناقص = اللي لسه مش جاهز ناقص اللي محوش في الحصالة.
  /// المراحل الجاهزة مش بتتحسب هنا خالص.
  double remaining(double saved) {
    final left = notReadyTotal - saved;
    return left > 0 ? left : 0;
  }

  /// عدد الشهور = الناقص ÷ القسط الشهري، مقرّب لفوق.
  int monthsFor(double saved) {
    if (monthlyAmount <= 0) return 0;
    return (remaining(saved) / monthlyAmount).ceil();
  }

  GoalPlan copyWith({
    String? title,
    List<PlanStage>? stages,
    double? monthlyAmount,
    String? goalId,
  }) =>
      GoalPlan(
        id: id,
        goalId: goalId ?? this.goalId,
        presetId: presetId,
        kind: kind,
        title: title ?? this.title,
        stages: stages ?? this.stages,
        monthlyAmount: monthlyAmount ?? this.monthlyAmount,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'goalId': goalId,
        'presetId': presetId,
        'kind': kind,
        'title': title,
        'stages': stages.map((s) => s.toJson()).toList(),
        'monthlyAmount': monthlyAmount,
      };

  static GoalPlan? fromJson(Map<String, dynamic> map) {
    final id = map['id'] as String?;
    if (id == null || id.isEmpty) return null;
    final stages = <PlanStage>[];
    final raw = map['stages'];
    if (raw is List) {
      for (final row in raw) {
        if (row is Map) {
          final stage = PlanStage.fromJson(Map<String, dynamic>.from(row));
          if (stage != null) stages.add(stage);
        }
      }
    }
    return GoalPlan(
      id: id,
      goalId: map['goalId'] as String? ?? '',
      presetId: map['presetId'] as String? ?? '',
      kind: map['kind'] as String? ?? 'personal',
      title: map['title'] as String? ?? '',
      stages: stages,
      monthlyAmount: (map['monthlyAmount'] as num?)?.toDouble() ?? 0,
    );
  }

  static List<GoalPlan> listFromJson(dynamic raw) {
    if (raw is! List) return const [];
    final out = <GoalPlan>[];
    for (final row in raw) {
      if (row is Map) {
        final plan = GoalPlan.fromJson(Map<String, dynamic>.from(row));
        if (plan != null) out.add(plan);
      }
    }
    return out;
  }
}

/// قالب جاهز من ملف التقديرات: مراحل وبنود بأسعار تقديرية.
class PlanPreset {
  final String id;
  final String kind;
  final String title;
  final String subtitle;
  final List<PlanStage> stages;

  const PlanPreset({
    required this.id,
    required this.kind,
    required this.title,
    required this.subtitle,
    required this.stages,
  });

  static PlanPreset? fromJson(Map<String, dynamic> map) {
    final id = map['id'] as String?;
    final title = map['title'] as String?;
    if (id == null || title == null) return null;
    final stages = <PlanStage>[];
    final raw = map['stages'];
    if (raw is List) {
      for (final row in raw) {
        if (row is Map) {
          final stage = PlanStage.fromJson(Map<String, dynamic>.from(row));
          if (stage != null) stages.add(stage);
        }
      }
    }
    return PlanPreset(
      id: id,
      kind: map['kind'] as String? ?? 'personal',
      title: title,
      subtitle: map['subtitle'] as String? ?? '',
      stages: stages,
    );
  }

  GoalPlan toPlan({required String goalId, required double monthlyAmount}) =>
      GoalPlan(
        id: DateTime.now().microsecondsSinceEpoch.toString(),
        goalId: goalId,
        presetId: id,
        kind: kind,
        title: title,
        stages: stages,
        monthlyAmount: monthlyAmount,
      );
}

/// أرقام الخطة بتتحسب هنا بس، عشان الاختبارات تتحاسب على نفس الكود.
double planMonthsCeil(double remaining, double monthly) {
  if (monthly <= 0 || remaining <= 0) return 0;
  return (remaining / monthly).ceilToDouble();
}

/// الفرق بين الإجمالي ومجموع البنود، بيتأكد إن الشاشة بتجمع صح.
double planSumCheck(GoalPlan plan) {
  var sum = 0.0;
  for (final stage in plan.stages) {
    for (final item in stage.items) {
      sum += item.amount;
    }
  }
  return (sum - plan.total).abs();
}

/// أكبر فرق مسموح بين الإجمالي ومجموع البنود (كسور الفلوس).
const double kPlanSumTolerance = 0.01;

double planShare(double part, double whole) {
  if (whole <= 0) return 0;
  final share = part / whole;
  return math.min(1, math.max(0, share));
}

/// رقم بفواصل الآلاف زي ما بيتعرض في الشاشة.
String moneyText(double value) {
  final rounded = value.round().toString();
  final buffer = StringBuffer();
  for (var i = 0; i < rounded.length; i++) {
    if (i > 0 && (rounded.length - i) % 3 == 0) buffer.write(',');
    buffer.write(rounded[i]);
  }
  return buffer.toString();
}
