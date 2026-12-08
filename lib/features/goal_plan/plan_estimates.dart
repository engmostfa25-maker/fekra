import 'dart:convert';

import 'package:flutter/services.dart' show rootBundle;

import 'goal_plan_models.dart';

/// ملف التقديرات: أرقام جاهزة (تقديرية) لكل نوع خطة، في ملف واحد بإصدار.
/// تحديث الأرقام = تحديث الملف ورقم الإصدار، من غير أي كود جديد.
class PlanEstimates {
  final int version;
  final String updatedAt;
  final String note;
  final List<PlanPreset> presets;

  const PlanEstimates({
    required this.version,
    required this.updatedAt,
    required this.note,
    required this.presets,
  });

  static const String assetPath = 'assets/plan/plan_estimates.json';

  static PlanEstimates fromJsonString(String raw) {
    final map = jsonDecode(raw) as Map<String, dynamic>;
    final presets = <PlanPreset>[];
    final list = map['presets'];
    if (list is List) {
      for (final row in list) {
        if (row is Map) {
          final preset = PlanPreset.fromJson(Map<String, dynamic>.from(row));
          if (preset != null) presets.add(preset);
        }
      }
    }
    return PlanEstimates(
      version: (map['version'] as num?)?.toInt() ?? 0,
      updatedAt: map['updatedAt'] as String? ?? '',
      note: map['note'] as String? ?? '',
      presets: presets,
    );
  }

  static Future<PlanEstimates> load() async =>
      fromJsonString(await rootBundle.loadString(assetPath));

  List<PlanPreset> byKind(String kind) =>
      [for (final p in presets) if (p.kind == kind) p];

  PlanPreset? presetById(String id) {
    for (final p in presets) {
      if (p.id == id) return p;
    }
    return null;
  }
}
