import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../providers/fekra_provider.dart';
import 'ideas_logic.dart';
import 'ideas_screen.dart';

/// الصفحة الحقيقية: بتقرا الحالة المتزامنة (العادات + المعاملات + المواعيد).
/// العادات سجلات في الحساب زي أي داتا تانية، فبترجع على أي موبايل.
class IdeasPage extends ConsumerWidget {
  const IdeasPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(fekraProvider);
    final now = DateTime.now();
    final habits = habitsFrom(state.habits, state.habitDays);
    final forecast = forecastMonth(
      availableNow: state.availableForDisplay,
      transactions: state.transactions,
      now: now,
    );
    final review = weeklyReview(
      transactions: state.transactions,
      events: state.events,
      now: now,
    );
    final dayStart = DateTime(now.year, now.month, now.day, 8);
    final dayEnd = DateTime(now.year, now.month, now.day, 22);
    final slots = idleSlots(
      events: state.events,
      day: now,
      from: now.isAfter(dayStart) ? now : dayStart,
      to: dayEnd,
    );
    return IdeasScreen(
      habits: habits,
      forecast: forecast,
      review: review,
      slots: slots,
      onToggleHabit: (habit) =>
          ref.read(fekraProvider.notifier).toggleHabitDay(habit.id, now),
      onAddHabit: (title) =>
          ref.read(fekraProvider.notifier).addHabit(title),
      onRemoveHabit: (habit) =>
          ref.read(fekraProvider.notifier).removeHabit(habit.id),
      now: now,
    );
  }
}
