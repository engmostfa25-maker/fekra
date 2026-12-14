import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../providers/fekra_provider.dart';
import '../models/medication_models.dart';


/// شاشة الجرعة بملء الشاشة: بتفتح من تنبيه الجرعة، وفيها «خدتها» و«أجّلها
/// ١٠ دقايق» و«أنا بره ومعييش العلاج». كل تصرف بيتسجل في نفس اللحظة.
class DoseAlarmScreen extends ConsumerWidget {
  const DoseAlarmScreen({super.key, required this.planId, required this.time, this.clock});

  final String planId;
  final String time;
  final DateTime Function()? clock;

  DateTime get _now => (clock ?? DateTime.now)();

  static String _timeLabel(String time) {
    final parts = time.split(':');
    final hour = int.tryParse(parts.first) ?? 0;
    final minute = parts.length > 1 ? int.tryParse(parts[1]) ?? 0 : 0;
    final h = hour % 12 == 0 ? 12 : hour % 12;
    final suffix = hour < 12 ? 'ص' : 'م';
    return '$h:${minute.toString().padLeft(2, '0')} $suffix';
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final book = ref.watch(fekraProvider).medications;
    final plan = book.plans.where((p) => p.id == planId).cast<MedicationPlan?>().firstWhere(
          (p) => true,
          orElse: () => null,
        );

    if (plan == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('الدوا')),
        body: const Center(child: Text('الدوا ده مش موجود في الدفتر.')),
      );
    }

    void markTaken() {
      final taken = Map<String, String>.from(plan.taken);
      taken[MedicationPlan.doseKey(_now, time)] = _now.toIso8601String();
      final updated = book.plans
          .map((p) => p.id == plan.id ? p.copyWith(taken: taken) : p)
          .toList();
      ref.read(fekraProvider.notifier).setMedications(MedicationBook(plans: updated));
      Navigator.of(context).pop();
    }

    void markAway() {
      final away = Map<String, String>.from(plan.away);
      away[MedicationPlan.doseKey(_now, time)] = _now.toIso8601String();
      final updated = book.plans
          .map((p) => p.id == plan.id ? p.copyWith(away: away) : p)
          .toList();
      ref.read(fekraProvider.notifier).setMedications(MedicationBook(plans: updated));
      Navigator.of(context).pop();
    }

    void snooze() {
      ref.read(fekraProvider.notifier).snoozeMedicationDose(
        MedAlarmSpec(planId: plan.id, name: plan.name, amount: plan.amount, time: time),
        minutes: 10,
      );
      Navigator.of(context).pop();
    }

    return Scaffold(
      backgroundColor: theme.colorScheme.surface,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 24, 24, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Spacer(),
              Icon(Icons.medication_liquid, size: 64, color: theme.colorScheme.primary),
              const SizedBox(height: 16),
              Text('وقت الدوا',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 16, color: theme.colorScheme.onSurfaceVariant)),
              const SizedBox(height: 8),
              Text(plan.name,
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontSize: 32, fontWeight: FontWeight.bold)),
              const SizedBox(height: 8),
              Text('${plan.amount}، ${_timeLabel(time)}',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 18, color: theme.colorScheme.onSurfaceVariant)),
              if (plan.note.isNotEmpty) ...[
                const SizedBox(height: 12),
                Text(plan.note,
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 14, color: theme.colorScheme.onSurfaceVariant)),
              ],
              const Spacer(),
              FilledButton(
                onPressed: markTaken,
                style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(56)),
                child: const Text('خدتها', style: TextStyle(fontSize: 18)),
              ),
              const SizedBox(height: 12),
              OutlinedButton(
                onPressed: snooze,
                style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(52)),
                child: const Text('أجّلها ١٠ دقايق'),
              ),
              const SizedBox(height: 12),
              TextButton(
                onPressed: markAway,
                child: const Text('أنا بره ومعييش العلاج'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
