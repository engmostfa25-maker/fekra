import 'dart:io';

import 'package:fekra/features/goal_plan/goal_plan_models.dart';
import 'package:fekra/features/goal_plan/plan_estimates.dart';
import 'package:flutter_test/flutter_test.dart';

PlanEstimates _load() =>
    PlanEstimates.fromJsonString(File(PlanEstimates.assetPath).readAsStringSync());

/// بيعلّم المراحل الجاهزة بالاسم زي ما المستخدم بيعمل في الشاشة.
GoalPlan _withReady(GoalPlan plan, Set<String> readyIds) => plan.copyWith(
      stages: [
        for (final s in plan.stages) s.copyWith(ready: readyIds.contains(s.id)),
      ],
    );

void main() {
  final estimates = _load();

  test('ملف التقديرات بيحمّل ويجمع صح', () {
    expect(estimates.version, 1);
    expect(estimates.presets.length, 4);

    final wedding = estimates.presetById('wedding')!;
    final cafe = estimates.presetById('cafe')!;

    final weddingPlan = wedding.toPlan(goalId: 'g1', monthlyAmount: 12500);
    final cafePlan = cafe.toPlan(goalId: 'g2', monthlyAmount: 12500);

    // الجواز: 450,000 + 212,000 + 180,000 + 120,000 + 60,000
    expect(weddingPlan.total, 1022000);
    // الكافيه: 36,000 + 12,000 + 250,000 + 180,000 + 60,000 + 25,000 + 90,000
    expect(cafePlan.total, 653000);

    expect(planSumCheck(weddingPlan), lessThan(kPlanSumTolerance));
    expect(planSumCheck(cafePlan), lessThan(kPlanSumTolerance));
  });

  test('الناقص بيحسب المراحل اللي مش جاهزة بس', () {
    final wedding = estimates.presetById('wedding')!;
    final plan = _withReady(
      wedding.toPlan(goalId: 'g1', monthlyAmount: 12500),
      {'apartment', 'finishing', 'gifts'},
    );

    // الجاهز: 450,000 + 180,000 + 60,000
    expect(plan.readyTotal, 690000);
    expect(plan.readyCount, 3);
    // اللي مش جاهز: 212,000 + 120,000
    expect(plan.notReadyTotal, 332000);
    // الناقص بعد 65,000 محوش
    expect(plan.remaining(65000), 267000);
    // 267,000 ÷ 12,500 = 21.36 → 22 شهر
    expect(plan.monthsFor(65000), 22);
  });

  test('الخطة الشهرية بتتحسب على الناقص مش على الإجمالي', () {
    final cafe = estimates.presetById('cafe')!;
    final plan = cafe.toPlan(goalId: 'g2', monthlyAmount: 12500);

    expect(plan.notReadyTotal, 653000);
    expect(plan.remaining(19160), 633840);
    expect(plan.monthsFor(19160), 51);
    // لو مفيش قسط شهري، مفيش شهور
    expect(plan.copyWith(monthlyAmount: 0).monthsFor(19160), 0);
  });

  test('الحصالة اللي عدّت الناقص مابتطلعش رقم سالب', () {
    final cafe = estimates.presetById('cafe')!;
    final plan = cafe.toPlan(goalId: 'g2', monthlyAmount: 12500);
    expect(plan.remaining(700000), 0);
    expect(plan.monthsFor(700000), 0);
  });

  test('تعديل بند بيغيّر الإجمالي والناقص مع بعض', () {
    final cafe = estimates.presetById('cafe')!;
    final plan = cafe.toPlan(goalId: 'g2', monthlyAmount: 12500);
    final stages = [...plan.stages];
    final items = [...stages.first.items];
    items[0] = items[0].copyWith(amount: 200000, edited: true);
    stages[0] = stages[0].copyWith(items: items);
    final edited = plan.copyWith(stages: stages);

    expect(edited.total, 673000);
    expect(planSumCheck(edited), lessThan(kPlanSumTolerance));
    expect(edited.remaining(19160), 653840);
  });

  test('الخطة بترجع زي ما اتخزنت', () {
    final wedding = estimates.presetById('wedding')!;
    final plan = _withReady(
      wedding.toPlan(goalId: 'g1', monthlyAmount: 12500),
      {'apartment'},
    );
    final back = GoalPlan.fromJson(plan.toJson())!;

    expect(back.total, plan.total);
    expect(back.goalId, 'g1');
    expect(back.readyCount, 1);
    expect(back.stages.first.items.length, plan.stages.first.items.length);
    expect(back.monthlyAmount, 12500);
  });
}
