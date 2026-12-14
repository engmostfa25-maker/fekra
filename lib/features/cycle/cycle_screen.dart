import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../providers/fekra_provider.dart';
import 'cycle_models.dart';

/// شاشة الدورة الشهرية: اليوم الحالي، المتوقع، والسجل.
///
/// كل الحساب محلي من تواريخ المستخدمة نفسها: صفر سنت.
class CycleScreen extends ConsumerWidget {
  const CycleScreen({super.key, this.clock});

  final DateTime Function()? clock;

  DateTime get _now => (clock ?? DateTime.now)();

  static String _date(DateTime date) => DateFormat('d MMMM yyyy', 'ar').format(date);

  void _startNew(BuildContext context, WidgetRef ref, CycleLog log) {
    ref.read(fekraProvider.notifier).setCycle(log.startNew(_now));
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('اتسجلت بداية النهاردة، والتوقع الجاي اتحسب على متوسط دوراتك.')),
    );
  }

  void _editLength(BuildContext context, WidgetRef ref, CycleLog log) {
    var length = log.cycleLength;
    var period = log.periodLength;
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (sheetContext) => StatefulBuilder(builder: (sheetContext, setSheetState) {
        Widget chips(List<int> values, int selected, ValueChanged<int> onPick) => Wrap(
              spacing: 8,
              children: [
                for (final value in values)
                  ChoiceChip(
                    label: Text('$value يوم'),
                    selected: value == selected,
                    onSelected: (_) => setSheetState(() => onPick(value)),
                  ),
              ],
            );
        return Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Align(
                alignment: Alignment.centerRight,
                child: Text('ظبط الدورة',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
              ),
              const SizedBox(height: 16),
              const Text('طول الدورة', style: TextStyle(fontWeight: FontWeight.w600)),
              const SizedBox(height: 8),
              chips([21, 24, 26, 28, 30, 32, 35], length, (v) => length = v),
              const SizedBox(height: 20),
              const Text('عدد أيامها', style: TextStyle(fontWeight: FontWeight.w600)),
              const SizedBox(height: 8),
              chips([3, 4, 5, 6, 7, 8], period, (v) => period = v),
              const SizedBox(height: 20),
              FilledButton(
                onPressed: () {
                  Navigator.of(sheetContext).pop();
                  ref
                      .read(fekraProvider.notifier)
                      .setCycle(log.copyWith(cycleLength: length, periodLength: period));
                },
                child: const Text('احفظ'),
              ),
            ],
          ),
        );
      }),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final now = _now;
    final log = ref.watch(fekraProvider).cycle;

    Widget card({required Widget child}) => Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: theme.colorScheme.surface,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: theme.colorScheme.outlineVariant),
          ),
          child: child,
        );

    if (log == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('الدورة الشهرية')),
        body: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              card(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Text('ابدأ المتابعة',
                        style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
                    const SizedBox(height: 8),
                    Text(
                      'سجّل أول يوم من آخر دورة، والتطبيق يحسب اليوم الحالي والموعد الجاي. البيانات على جهازك وحسابك بس، ومفيش أي حد تاني بيشوفها.',
                      style: TextStyle(color: theme.colorScheme.onSurfaceVariant, height: 1.6),
                    ),
                    const SizedBox(height: 16),
                    FilledButton(
                      onPressed: () => ref
                          .read(fekraProvider.notifier)
                          .setCycle(CycleLog(lastStart: CycleLog.dayOf(now), history: [CycleLog.dayOf(now)])),
                      child: const Text('بدأت النهاردة'),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      );
    }

    final dayOfCycle = log.dayOfCycle(now);
    final daysToNext = log.daysToNext(now);
    final onPeriod = log.onPeriod(now);

    return Scaffold(
      appBar: AppBar(
        title: const Text('الدورة الشهرية'),
        actions: [
          IconButton(
            tooltip: 'ظبط الدورة',
            onPressed: () => _editLength(context, ref, log),
            icon: const Icon(Icons.tune),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
        children: [
          card(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(onPeriod ? 'أيام الدورة' : 'اليوم من الدورة',
                    style: TextStyle(fontSize: 14, color: theme.colorScheme.onSurfaceVariant)),
                const SizedBox(height: 6),
                Text('يوم $dayOfCycle',
                    style: TextStyle(
                        fontSize: 40,
                        fontWeight: FontWeight.bold,
                        color: theme.colorScheme.primary)),
                const SizedBox(height: 4),
                Text('آخر بداية ${_date(log.lastStart)}',
                    style: TextStyle(fontSize: 12, color: theme.colorScheme.onSurfaceVariant)),
                const SizedBox(height: 16),
                ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: LinearProgressIndicator(
                    value: (dayOfCycle / log.cycleLength).clamp(0.0, 1.0),
                    minHeight: 8,
                    backgroundColor: theme.colorScheme.surfaceContainerHighest,
                  ),
                ),
                const SizedBox(height: 6),
                Text('نسبة اليوم من طول الدورة، ${log.cycleLength} يوم',
                    style: TextStyle(fontSize: 12, color: theme.colorScheme.onSurfaceVariant)),
              ],
            ),
          ),
          const SizedBox(height: 12),
          card(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text('الدورة الجاية',
                    style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold)),
                const SizedBox(height: 8),
                Text(
                  daysToNext > 0
                      ? 'باقي $daysToNext يوم، متوقعة ${_date(log.nextStart())}'
                      : 'متوقعة من ${_date(log.nextStart())}، يعني ممكن تبدأ في أي وقت',
                  style: const TextStyle(fontSize: 15, height: 1.5),
                ),
                const SizedBox(height: 8),
                Text('التوقع مبني على طول دورتك، ${log.cycleLength} يوم، ومتوسط آخر دوراتك، مش حقيقة مؤكدة.',
                    style: TextStyle(fontSize: 12, color: theme.colorScheme.onSurfaceVariant, height: 1.5)),
              ],
            ),
          ),
          const SizedBox(height: 12),
          FilledButton(
            onPressed: () => _startNew(context, ref, log),
            child: const Text('بدأت النهاردة'),
          ),
          if (log.history.length > 1) ...[
            const SizedBox(height: 20),
            const Text('السجل', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
            const SizedBox(height: 8),
            for (var i = 0; i < log.history.length && i < 6; i++)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: card(
                  child: Row(
                    children: [
                      Expanded(child: Text(_date(log.history[i]))),
                      // طول الدورة = الفرق بين البداية دي والبداية اللي قبلها،
                      // مش فرق عن أقدم تاريخ في السجل.
                      Text(
                        i + 1 < log.history.length
                            ? 'بعد ${log.history[i].difference(log.history[i + 1]).inDays} يوم'
                            : 'أقدم بداية مسجلة',
                        style: TextStyle(
                            fontSize: 12, color: theme.colorScheme.onSurfaceVariant),
                      ),
                    ],
                  ),
                ),
              ),
          ],
        ],
      ),
    );
  }
}
