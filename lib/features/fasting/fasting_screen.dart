import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../providers/fekra_provider.dart';
import 'fasting_models.dart';

/// الصيام: صمت النهاردة، القضاء، والاثنين والخميس.
class FastingScreen extends ConsumerWidget {
  const FastingScreen({super.key, this.clock});

  final DateTime Function()? clock;

  DateTime get _now => (clock ?? DateTime.now)();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final now = _now;
    final log = ref.watch(fekraProvider).fasting;
    final fasted = log.fastedOn(now);
    final isSunna = FastingLog.sunnaDay(now);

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
      appBar: AppBar(title: const Text('الصيام')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
        children: [
          card(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(log.weekdayName(now),
                    style: TextStyle(fontSize: 14, color: theme.colorScheme.onSurfaceVariant)),
                const SizedBox(height: 6),
                Text(
                  isSunna ? 'النهاردة يوم صيام مستحب' : 'النهاردة مش من أيام الاثنين والخميس',
                  style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 16),
                if (fasted)
                  Row(
                    children: [
                      Icon(Icons.check_circle, color: theme.colorScheme.primary),
                      const SizedBox(width: 8),
                      const Text('صمت النهاردة', style: TextStyle(fontWeight: FontWeight.w600)),
                      const Spacer(),
                      TextButton(
                        onPressed: () =>
                            ref.read(fekraProvider.notifier).setFasting(log.toggleToday(now)),
                        child: const Text('رجّع'),
                      ),
                    ],
                  )
                else
                  FilledButton(
                    onPressed: () =>
                        ref.read(fekraProvider.notifier).setFasting(log.toggleToday(now)),
                    child: const Text('صمت النهاردة'),
                  ),
                if (log.streak(now) > 1)
                  Padding(
                    padding: const EdgeInsets.only(top: 10),
                    child: Text('${log.streak(now)} أيام ورا بعض',
                        style: TextStyle(fontSize: 12, color: theme.colorScheme.onSurfaceVariant)),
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
                      child: Text('القضاء',
                          style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                    ),
                    IconButton(
                      tooltip: 'زوّد يوم',
                      onPressed: () => ref
                          .read(fekraProvider.notifier)
                          .setFasting(log.copyWith(qadaLeft: log.qadaLeft + 1)),
                      icon: const Icon(Icons.add_circle_outline),
                    ),
                  ],
                ),
                Text('${log.qadaLeft} يوم',
                    style: TextStyle(
                        fontSize: 32,
                        fontWeight: FontWeight.bold,
                        color: theme.colorScheme.primary)),
                const SizedBox(height: 8),
                if (log.qadaLeft > 0)
                  OutlinedButton(
                    onPressed: () =>
                        ref.read(fekraProvider.notifier).setFasting(log.fastQada(now)),
                    child: const Text('قضيت يوم النهاردة'),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          card(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text('الأيام البيض ورمضان',
                    style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold)),
                const SizedBox(height: 6),
                Text(
                  'دول بيتحسبوا بالتقويم الهجري، والتطبيق مش فيه تقويم هجري لحد الآن، فمش بعرض رقم لهم بدل ما يطلع غلط. محتاج قرارك قبل ما أضيفهم.',
                  style: TextStyle(
                      fontSize: 12, color: theme.colorScheme.onSurfaceVariant, height: 1.6),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
