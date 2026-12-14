import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../models/fekra_models.dart';
import '../providers/fekra_provider.dart';
import '../features/goal_plan/goal_plan_screen.dart';
import '../widgets/fekra_shell.dart';

/// Product decision pending: when cancelling a goal that holds money, either
/// release it straight to available-to-spend (false) or ask at that moment
/// whether to release it or move it to another goal (true).
const bool kAskWhereSavedMoneyGoes = false;

class GoalPlannerScreen extends ConsumerWidget {
  const GoalPlannerScreen({Key? key}) : super(key: key);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(fekraProvider);
    final cur = state.profile.currency;
    final theme = Theme.of(context);

    return Scaffold(
      extendBody: true,
      backgroundColor: theme.scaffoldBackgroundColor,
      appBar: AppBar(
        title: const Text('مستشار الأهداف الذكي'),
        leadingWidth: 104,
        leading: CupertinoButton(
          padding: const EdgeInsets.symmetric(horizontal: 8),
          onPressed: () {
            if (context.canPop()) {
              context.pop();
            } else {
              context.go('/dashboard');
            }
          },
          child: const Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(CupertinoIcons.back, color: Color(0xFF007AFF), size: 22),
              Flexible(
                child: Text(
                  'رجوع',
                  style: TextStyle(color: Color(0xFF007AFF), fontSize: 14, fontFamily: 'Cairo'),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
        ),
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 680),
          child: ListView(
            physics: const BouncingScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 100),
            children: [
              Container(
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(colors: [Color(0xFF1C1C1E), Color(0xFF2C2C2E)]),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('الحصالة الذكية (Virtual Jar)', style: TextStyle(color: Color(0xFFAEAEB2), fontSize: 12)),
                          SizedBox(height: 4),
                          Text('إجمالي المحجوز للأهداف', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700)),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      '${state.totalLockedInGoals.toStringAsFixed(0)} $cur',
                      style: const TextStyle(color: Color(0xFF64D2FF), fontSize: 22, fontWeight: FontWeight.w800),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              if (state.goals.isEmpty)
                Container(
                  padding: const EdgeInsets.symmetric(vertical: 36, horizontal: 16),
                  decoration: BoxDecoration(
                    color: theme.colorScheme.surface,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Center(
                    child: Column(
                      children: [
                        Icon(
                          CupertinoIcons.flag,
                          size: 40,
                          color: theme.colorScheme.onSurfaceVariant.withValues(alpha: 0.5),
                        ),
                        const SizedBox(height: 10),
                        Text(
                          'لسه مفيش أهداف مالية',
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                            color: theme.colorScheme.onSurface,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'دوس على + هدف جديد تحت وابدأ تدخر لهدفك الجاي',
                          style: TextStyle(fontSize: 12, color: theme.colorScheme.onSurfaceVariant),
                          textAlign: TextAlign.center,
                        ),
                      ],
                    ),
                  ),
                )
              else
                ...state.goals.map((g) {
                return Container(
                  margin: const EdgeInsets.only(bottom: 12),
                  padding: const EdgeInsets.all(18),
                  decoration: BoxDecoration(color: theme.colorScheme.surface, borderRadius: BorderRadius.circular(20)),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Expanded(child: Text(g.title, style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: theme.colorScheme.onSurface))),
                          IconButton(
                            visualDensity: VisualDensity.compact,
                            icon: const Icon(CupertinoIcons.pencil, size: 18),
                            onPressed: () => _showEditGoalDialog(context, ref, g),
                          ),
                          IconButton(
                            visualDensity: VisualDensity.compact,
                            icon: const Icon(CupertinoIcons.trash, size: 18, color: Color(0xFFFF3B30)),
                            onPressed: () => _confirmCancelGoal(context, ref, g, cur),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                            decoration: BoxDecoration(
                              color: theme.brightness == Brightness.dark ? const Color(0xFF1E3A5F) : const Color(0xFFE5F1FF),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Text(
                              g.planType,
                              style: const TextStyle(fontSize: 11, color: Color(0xFF007AFF), fontWeight: FontWeight.w600),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(6),
                        child: LinearProgressIndicator(
                          value: g.progress,
                          minHeight: 8,
                          backgroundColor: theme.colorScheme.outlineVariant,
                          valueColor: const AlwaysStoppedAnimation(Color(0xFF007AFF)),
                        ),
                      ),
                      const SizedBox(height: 10),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text('محوش: ${g.savedAmount.toStringAsFixed(0)} / ${g.targetAmount.toStringAsFixed(0)} $cur', style: TextStyle(color: theme.colorScheme.onSurface)),
                          Text(
                            'قسط: ${g.monthlyAllocation.toStringAsFixed(0)} $cur',
                            style: TextStyle(fontSize: 12, color: theme.colorScheme.onSurfaceVariant),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      CupertinoButton(
                        color: theme.colorScheme.surfaceContainerHighest,
                        padding: const EdgeInsets.symmetric(vertical: 10),
                        borderRadius: BorderRadius.circular(12),
                        onPressed: () {
                          // الرسالة بتيجي من نتيجة الإيداع نفسه: مفيش «تم»
                          // قبل ما العملية تتحفظ فعلًا.
                          final err = ref
                              .read(fekraProvider.notifier)
                              .depositToGoal(g.id, 1000);
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                                content: Text(err ??
                                    'تم إيداع 1000 $cur في حصالة ${g.title}')),
                          );
                        },
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            const Icon(CupertinoIcons.plus_circle_fill, color: Color(0xFF007AFF), size: 18),
                            const SizedBox(width: 6),
                            Text(
                              'حجز 1000 $cur في الحصالة',
                              style: const TextStyle(color: Color(0xFF007AFF), fontFamily: 'Cairo', fontWeight: FontWeight.w600),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 8),
                      CupertinoButton(
                        padding: const EdgeInsets.symmetric(vertical: 10),
                        borderRadius: BorderRadius.circular(12),
                        color: theme.colorScheme.surfaceContainerHighest,
                        onPressed: () {
                          Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (_) => GoalPlanScreen(goal: g),
                            ),
                          );
                        },
                        child: const Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(CupertinoIcons.list_bullet, color: Color(0xFF007AFF), size: 18),
                            SizedBox(width: 6),
                            Flexible(
                              child: Text(
                                'خطة التكاليف بأسعار تقديرية',
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(color: Color(0xFF007AFF), fontFamily: 'Cairo', fontWeight: FontWeight.w600),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                );
              }),
              const SizedBox(height: 8),
              CupertinoButton(
                color: const Color(0xFF007AFF),
                borderRadius: BorderRadius.circular(14),
                onPressed: () => _showAddGoalDialog(context, ref),
                child: const Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(CupertinoIcons.add_circled_solid, color: Colors.white),
                    SizedBox(width: 8),
                    Flexible(
                      child: Text(
                        'إضافة هدف شرائي جديد',
                        style: TextStyle(color: Colors.white, fontFamily: 'Cairo', fontWeight: FontWeight.w600),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
      bottomNavigationBar: const FekraBottomNav(currentIndex: 0),
    );
  }

  void _showEditGoalDialog(BuildContext context, WidgetRef ref, SavingsGoal g) {
    final titleCtrl = TextEditingController(text: g.title);
    final targetCtrl = TextEditingController(text: g.targetAmount.toStringAsFixed(0));
    showCupertinoDialog(
      context: context,
      builder: (ctx) => CupertinoAlertDialog(
        title: const Text('تعديل الهدف'),
        content: Material(
          color: Colors.transparent,
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            const SizedBox(height: 10),
            CupertinoTextField(controller: titleCtrl, placeholder: 'اسم الهدف'),
            const SizedBox(height: 8),
            CupertinoTextField(controller: targetCtrl, keyboardType: TextInputType.number, placeholder: 'المبلغ المستهدف'),
            const SizedBox(height: 8),
            Text('المحوش ${g.savedAmount.toStringAsFixed(0)} هيفضل زي ما هو',
                style: const TextStyle(fontSize: 12)),
          ]),
        ),
        actions: [
          CupertinoDialogAction(onPressed: () => Navigator.pop(ctx), child: const Text('إلغاء')),
          CupertinoDialogAction(
            isDefaultAction: true,
            onPressed: () {
              final amt = double.tryParse(targetCtrl.text) ?? 0;
              if (titleCtrl.text.trim().isEmpty || amt <= 0) return;
              ref.read(fekraProvider.notifier).updateGoal(g.id, title: titleCtrl.text, targetAmount: amt);
              Navigator.pop(ctx);
            },
            child: const Text('حفظ'),
          ),
        ],
      ),
    );
  }

  void _confirmCancelGoal(BuildContext context, WidgetRef ref, SavingsGoal g, String cur) {
    final notifier = ref.read(fekraProvider.notifier);
    final others = ref.read(fekraProvider).goals.where((x) => x.id != g.id).toList();
    final saved = g.savedAmount.toStringAsFixed(0);
    final hasMoney = g.savedAmount > 0;
    final msg = hasMoney
        ? 'هتلغي هدف: ${g.title}. المبلغ المحوش $saved $cur '
            '${kAskWhereSavedMoneyGoes ? 'اختار هيروح فين.' : 'هيرجع للمتاح للصرف.'} '
            'عمليات الحصالة القديمة هتفضل في السجل.'
        : 'هتلغي هدف: ${g.title}. مفيش فلوس محوشة فيه.';
    showCupertinoDialog(
      context: context,
      builder: (ctx) => CupertinoAlertDialog(
        title: const Text('إلغاء الهدف'),
        content: Text(msg),
        actions: [
          CupertinoDialogAction(onPressed: () => Navigator.pop(ctx), child: const Text('رجوع')),
          CupertinoDialogAction(
            isDestructiveAction: true,
            onPressed: () {
              notifier.cancelGoal(g.id);
              Navigator.pop(ctx);
            },
            child: Text(hasMoney ? 'إلغاء ورجّع $saved $cur للمتاح' : 'إلغاء الهدف'),
          ),
          if (kAskWhereSavedMoneyGoes && hasMoney && others.isNotEmpty)
            CupertinoDialogAction(
              onPressed: () {
                Navigator.pop(ctx);
                showCupertinoDialog(
                  context: context,
                  builder: (c2) => CupertinoAlertDialog(
                    title: const Text('انقل المحوش لهدف'),
                    actions: [
                      for (final o in others)
                        CupertinoDialogAction(
                          onPressed: () {
                            notifier.cancelGoal(g.id, moveToGoalId: o.id);
                            Navigator.pop(c2);
                          },
                          child: Text(o.title),
                        ),
                      CupertinoDialogAction(onPressed: () => Navigator.pop(c2), child: const Text('رجوع')),
                    ],
                  ),
                );
              },
              child: const Text('انقل المبلغ لهدف تاني'),
            ),
        ],
      ),
    );
  }

  void _showAddGoalDialog(BuildContext context, WidgetRef ref) {
    final titleCtrl = TextEditingController();
    final targetCtrl = TextEditingController();
    String selectedPlan = 'خطة مريحة';

    showCupertinoDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setState) {
          final target = double.tryParse(targetCtrl.text) ?? 10000;
          final surplus = ref.read(fekraProvider).realSurplus.clamp(1000, 50000);
          final comfortable = (surplus * 0.25).roundToDouble();
          final fast = (surplus * 0.50).roundToDouble();

          return CupertinoAlertDialog(
            title: const Text('هدف شرائي وخطط الشراء'),
            content: Material(
              color: Colors.transparent,
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const SizedBox(height: 10),
                    CupertinoTextField(controller: titleCtrl, placeholder: 'الهدف (مثال: موبايل جديد)'),
                    const SizedBox(height: 8),
                    CupertinoTextField(
                      controller: targetCtrl,
                      keyboardType: TextInputType.number,
                      onChanged: (_) => setState(() {}),
                      placeholder: 'السعر المستهدف (ج.م)',
                    ),
                    const SizedBox(height: 12),
                    CupertinoSlidingSegmentedControl<String>(
                      groupValue: selectedPlan,
                      children: const {
                        'خطة مريحة': Text('مريحة', style: TextStyle(fontSize: 12)),
                        'خطة سريعة': Text('سريعة', style: TextStyle(fontSize: 12)),
                        'خطة الجمعيات': Text('جمعية', style: TextStyle(fontSize: 12)),
                      },
                      onValueChanged: (v) => setState(() => selectedPlan = v ?? 'خطة مريحة'),
                    ),
                    const SizedBox(height: 10),
                    Text(
                      selectedPlan == 'خطة سريعة'
                          ? 'توفير ${fast.toStringAsFixed(0)} ج.م/شهر (${(target / fast).ceil()} شهور)'
                          : selectedPlan == 'خطة الجمعيات'
                              ? 'ربط بقبض جمعية أو إيراد إضافي'
                              : 'توفير ${comfortable.toStringAsFixed(0)} ج.م/شهر (${(target / comfortable).ceil()} شهور)',
                      style: const TextStyle(fontSize: 12, color: Color(0xFF007AFF)),
                    ),
                  ],
                ),
              ),
            ),
            actions: [
              CupertinoDialogAction(onPressed: () => Navigator.pop(ctx), child: const Text('إلغاء')),
              CupertinoDialogAction(
                isDefaultAction: true,
                onPressed: () {
                  final amt = double.tryParse(targetCtrl.text) ?? 0;
                  if (titleCtrl.text.trim().isEmpty || amt <= 0) return;
                  final monthly = selectedPlan == 'خطة سريعة' ? fast : comfortable;
                  ref.read(fekraProvider.notifier).addGoal(
                        title: titleCtrl.text.trim(),
                        targetAmount: amt,
                        planType: selectedPlan,
                        monthlyAllocation: monthly,
                      );
                  Navigator.pop(ctx);
                },
                child: const Text('اعتماد الخطة'),
              ),
            ],
          );
        },
      ),
    );
  }
}
