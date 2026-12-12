// شيت "مواعيد الأكل" الحقيقي: الأوقات جاية محسوبة من يوم المستخدم، وتحت كل
// وجبة سطر بيقول الوقت جه منين. المستخدم يقدر يعدّل أي وقت، والتعديل بيتحفظ
// ويحرّك الميعاد نفسه في مواعيدي.
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../providers/fekra_provider.dart';
import '../../widgets/time_picker_12h.dart';
import 'meal_time_planner.dart';

/// "7:30 ص" من دقايق من نص الليل.
String mealClockLabel(int minuteOfDay) {
  final h = (minuteOfDay ~/ 60) % 24;
  final m = minuteOfDay % 60;
  final period = h < 12 ? 'ص' : 'م';
  final h12 = h % 12 == 0 ? 12 : h % 12;
  return '$h12:${m.toString().padLeft(2, '0')} $period';
}

/// منتقي وقت لوجبة واحدة. بيرجّع دقايق من نص الليل، أو null لو لغى.
Future<int?> pickMealMinuteOfDay(
  BuildContext context, {
  required int initialMinuteOfDay,
  required String title,
}) async {
  var hour24 = (initialMinuteOfDay ~/ 60) % 24;
  var minuteOfHour = initialMinuteOfDay % 60;

  final ok = await showCupertinoDialog<bool>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setLocal) => CupertinoAlertDialog(
        title: Text(title),
        content: Material(
          color: Colors.transparent,
          child: Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Time12Field(
              hour24: hour24,
              minute: minuteOfHour,
              minuteStep: 5,
              requireExplicitPeriod: true,
              onChanged: (h, m) => setLocal(() {
                hour24 = h;
                minuteOfHour = m;
              }),
            ),
          ),
        ),
        actions: [
          CupertinoDialogAction(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('إلغاء'),
          ),
          CupertinoDialogAction(
            isDefaultAction: true,
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('تم'),
          ),
        ],
      ),
    ),
  );
  if (ok != true) return null;
  return hour24 * 60 + minuteOfHour;
}

/// يفتح شيت مواعيد الأكل. التغيير بيتحفظ لما يدوس "احفظ".
Future<void> showMealTimesSheet(BuildContext context, WidgetRef ref) async {
  final state = ref.read(fekraProvider);
  final now = DateTime.now();
  final plan = planMealTimes(
    profile: state.profile,
    settings: state.settings,
    transactions: state.transactions,
    day: now,
    now: now,
  );

  var enabled = state.settings.mealsEnabled;
  final custom = Map<String, int>.from(state.settings.mealCustomMinutes);

  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Theme.of(context).colorScheme.surfaceContainerLowest,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (sheetContext) => StatefulBuilder(
      builder: (sheetContext, setSheet) {
        final scheme = Theme.of(sheetContext).colorScheme;
        int minuteOf(MealSlot slot) => custom[slot.key] ?? slot.startMinute;

        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(18, 10, 18, 16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 44,
                    height: 4,
                    decoration: BoxDecoration(
                      color: scheme.outlineVariant,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                const Text(
                  'مواعيد الأكل',
                  style: TextStyle(
                      fontFamily: 'Cairo',
                      fontSize: 18,
                      fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 4),
                Text(
                  plan.knownInputs.isEmpty
                      ? 'مفيش مدخلات عندنا، فالأوقات دي افتراض باين قدامك وبتقدر تغيّرها.'
                      : 'حسبناها من يومك: ${plan.knownInputs.join('، ')}.',
                  style: TextStyle(
                      fontFamily: 'Cairo',
                      fontSize: 12,
                      height: 1.5,
                      color: scheme.onSurfaceVariant),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        'مواعيد الأكل في مواعيدي',
                        style: TextStyle(
                            fontFamily: 'Cairo',
                            fontSize: 13.5,
                            fontWeight: FontWeight.w700,
                            color: scheme.onSurface),
                      ),
                    ),
                    CupertinoSwitch(
                      value: enabled,
                      onChanged: (v) => setSheet(() => enabled = v),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Flexible(
                  child: SingleChildScrollView(
                    child: Column(
                      children: [
                        for (final slot in plan.slots)
                          _MealRow(
                            slot: slot,
                            minuteOfDay: minuteOf(slot),
                            enabled: enabled,
                            onTap: () async {
                              final picked = await pickMealMinuteOfDay(
                                sheetContext,
                                initialMinuteOfDay: minuteOf(slot),
                                title: 'وقت ${slot.name}',
                              );
                              if (picked == null) return;
                              setSheet(() => custom[slot.key] = picked);
                            },
                          ),
                        if (plan.missingInputs.isNotEmpty)
                          Padding(
                            padding: const EdgeInsets.only(top: 6),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Icon(Icons.info_outline,
                                    size: 14, color: scheme.onSurfaceVariant),
                                const SizedBox(width: 6),
                                Expanded(
                                  child: Text(
                                    'مش عارف: ${plan.missingInputs.join('، ')}',
                                    style: TextStyle(
                                        fontFamily: 'Cairo',
                                        fontSize: 11.5,
                                        height: 1.45,
                                        color: scheme.onSurfaceVariant),
                                  ),
                                ),
                              ],
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                SizedBox(
                  width: double.infinity,
                  child: CupertinoButton(
                    color: const Color(0xFF2563EB),
                    borderRadius: BorderRadius.circular(14),
                    onPressed: () {
                      final notifier = ref.read(fekraProvider.notifier);
                      notifier.updateSettings(state.settings.copyWith(
                        mealsEnabled: enabled,
                        mealCustomMinutes: custom,
                        clearMealsMaterializedFor: true,
                      ));
                      if (enabled) notifier.syncMealPlan(force: true);
                      Navigator.pop(sheetContext);
                    },
                    child: const Text(
                      'احفظ',
                      style: TextStyle(
                          fontFamily: 'Cairo',
                          fontWeight: FontWeight.w800,
                          color: Colors.white),
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    ),
  );
}

class _MealRow extends StatelessWidget {
  final MealSlot slot;
  final int minuteOfDay;
  final bool enabled;
  final VoidCallback onTap;

  const _MealRow({
    required this.slot,
    required this.minuteOfDay,
    required this.enabled,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Opacity(
      opacity: enabled ? 1 : 0.5,
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: enabled ? onTap : null,
        child: Container(
          margin: const EdgeInsets.only(bottom: 8),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          decoration: BoxDecoration(
            color: scheme.surface,
            borderRadius: BorderRadius.circular(16),
            border:
                Border.all(color: scheme.outlineVariant.withValues(alpha: 0.7)),
          ),
          child: Row(
            children: [
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                decoration: BoxDecoration(
                  color: const Color(0xFF2563EB).withValues(alpha: 0.10),
                  borderRadius: BorderRadius.circular(11),
                ),
                child: Text(
                  mealClockLabel(minuteOfDay),
                  style: const TextStyle(
                      fontFamily: 'Cairo',
                      fontSize: 13,
                      fontWeight: FontWeight.w800,
                      color: Color(0xFF1D4ED8)),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      slot.name,
                      style: const TextStyle(
                          fontFamily: 'Cairo',
                          fontWeight: FontWeight.w800,
                          fontSize: 15),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      slot.reason,
                      style: TextStyle(
                          fontFamily: 'Cairo',
                          fontSize: 11.5,
                          height: 1.45,
                          color: scheme.onSurfaceVariant),
                    ),
                  ],
                ),
              ),
              Icon(Icons.edit_outlined,
                  size: 15, color: scheme.onSurfaceVariant),
            ],
          ),
        ),
      ),
    );
  }
}
