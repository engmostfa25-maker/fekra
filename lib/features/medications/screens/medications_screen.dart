import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../providers/fekra_provider.dart';
import '../models/medication_models.dart';

/// شاشة الدوا: جرعات النهاردة وحالتها، والأدوية اللي متسجلة.
///
/// كل الحساب محلي من مواعيد المستخدم، والتنبيهات على الجهاز: صفر سنت، ومفيش
/// أي نداء سيرفر ولا استدعاء موديل.
class MedicationsScreen extends ConsumerStatefulWidget {
  const MedicationsScreen({super.key, this.clock});

  final DateTime Function()? clock;

  @override
  ConsumerState<MedicationsScreen> createState() => _MedicationsScreenState();
}

class _MedicationsScreenState extends ConsumerState<MedicationsScreen> {
  DateTime get _now => (widget.clock ?? DateTime.now)();

  MedicationBook get _book => ref.watch(fekraProvider).medications;

  void _save(MedicationBook book) {
    ref.read(fekraProvider.notifier).setMedications(book);
  }

  void _markTaken(Dose dose) {
    final book = _book;
    final now = _now;
    final updated = book.plans.map((plan) {
      if (plan.id != dose.planId) return plan;
      final taken = Map<String, String>.from(plan.taken);
      taken[MedicationPlan.doseKey(now, dose.time)] = now.toIso8601String();
      return plan.copyWith(taken: taken);
    }).toList();
    _save(MedicationBook(plans: updated));
  }

