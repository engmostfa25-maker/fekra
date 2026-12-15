import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../providers/fekra_provider.dart';
import 'ideas_logic.dart';
import 'ideas_screen.dart';

/// الصفحة الحقيقية: بتقرا الحالة المحلية والمواعيد، وبتخزن العادات على
/// الجهاز بس. مفيش أي نداء سيرفر ولا موديل.
class IdeasPage extends ConsumerStatefulWidget {
  const IdeasPage({super.key});

  @override
  ConsumerState<IdeasPage> createState() => _IdeasPageState();
}

class _IdeasPageState extends ConsumerState<IdeasPage> {
  List<Habit> _habits = const [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final habits = await HabitStore.load();
    if (!mounted) return;
    setState(() {
      _habits = habits;
      _loading = false;
    });
  }

  Future<void> _toggle(Habit habit) async {
    final next = _habits
        .map((h) => h.id == habit.id ? h.toggled(DateTime.now()) : h)
        .toList();
    setState(() => _habits = next);
    await HabitStore.save(next);
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(fekraProvider);
    final now = DateTime.now();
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
    if (_loading) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    return IdeasScreen(
      habits: _habits,
      forecast: forecast,
      review: review,
      slots: slots,
      onToggleHabit: _toggle,
      now: now,
    );
  }
}
