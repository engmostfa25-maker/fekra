import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../models/fekra_models.dart';
import '../../providers/fekra_provider.dart';
import 'goal_plan_models.dart';
import 'plan_estimates.dart';

/// شاشة خطة التكاليف لهدف كبير: مراحل وبنود بأسعار تقديرية،
/// والمستخدم بيعدّل أي رقم. الشاشة دي مابتلمسش فلوس:
/// بتكتب إجمالي الخطة والقسط الشهري على الهدف، وخلاص.
class GoalPlanScreen extends ConsumerStatefulWidget {
  final SavingsGoal goal;
  /// تقديرات جاهزة (بتحقن في الاختبارات)؛ في التطبيق بتتحمّل من ملف الأصول.
  final PlanEstimates? estimates;

  const GoalPlanScreen({super.key, required this.goal, this.estimates});

  @override
  ConsumerState<GoalPlanScreen> createState() => _GoalPlanScreenState();
}

class _GoalPlanScreenState extends ConsumerState<GoalPlanScreen> {
  PlanEstimates? _estimates;
  GoalPlan? _plan;
  bool _loading = true;

  static const Color _blue = Color(0xFF007AFF);
  static const Color _green = Color(0xFF34C759);
  static const Color _orange = Color(0xFFFF9500);
  static const Color _ink = Color(0xFF1A1D21);
  static const Color _muted = Color(0xFF6B7280);

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    PlanEstimates? estimates = widget.estimates;
    if (estimates == null) {
      try {
        estimates = await PlanEstimates.load();
      } catch (_) {
        estimates = null;
      }
    }
    final existing = ref
        .read(fekraProvider)
        .goalPlans
        .where((p) => p.goalId == widget.goal.id)
        .toList();
    if (!mounted) return;
    setState(() {
      _estimates = estimates;
      _plan = existing.isEmpty ? null : existing.last;
      _loading = false;
    });
  }

  String get _cur => ref.read(fekraProvider).profile.currency;

  void _startFrom(PlanPreset preset) {
    final saved = widget.goal.savedAmount;
    final total = preset.stages.fold(0.0, (sum, s) => sum + s.total);
    var monthly = widget.goal.monthlyAllocation;
    if (monthly <= 0 && total > 0) {
      monthly = ((total - saved) / 12).ceilToDouble();
    }
    setState(() {
      _plan = preset.toPlan(goalId: widget.goal.id, monthlyAmount: monthly);
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      appBar: AppBar(
        title: const Text('خطة التكاليف'),
        leadingWidth: 104,
        leading: CupertinoButton(
          padding: const EdgeInsets.symmetric(horizontal: 8),
          onPressed: () => Navigator.pop(context),
          child: const Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(CupertinoIcons.back, color: _blue, size: 22),
              Flexible(
                child: Text(
                  'رجوع',
                  style: TextStyle(color: _blue, fontSize: 14, fontFamily: 'Cairo'),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
        ),
      ),
      body: _loading
          ? const Center(child: CupertinoActivityIndicator())
          : Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 680),
                child: _plan == null ? _presetPicker() : _planEditor(),
              ),
            ),
      bottomNavigationBar: (_loading || _plan == null) ? null : _bottomBar(),
    );
  }

  Widget _presetPicker() {
    final theme = Theme.of(context);
    final estimates = _estimates;
    if (estimates == null) {
      return const Center(child: Text('تعذر تحميل التقديرات', style: TextStyle(fontFamily: 'Cairo')));
    }
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
      physics: const BouncingScrollPhysics(),
      children: [
        Text(
          'اختار نوع الخطة',
          style: TextStyle(
            fontFamily: 'Cairo',
            fontSize: 17,
            fontWeight: FontWeight.w700,
            color: theme.colorScheme.onSurface,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          'الأرقام جوه الخطة تقديرية، وتقدر تغيّر أي بند بنفسك.',
          style: TextStyle(fontFamily: 'Cairo', fontSize: 12.5, color: _muted),
        ),
        const SizedBox(height: 14),
        for (final preset in estimates.presets) ...[
          GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () => _startFrom(preset),
            child: Container(
              margin: const EdgeInsets.only(bottom: 10),
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: theme.colorScheme.surface,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: theme.colorScheme.outlineVariant),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          preset.title,
                          style: TextStyle(
                            fontFamily: 'Cairo',
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                            color: theme.colorScheme.onSurface,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          preset.subtitle,
                          style: const TextStyle(fontFamily: 'Cairo', fontSize: 11.5, color: _muted),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(
                        '${moneyText(preset.stages.fold(0.0, (s, st) => s + st.total))} $_cur',
                        style: const TextStyle(
                          fontFamily: 'Cairo',
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: _ink,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'تقديري',
                        style: TextStyle(fontFamily: 'Cairo', fontSize: 10.5, color: _muted.withValues(alpha: 0.9)),
                      ),
                    ],
                  ),
                  const SizedBox(width: 4),
                  const Icon(CupertinoIcons.chevron_left, size: 16, color: _muted),
                ],
              ),
            ),
          ),
        ],
      ],
    );
  }

  Widget _planEditor() {
    final plan = _plan!;
    final theme = Theme.of(context);
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
      physics: const BouncingScrollPhysics(),
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                plan.title,
                style: TextStyle(
                  fontFamily: 'Cairo',
                  fontSize: 17,
                  fontWeight: FontWeight.w700,
                  color: theme.colorScheme.onSurface,
                ),
              ),
            ),
            GestureDetector(
              onTap: () => setState(() => _plan = null),
              behavior: HitTestBehavior.opaque,
              child: const Padding(
                padding: EdgeInsets.symmetric(horizontal: 2, vertical: 2),
                child: Text(
                  'غيّر النوع',
                  style: TextStyle(fontFamily: 'Cairo', fontSize: 12, fontWeight: FontWeight.w600, color: _blue),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 4),
        Text(
          'دوس على أي مبلغ تغيّره. "جاهز" يعني اتقرر وخلص — مش معناه إنه مدفوع، ومفيش فلوس بتتحرك من هنا.',
          style: TextStyle(fontFamily: 'Cairo', fontSize: 11.5, height: 1.5, color: _muted),
        ),
        const SizedBox(height: 14),
        for (var i = 0; i < plan.stages.length; i++) _stageCard(plan, i),
        const SizedBox(height: 4),
        Text(
          'الأرقام تقديرية ومصدرها ملف التقديرات في التطبيق (إصدار ${_estimates?.version ?? 1}).',
          style: TextStyle(fontFamily: 'Cairo', fontSize: 10.5, color: _muted),
        ),
      ],
    );
  }

  Widget _stageCard(GoalPlan plan, int index) {
    final stage = plan.stages[index];
    final theme = Theme.of(context);
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 8),
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: theme.colorScheme.outlineVariant),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  stage.title,
                  style: TextStyle(
                    fontFamily: 'Cairo',
                    fontSize: 14.5,
                    fontWeight: FontWeight.w700,
                    color: theme.colorScheme.onSurface,
                  ),
                ),
              ),
              Text(
                '${moneyText(stage.total)} $_cur',
                style: const TextStyle(fontFamily: 'Cairo', fontSize: 12.5, fontWeight: FontWeight.w700, color: _ink),
              ),
            ],
          ),
          const SizedBox(height: 6),
          GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () {
              final stages = [...plan.stages];
              stages[index] = stage.copyWith(ready: !stage.ready);
              setState(() => _plan = plan.copyWith(stages: stages));
            },
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: (stage.ready ? _green : _orange).withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(20),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    stage.ready ? CupertinoIcons.check_mark_circled_solid : CupertinoIcons.circle,
                    size: 13,
                    color: stage.ready ? _green : _orange,
                  ),
                  const SizedBox(width: 4),
                  Text(
                    stage.ready ? 'جاهز' : 'مش جاهز',
                    style: TextStyle(
                      fontFamily: 'Cairo',
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: stage.ready ? _green : _orange,
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 4),
          for (var j = 0; j < stage.items.length; j++) _itemRow(plan, index, j),
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: CupertinoButton(
              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
              minimumSize: Size.zero,
              onPressed: () => _addItem(plan, index),
              child: const Text(
                '+ بند',
                style: TextStyle(fontFamily: 'Cairo', fontSize: 12, fontWeight: FontWeight.w600, color: _blue),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _itemRow(GoalPlan plan, int stageIndex, int itemIndex) {
    final stage = plan.stages[stageIndex];
    final item = stage.items[itemIndex];
    final theme = Theme.of(context);
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => _editAmount(plan, stageIndex, itemIndex),
      onLongPress: () => _removeItem(plan, stageIndex, itemIndex),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 7),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    item.title,
                    style: TextStyle(fontFamily: 'Cairo', fontSize: 13, color: theme.colorScheme.onSurface),
                  ),
                  if (item.edited)
                    const Text('بتقديرك', style: TextStyle(fontFamily: 'Cairo', fontSize: 10, color: _blue)),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Text(
              '${moneyText(item.amount)} $_cur',
              style: TextStyle(
                fontFamily: 'Cairo',
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
                color: item.edited ? _blue : _muted,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _bottomBar() {
    final plan = _plan!;
    final theme = Theme.of(context);
    final saved = widget.goal.savedAmount;
    final remaining = plan.remaining(saved);
    final months = plan.monthsFor(saved);

    return Container(
      padding: EdgeInsets.fromLTRB(16, 12, 16, 12 + MediaQuery.of(context).padding.bottom),
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        border: Border(top: BorderSide(color: theme.colorScheme.outlineVariant)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          _barRow('الإجمالي التقديري', '${moneyText(plan.total)} $_cur', bold: true),
          if (plan.readyCount > 0)
            _barRow('جاهز (${plan.readyCount} من ${plan.stages.length})', '${moneyText(plan.readyTotal)} $_cur', color: _green),
          _barRow('محوش في الحصالة', '${moneyText(saved)} $_cur'),
          _barRow('الناقص', '${moneyText(remaining)} $_cur', color: _orange, bold: true),
          const SizedBox(height: 6),
          GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: _editMonthly,
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              decoration: BoxDecoration(color: _blue, borderRadius: BorderRadius.circular(14)),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Flexible(
                    child: Text(
                      'خطة شهرية: ${moneyText(plan.monthlyAmount)} × $months شهر',
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontFamily: 'Cairo',
                        fontSize: 13.5,
                        fontWeight: FontWeight.w700,
                        color: Colors.white,
                      ),
                    ),
                  ),
                  const SizedBox(width: 6),
                  const Icon(CupertinoIcons.pencil, size: 13, color: Colors.white),
                ],
              ),
            ),
          ),
          const SizedBox(height: 8),
          SizedBox(
            width: double.infinity,
            child: CupertinoButton(
              color: _ink,
              borderRadius: BorderRadius.circular(14),
              padding: const EdgeInsets.symmetric(vertical: 12),
              onPressed: _save,
              child: const Text(
                'اربطه بالهدف',
                style: TextStyle(fontFamily: 'Cairo', fontSize: 14.5, fontWeight: FontWeight.w700, color: Colors.white),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _barRow(String label, String value, {Color? color, bool bold = false}) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        children: [
          Expanded(
            child: Text(
              label,
              style: TextStyle(
                fontFamily: 'Cairo',
                fontSize: 12,
                color: bold ? theme.colorScheme.onSurface : _muted,
                fontWeight: bold ? FontWeight.w700 : FontWeight.w500,
              ),
            ),
          ),
          Text(
            value,
            style: TextStyle(
              fontFamily: 'Cairo',
              fontSize: 12.5,
              fontWeight: bold ? FontWeight.w700 : FontWeight.w600,
              color: color ?? theme.colorScheme.onSurface,
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _editAmount(GoalPlan plan, int stageIndex, int itemIndex) async {
    final item = plan.stages[stageIndex].items[itemIndex];
    final ctrl = TextEditingController(text: item.amount.round().toString());
    final value = await showCupertinoDialog<double>(
      context: context,
      builder: (ctx) => CupertinoAlertDialog(
        title: Text(item.title, style: const TextStyle(fontFamily: 'Cairo', fontSize: 15)),
        content: Material(
          color: Colors.transparent,
          child: Padding(
            padding: const EdgeInsets.only(top: 10),
            child: CupertinoTextField(
              controller: ctrl,
              autofocus: true,
              keyboardType: TextInputType.number,
              placeholder: 'المبلغ ($_cur)',
              style: const TextStyle(fontFamily: 'Cairo'),
            ),
          ),
        ),
        actions: [
          CupertinoDialogAction(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('إلغاء', style: TextStyle(fontFamily: 'Cairo')),
          ),
          CupertinoDialogAction(
            isDefaultAction: true,
            onPressed: () => Navigator.pop(ctx, double.tryParse(ctrl.text.trim())),
            child: const Text('احفظ', style: TextStyle(fontFamily: 'Cairo')),
          ),
        ],
      ),
    );
    if (value == null || value < 0) return;
    final stages = [...plan.stages];
    final items = [...stages[stageIndex].items];
    items[itemIndex] = item.copyWith(amount: value, edited: true);
    stages[stageIndex] = stages[stageIndex].copyWith(items: items);
    setState(() => _plan = plan.copyWith(stages: stages));
  }

  Future<void> _editMonthly() async {
    final plan = _plan!;
    final ctrl = TextEditingController(text: plan.monthlyAmount.round().toString());
    final value = await showCupertinoDialog<double>(
      context: context,
      builder: (ctx) => CupertinoAlertDialog(
        title: const Text('الخطة الشهرية', style: TextStyle(fontFamily: 'Cairo', fontSize: 15)),
        content: Material(
          color: Colors.transparent,
          child: Padding(
            padding: const EdgeInsets.only(top: 10),
            child: CupertinoTextField(
              controller: ctrl,
              autofocus: true,
              keyboardType: TextInputType.number,
              placeholder: 'المبلغ في الشهر ($_cur)',
              style: const TextStyle(fontFamily: 'Cairo'),
            ),
          ),
        ),
        actions: [
          CupertinoDialogAction(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('إلغاء', style: TextStyle(fontFamily: 'Cairo')),
          ),
          CupertinoDialogAction(
            isDefaultAction: true,
            onPressed: () => Navigator.pop(ctx, double.tryParse(ctrl.text.trim())),
            child: const Text('احفظ', style: TextStyle(fontFamily: 'Cairo')),
          ),
        ],
      ),
    );
    if (value == null || value <= 0) return;
    setState(() => _plan = plan.copyWith(monthlyAmount: value));
  }

  Future<void> _addItem(GoalPlan plan, int stageIndex) async {
    final nameCtrl = TextEditingController();
    final amountCtrl = TextEditingController();
    final ok = await showCupertinoDialog<bool>(
      context: context,
      builder: (ctx) => CupertinoAlertDialog(
        title: const Text('بند جديد', style: TextStyle(fontFamily: 'Cairo', fontSize: 15)),
        content: Material(
          color: Colors.transparent,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const SizedBox(height: 10),
              CupertinoTextField(
                controller: nameCtrl,
                autofocus: true,
                placeholder: 'اسم البند',
                style: const TextStyle(fontFamily: 'Cairo'),
              ),
              const SizedBox(height: 8),
              CupertinoTextField(
                controller: amountCtrl,
                keyboardType: TextInputType.number,
                placeholder: 'المبلغ ($_cur)',
                style: const TextStyle(fontFamily: 'Cairo'),
              ),
            ],
          ),
        ),
        actions: [
          CupertinoDialogAction(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('إلغاء', style: TextStyle(fontFamily: 'Cairo')),
          ),
          CupertinoDialogAction(
            isDefaultAction: true,
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('ضيف', style: TextStyle(fontFamily: 'Cairo')),
          ),
        ],
      ),
    );
    if (ok != true) return;
    final title = nameCtrl.text.trim();
    if (title.isEmpty) return;
    final stages = [...plan.stages];
    final items = [
      ...stages[stageIndex].items,
      PlanItem(
        id: DateTime.now().microsecondsSinceEpoch.toString(),
        title: title,
        amount: double.tryParse(amountCtrl.text.trim()) ?? 0,
        edited: true,
      ),
    ];
    stages[stageIndex] = stages[stageIndex].copyWith(items: items);
    setState(() => _plan = plan.copyWith(stages: stages));
  }

  void _removeItem(GoalPlan plan, int stageIndex, int itemIndex) {
    final stages = [...plan.stages];
    final items = [...stages[stageIndex].items]..removeAt(itemIndex);
    stages[stageIndex] = stages[stageIndex].copyWith(items: items);
    setState(() => _plan = plan.copyWith(stages: stages));
  }

  void _save() {
    final plan = _plan!;
    final messenger = ScaffoldMessenger.of(context);
    ref.read(fekraProvider.notifier).saveGoalPlan(plan);
    ref.read(fekraProvider.notifier).updateGoal(
          widget.goal.id,
          targetAmount: plan.total,
          monthlyAmount: plan.monthlyAmount,
        );
    Navigator.pop(context);
    messenger.showSnackBar(
      SnackBar(
        content: Text(
          'الخطة اتربطت بـ${widget.goal.title}: ${moneyText(plan.total)} $_cur',
          style: const TextStyle(fontFamily: 'Cairo'),
        ),
      ),
    );
  }
}
