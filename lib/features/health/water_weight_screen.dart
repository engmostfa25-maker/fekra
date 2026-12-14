import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../providers/fekra_provider.dart';
import 'health_models.dart';

/// المية والوزن. بيانات صحية، فكلها على الجهاز ومابتترفعش للسحابة.
class WaterWeightScreen extends ConsumerWidget {
  const WaterWeightScreen({super.key, this.clock});

  final DateTime Function()? clock;

  DateTime get _now => (clock ?? DateTime.now)();

  void _addWeight(BuildContext context, WidgetRef ref, WeightLog log) {
    final controller = TextEditingController(
      text: log.latest == null ? '' : log.latest!.toStringAsFixed(1),
    );
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (sheetContext) => Padding(
        padding: EdgeInsets.only(
          left: 20,
          right: 20,
          bottom: MediaQuery.of(sheetContext).viewInsets.bottom + 20,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Align(
              alignment: Alignment.centerRight,
              child: Text('وزن النهاردة',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: controller,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              decoration: const InputDecoration(labelText: 'الوزن بالكيلو'),
            ),
            const SizedBox(height: 16),
            FilledButton(
              onPressed: () {
                final kg = double.tryParse(controller.text.trim().replaceAll(',', '.'));
                if (kg == null || kg <= 20 || kg > 300) return;
                Navigator.of(sheetContext).pop();
                ref.read(fekraProvider.notifier).setWeight(log.add(_now, kg));
              },
              child: const Text('احفظ'),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final now = _now;
    final state = ref.watch(fekraProvider);
    final water = state.water;
    final weight = state.weight;
    final goal = WaterLog.goalFor(weight.latest);
    final drank = water.today(now);
    final ratio = goal == 0 ? 0.0 : (drank / goal).clamp(0.0, 1.0);
    final dateFormat = DateFormat('d MMMM', 'ar');

    Widget card({required Widget child}) => Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: theme.colorScheme.surface,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: theme.colorScheme.outlineVariant),
          ),
          child: child,
        );

    return Scaffold(
      appBar: AppBar(title: const Text('المية والوزن')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
        children: [
          card(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    const Expanded(
                      child: Text('مية النهاردة',
                          style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                    ),
                    Text('$drank من $goal مل',
                        style: TextStyle(
                            fontSize: 13, color: theme.colorScheme.onSurfaceVariant)),
                  ],
                ),
                const SizedBox(height: 12),
                ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: LinearProgressIndicator(
                    value: ratio,
                    minHeight: 10,
                    backgroundColor: theme.colorScheme.surfaceContainerHighest,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  weight.latest == null
                      ? 'الهدف ${WaterLog.defaultMl} مل لحد ما تسجل وزنك.'
                      : 'الهدف: ${WaterLog.mlPerKg} مل لكل كجم، ووزنك ${weight.latest!.toStringAsFixed(1)} كجم، يعني ${WaterLog.goalFor(weight.latest)} مل.',
                  style: TextStyle(fontSize: 12, color: theme.colorScheme.onSurfaceVariant),
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    Expanded(
                      child: FilledButton(
                        onPressed: () => ref
                            .read(fekraProvider.notifier)
                            .setWater(water.add(now, 250)),
                        child: const Text('زود 250 مل'),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: OutlinedButton(
                        onPressed: () => ref
                            .read(fekraProvider.notifier)
                            .setWater(water.add(now, 500)),
                        child: const Text('زود 500 مل'),
                      ),
                    ),
                    const SizedBox(width: 8),
                    IconButton(
                      tooltip: 'رجّع كوب',
                      onPressed: drank == 0
                          ? null
                          : () => ref.read(fekraProvider.notifier).setWater(water.undo(now)),
                      icon: const Icon(Icons.undo),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          card(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    const Expanded(
                      child: Text('الوزن',
                          style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                    ),
                    TextButton.icon(
                      onPressed: () => _addWeight(context, ref, weight),
                      icon: const Icon(Icons.add, size: 18),
                      label: const Text('سجّل'),
                    ),
                  ],
                ),
                if (weight.latest == null)
                  Text('مفيش وزن مسجل. سجّل وزنك مرة وهدف المية يتحسب عليه.',
                      style: TextStyle(color: theme.colorScheme.onSurfaceVariant, height: 1.5))
                else ...[
                  Text('${weight.latest!.toStringAsFixed(1)} كجم',
                      style: TextStyle(
                          fontSize: 34,
                          fontWeight: FontWeight.bold,
                          color: theme.colorScheme.primary)),
                  if (weight.change != null)
                    Text(
                      weight.change == 0
                          ? 'زي آخر قراءة'
                          : weight.change! < 0
                              ? 'نزلت ${weight.change!.abs().toStringAsFixed(1)} كجم عن القراءة اللي قبلها'
                              : 'زودت ${weight.change!.toStringAsFixed(1)} كجم عن القراءة اللي قبلها',
                      style: TextStyle(fontSize: 12, color: theme.colorScheme.onSurfaceVariant),
                    ),
                  const SizedBox(height: 12),
                  for (final entry in weight.entries.take(5))
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 4),
                      child: Row(
                        children: [
                          Expanded(child: Text(dateFormat.format(entry.date))),
                          Text('${entry.kg.toStringAsFixed(1)} كجم'),
                        ],
                      ),
                    ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 12),
          Text(
            'المية والوزن على جهازك بس، ومابتترفعش لأي سيرفر.',
            style: TextStyle(fontSize: 11, color: theme.colorScheme.onSurfaceVariant),
          ),
        ],
      ),
    );
  }
}
