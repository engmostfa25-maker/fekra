import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../providers/fekra_provider.dart';
import '../services/daily_money_service.dart';

/// فلوس النهاردة: رقم واحد كل صباح، وتفصيله تحته.
///
/// الرقم بيتحسب من داتا المستخدم الموجودة (الدخل، الالتزامات، اللي اتصرف)،
/// فمفيش أي استدعاء موديل ولا سيرفر: صفر سنت.
class DailyMoneyScreen extends ConsumerWidget {
  const DailyMoneyScreen({super.key, this.clock});

  final DateTime Function()? clock;

  DateTime get _now => (clock ?? DateTime.now)();

  static String money(double value, String currency) {
    final rounded = value.round();
    final digits = rounded.abs().toString();
    final buffer = StringBuffer();
    for (var i = 0; i < digits.length; i++) {
      if (i > 0 && (digits.length - i) % 3 == 0) buffer.write(',');
      buffer.write(digits[i]);
    }
    return '${rounded < 0 ? '-' : ''}$buffer $currency';
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final state = ref.watch(fekraProvider);
    final now = _now;
    final plan = DailyMoneyService.planFor(
      available: state.availableBalance,
      commitments: state.commitments,
      transactions: state.transactions,
      salaryDay: state.profile.salaryDay,
      now: now,
    );
    final currency = state.profile.currency;
    final alert = state.dailyMoney;
    final alertEnabled = alert['enabled'] as bool? ?? true;
    final alertHour = (alert['hour'] as num?)?.toInt() ?? 8;
    final alertMinute = (alert['minute'] as num?)?.toInt() ?? 0;

    Widget card({required Widget child, Color? color}) => Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: color ?? theme.colorScheme.surface,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: theme.colorScheme.outlineVariant),
          ),
          child: child,
        );

    Widget row(String label, String value) => Padding(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Row(
            children: [
              Expanded(
                child: Text(label,
                    style: TextStyle(fontSize: 13, color: theme.colorScheme.onSurfaceVariant)),
              ),
              Text(value, style: const TextStyle(fontWeight: FontWeight.w600)),
            ],
          ),
        );

    return Scaffold(
      appBar: AppBar(title: const Text('فلوس النهاردة')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
        children: [
          card(
            color: theme.colorScheme.primary.withValues(alpha: 0.06),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text('تقدر تصرف النهاردة',
                    style: TextStyle(fontSize: 14, color: theme.colorScheme.onSurfaceVariant)),
                const SizedBox(height: 6),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.baseline,
                  textBaseline: TextBaseline.alphabetic,
                  children: [
                    Text(
                      money(plan.perDay, ''),
                      style: TextStyle(
                          fontSize: 40,
                          fontWeight: FontWeight.bold,
                          color: theme.colorScheme.primary),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      currency,
                      style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w600,
                          color: theme.colorScheme.primary),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  plan.daysLeft == 1
                      ? 'ده رقم آخر يوم قبل القبض'
                      : 'مقسوم على ${plan.daysLeft} يوم لحد القبض',
                  style: TextStyle(fontSize: 12, color: theme.colorScheme.onSurfaceVariant),
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Text('اتصرفت من رقم النهاردة',
                        style: TextStyle(fontSize: 12, color: theme.colorScheme.onSurfaceVariant)),
                    const Spacer(),
                    Text('${money(plan.spentToday, currency)} من ${money(plan.perDay, currency)}',
                        style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
                  ],
                ),
                const SizedBox(height: 6),
                ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: LinearProgressIndicator(
                    value: plan.perDay <= 0
                        ? 1
                        : (plan.spentToday / plan.perDay).clamp(0.0, 1.0),
                    minHeight: 8,
                    backgroundColor: theme.colorScheme.surfaceContainerHighest,
                  ),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Text('صرفت النهاردة ${money(plan.spentToday, currency)}',
                        style: TextStyle(
                            fontSize: 12, color: theme.colorScheme.onSurfaceVariant)),
                    const Spacer(),
                    Text(
                      plan.overToday
                          ? 'زيادة ${money(-plan.remainingToday, currency)}'
                          : 'باقي ${money(plan.remainingToday, currency)}',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: plan.overToday
                            ? const Color(0xFFFF3B30)
                            : theme.colorScheme.onSurfaceVariant,
                      ),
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
                const Text('إزاي طلع الرقم',
                    style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold)),
                const SizedBox(height: 6),
                row('الرصيد المتاح للصرف', money(plan.available, currency)),
                row('التزامات جاية قبل القبض', money(plan.obligationsLeft, currency)),
                row('المتاح بعد الالتزامات', money(plan.free, currency)),
                row('على كام يوم', '${plan.daysLeft} يوم'),
              ],
            ),
          ),
          if (plan.upcoming.isNotEmpty) ...[
            const SizedBox(height: 12),
            card(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Text('الالتزامات الجاية',
                      style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold)),
                  const SizedBox(height: 4),
                  for (final item in plan.upcoming)
                    row('${item.title}، يوم ${item.dueDay}',
                        money(item.monthlyAmount, currency)),
                ],
              ),
            ),
          ],
          const SizedBox(height: 12),
          card(
            child: Material(
              type: MaterialType.transparency,
              child: SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('تنبيه الصبح بالرقم'),
              subtitle: Text('كل يوم الساعة ${alertHour % 12 == 0 ? 12 : alertHour % 12}:${alertMinute.toString().padLeft(2, '0')} ${alertHour < 12 ? 'ص' : 'م'}'),
              value: alertEnabled,
                onChanged: (value) => ref
                    .read(fekraProvider.notifier)
                    .setDailyMoneyAlert(enabled: value, hour: alertHour, minute: alertMinute),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