  void _markAway(Dose dose) {
    final book = _book;
    final now = _now;
    final updated = book.plans.map((plan) {
      if (plan.id != dose.planId) return plan;
      final away = Map<String, String>.from(plan.away);
      away[MedicationPlan.doseKey(now, dose.time)] = now.toIso8601String();
      return plan.copyWith(away: away);
    }).toList();
    _save(MedicationBook(plans: updated));
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('اتسجلت «بره ومعييش العلاج». هتفضل ظاهرة عليك لحد ما تسجلها.')),
    );
  }

  void _snooze(Dose dose) {
    ref.read(fekraProvider.notifier).snoozeMedicationDose(
      MedAlarmSpec(
        planId: dose.planId,
        name: dose.planName,
        amount: dose.amount,
        time: dose.time,
      ),
      minutes: 10,
    );
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('هينبهك تاني بعد ١٠ دقايق.')),
    );
  }

  void _togglePlan(MedicationPlan plan, bool active) {
    final updated = _book.plans
        .map((p) => p.id == plan.id ? p.copyWith(active: active) : p)
        .toList();
    _save(MedicationBook(plans: updated));
  }

  void _deletePlan(MedicationPlan plan) {
    final updated = _book.plans.where((p) => p.id != plan.id).toList();
    _save(MedicationBook(plans: updated));
  }

  static String timeLabel(String time) {
    final parts = time.split(':');
    final hour = int.tryParse(parts.first) ?? 0;
    final minute = parts.length > 1 ? int.tryParse(parts[1]) ?? 0 : 0;
    final h = hour % 12 == 0 ? 12 : hour % 12;
    final suffix = hour < 12 ? 'ص' : 'م';
    return '$h:${minute.toString().padLeft(2, '0')} $suffix';
  }

  void _openPlanSheet({MedicationPlan? existing}) {
    final nameController = TextEditingController(text: existing?.name ?? '');
    final noteController = TextEditingController(text: existing?.note ?? '');
    var amount = existing?.amount ?? 'قرص';
    final times = List<String>.from(existing?.times ?? const ['08:00']);

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (sheetContext) {
        return StatefulBuilder(builder: (sheetContext, setSheetState) {
          return Padding(
            padding: EdgeInsets.only(
              left: 20,
              right: 20,
              bottom: MediaQuery.of(sheetContext).viewInsets.bottom + 20,
            ),
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Align(
                    alignment: Alignment.centerRight,
                    child: Text(existing == null ? 'ضيف دوا' : 'تعديل الدوا',
                        style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                  ),
                  const SizedBox(height: 16),
                  TextField(
                    controller: nameController,
                    decoration: const InputDecoration(labelText: 'اسم الدوا'),
                  ),
                  const SizedBox(height: 16),
                  const Text('الجرعة', style: TextStyle(fontWeight: FontWeight.w600)),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    children: [
                      for (final option in const ['قرص', 'نص قرص', 'كبسولة', '٥ مل'])
                        ChoiceChip(
                          label: Text(option),
                          selected: amount == option,
                          onSelected: (_) => setSheetState(() => amount = option),
                        ),
                    ],
                  ),
                  const SizedBox(height: 20),
                  const Text('مواعيد الجرعات', style: TextStyle(fontWeight: FontWeight.w600)),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final time in times)
                        InputChip(
                          label: Text(timeLabel(time)),
                          onDeleted: times.length == 1
                              ? null
                              : () => setSheetState(() => times.remove(time)),
                        ),
                      ActionChip(
                        avatar: const Icon(Icons.add, size: 18),
                        label: const Text('وقت'),
                        onPressed: () async {
                          final picked = await showTimePicker(
                            context: sheetContext,
                            initialTime: const TimeOfDay(hour: 8, minute: 0),
                          );
                          if (picked != null) {
                            final value =
                                '${picked.hour.toString().padLeft(2, '0')}:${picked.minute.toString().padLeft(2, '0')}';
                            if (!times.contains(value)) {
                              setSheetState(() => times.add(value));
                              times.sort();
                            }
                          }
                        },
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  TextField(
                    controller: noteController,
                    decoration: const InputDecoration(labelText: 'ملاحظة (اختياري)'),
                  ),
                  const SizedBox(height: 20),
                  FilledButton(
                    onPressed: () {
                      final name = nameController.text.trim();
                      if (name.isEmpty) return;
                      Navigator.of(sheetContext).pop();
                      final book = _book;
                      final sortedTimes = List<String>.from(times)..sort();
                      if (existing == null) {
                        final plan = MedicationPlan(
                          id: 'med-${DateTime.now().microsecondsSinceEpoch}',
                          name: name,
                          amount: amount,
                          times: sortedTimes,
                          note: noteController.text.trim(),
                        );
                        _save(MedicationBook(plans: [...book.plans, plan]));
                      } else {
                        final updated = book.plans
                            .map((p) => p.id == existing.id
                                ? p.copyWith(
                                    name: name,
                                    amount: amount,
                                    times: sortedTimes,
                                    note: noteController.text.trim(),
                                  )
                                : p)
                            .toList();
                        _save(MedicationBook(plans: updated));
                      }
                    },
                    child: const Text('احفظ'),
                  ),
                ],
              ),
            ),
          );
        });
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final book = _book;
    final now = _now;
    final doses = book.dosesOn(now);
    final taken = doses.where((d) => d.status == DoseStatus.taken).length;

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
      appBar: AppBar(
        title: const Text('الدوا'),
        actions: [
          IconButton(
            tooltip: 'ضيف دوا',
            onPressed: () => _openPlanSheet(),
            icon: const Icon(Icons.add),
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
                Row(
                  children: [
                    const Expanded(
                      child: Text('جرعات النهاردة',
                          style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                    ),
                    Text('$taken من ${doses.length}',
                        style: TextStyle(fontSize: 13, color: theme.colorScheme.onSurfaceVariant)),
                  ],
                ),
                const SizedBox(height: 12),
                ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: LinearProgressIndicator(
                    value: doses.isEmpty ? 0 : taken / doses.length,
                    minHeight: 8,
                    backgroundColor: theme.colorScheme.surfaceContainerHighest,
                  ),
                ),
                if (doses.isEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 12),
                    child: Text('مفيش دوا متسجل. ضيف دوا وحدد مواعيده، والتنبيه هيجيلك في وقته.',
                        style: TextStyle(color: theme.colorScheme.onSurfaceVariant, height: 1.5)),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          if (doses.isEmpty)
            FilledButton(onPressed: () => _openPlanSheet(), child: const Text('ضيف دوا'))
          else
            for (final dose in doses)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: card(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          Text(timeLabel(dose.time),
                              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text('${dose.planName}، ${dose.amount}',
                                style: const TextStyle(fontWeight: FontWeight.w600)),
                          ),
                          _statusChip(dose),
                        ],
                      ),
                      if (dose.needsAction) ...[
                        const SizedBox(height: 12),
                        Row(
                          children: [
                            Expanded(
                              child: FilledButton(
                                onPressed: () => _markTaken(dose),
                                child: const Text('خدتها'),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: OutlinedButton(
                                onPressed: () => _snooze(dose),
                                child: const Text('أجّلها ١٠ دقايق'),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 4),
                        TextButton(
                          onPressed: () => _markAway(dose),
                          child: const Text('أنا بره ومعييش العلاج'),
                        ),
                      ],
                      if (dose.status == DoseStatus.taken && dose.takenAt != null)
                        Padding(
                          padding: const EdgeInsets.only(top: 8),
                          child: Text(
                            'اتاخدت الساعة ${timeLabel('${dose.takenAt!.hour.toString().padLeft(2, '0')}:${dose.takenAt!.minute.toString().padLeft(2, '0')}')}',
                            style: TextStyle(fontSize: 12, color: theme.colorScheme.onSurfaceVariant),
                          ),
                        ),
                      if (dose.status == DoseStatus.away)
                        Padding(
                          padding: const EdgeInsets.only(top: 8),
                          child: Text('اتسجلت بره ومعييش العلاج. خدها أول ما ترجع.',
                              style: TextStyle(fontSize: 12, color: theme.colorScheme.onSurfaceVariant)),
                        ),
                    ],
                  ),
                ),
              ),
          const SizedBox(height: 8),
          Row(
            children: [
              const Expanded(
                child: Text('الأدوية', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
              ),
              TextButton.icon(
                onPressed: () => _openPlanSheet(),
                icon: const Icon(Icons.add, size: 18),
                label: const Text('ضيف'),
              ),
            ],
          ),
          if (book.plans.isEmpty)
            Text('مفيش أدوية متسجلة لسه.',
                style: TextStyle(color: theme.colorScheme.onSurfaceVariant))
          else
            for (final plan in book.plans)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: card(
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(plan.name, style: const TextStyle(fontWeight: FontWeight.bold)),
                            const SizedBox(height: 2),
                            Text(
                              plan.times.map(timeLabel).join('، '),
                              style: TextStyle(fontSize: 12, color: theme.colorScheme.onSurfaceVariant),
                            ),
                          ],
                        ),
                      ),
                      Switch(
                        value: plan.active,
                        onChanged: (value) => _togglePlan(plan, value),
                      ),
                      IconButton(
                        tooltip: 'تعديل',
                        onPressed: () => _openPlanSheet(existing: plan),
                        icon: const Icon(Icons.edit_outlined, size: 20),
                      ),
                      IconButton(
                        tooltip: 'مسح',
                        onPressed: () => _deletePlan(plan),
                        icon: const Icon(Icons.delete_outline, size: 20),
                      ),
                    ],
                  ),
                ),
              ),
        ],
      ),
    );
  }

  Widget _statusChip(Dose dose) {
    final theme = Theme.of(context);
    late String label;
    late Color color;
    switch (dose.status) {
      case DoseStatus.taken:
        label = 'اتاخدت';
        color = theme.colorScheme.primary;
        break;
      case DoseStatus.away:
        label = 'بره';
        color = theme.colorScheme.onSurfaceVariant;
        break;
      case DoseStatus.upcoming:
        label = 'جاية';
        color = theme.colorScheme.onSurfaceVariant;
        break;
      case DoseStatus.due:
        label = 'دلوقتي';
        color = const Color(0xFFFF9500);
        break;
      case DoseStatus.late:
        label = 'متأخرة';
        color = const Color(0xFFFF3B30);
        break;
    }
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(label, style: TextStyle(fontSize: 11, color: color, fontWeight: FontWeight.w600)),
    );
  }
}
