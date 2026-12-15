import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../core/theme/app_theme.dart';
import 'ideas_logic.dart';

/// شاشة «أفكار»: العادات، توقع آخر الشهر، مراجعة أسبوعية، واستغلال الوقت
/// الفاضي. كلها حساب محلي على بيانات المستخدم، من غير أي موديل.
class IdeasScreen extends StatelessWidget {
  const IdeasScreen({
    super.key,
    required this.habits,
    required this.forecast,
    required this.review,
    required this.slots,
    this.onToggleHabit,
    this.onAddHabit,
    this.onRemoveHabit,
    this.now,
  });

  final List<Habit> habits;
  final MonthForecast forecast;
  final WeeklyReview review;
  final List<IdleSlot> slots;
  final void Function(Habit habit)? onToggleHabit;
  final void Function(String title)? onAddHabit;
  final void Function(Habit habit)? onRemoveHabit;
  final DateTime? now;

  @override
  Widget build(BuildContext context) {
    final today = now ?? DateTime.now();
    return Scaffold(
      appBar: AppBar(title: const Text('أفكار')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
        children: [
          HabitsCard(
            habits: habits,
            today: today,
            onToggle: onToggleHabit,
            onAdd: onAddHabit,
            onRemove: onRemoveHabit,
          ),
          const SizedBox(height: 16),
          ForecastCard(forecast: forecast, today: today),
          const SizedBox(height: 16),
          ReviewCard(review: review),
          const SizedBox(height: 16),
          IdleCard(slots: slots, today: today),
        ],
      ),
    );
  }
}

class _Card extends StatelessWidget {
  const _Card({required this.title, required this.child, this.hint});
  final String title;
  final String? hint;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Theme.of(context).dividerColor.withValues(alpha: 0.35)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(title,
              style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
          if (hint != null) ...[
            const SizedBox(height: 4),
            Text(hint!,
                style: TextStyle(
                    fontSize: 13,
                    color: Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.6))),
          ],
          const SizedBox(height: 14),
          child,
        ],
      ),
    );
  }
}

String _money(double v) => NumberFormat.decimalPattern('ar').format(v.round());

/// ساعة بنظام ٢٤ ساعة، من غير أي علامات لغة عشان ما تطلعش مربعات.
String _hhmm(DateTime d) =>
    '${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';

String _duration(int minutes) => '$minutes دقيقة';

// ------------------------------------------------------------------ العادات

class HabitsCard extends StatelessWidget {
  const HabitsCard({
    super.key,
    required this.habits,
    required this.today,
    this.onToggle,
    this.onAdd,
    this.onRemove,
  });

  final List<Habit> habits;
  final DateTime today;
  final void Function(Habit habit)? onToggle;
  final void Function(String title)? onAdd;
  final void Function(Habit habit)? onRemove;

  Future<void> _addDialog(BuildContext context) async {
    final title = await showDialog<String>(
      context: context,
      builder: (_) => const _NewHabitDialog(),
    );
    final t = title?.trim() ?? '';
    if (t.isNotEmpty) onAdd?.call(t);
  }

  Future<void> _confirmRemove(BuildContext context, Habit habit) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('تشيل «${habit.title}»؟'),
        content: const Text('الأيام اللي عملتها هتتشال معاها.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('لأ'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('شيلها'),
          ),
        ],
      ),
    );
    if (ok == true) onRemove?.call(habit);
  }

  @override
  Widget build(BuildContext context) {
    final doneCount = habits.where((h) => h.doneOn(today)).length;
    return _Card(
      title: 'العادات',
      hint: habits.isEmpty
          ? 'لسه مفيش عادات. ابدأ بواحدة بس.'
          : '$doneCount من ${habits.length} اتعملوا النهاردة',
      child: Column(
        children: [
          for (final h in habits)
            InkWell(
              onTap: onToggle == null ? null : () => onToggle!(h),
              onLongPress: onRemove == null ? null : () => _confirmRemove(context, h),
              borderRadius: BorderRadius.circular(14),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
                child: Row(
                  children: [
                    Icon(
                      h.doneOn(today)
                          ? Icons.check_circle_rounded
                          : Icons.radio_button_unchecked_rounded,
                      color: h.doneOn(today)
                          ? AppTheme.accentGreen
                          : Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.35),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(h.title,
                          style: const TextStyle(fontSize: 15)),
                    ),
                    if (h.streak > 1)
                      Text('${h.streak} أيام ورا بعض',
                          style: TextStyle(
                              fontSize: 12,
                              color: AppTheme.accentGreen,
                              fontWeight: FontWeight.w600)),
                  ],
                ),
              ),
            ),
          if (onAdd != null)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: TextButton.icon(
                onPressed: () => _addDialog(context),
                icon: const Icon(Icons.add_rounded, size: 20),
                label: Text(habits.isEmpty ? 'أضف أول عادة' : 'عادة جديدة'),
              ),
            ),
        ],
      ),
    );
  }
}

// ------------------------------------------------------------ توقع آخر الشهر

class ForecastCard extends StatelessWidget {
  const ForecastCard({super.key, required this.forecast, required this.today});

  final MonthForecast forecast;
  final DateTime today;

  @override
  Widget build(BuildContext context) {
    final f = forecast;
    final short = f.willEndShort;
    return _Card(
      title: 'توقع آخر الشهر',
      hint: 'بمعدل صرفك الحالي، فاضل ${f.daysLeft} يوم',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                '${short ? '-' : ''}${_money(f.projectedEnd.abs())}',
                style: TextStyle(
                    fontSize: 30,
                    fontWeight: FontWeight.w800,
                    color: short ? AppTheme.accentRed : AppTheme.accentGreen),
              ),
              const SizedBox(width: 6),
              Padding(
                padding: const EdgeInsets.only(bottom: 5),
                child: Text('جنيه',
                    style: TextStyle(
                        fontSize: 13,
                        color: Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.6))),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            short
                ? 'لو كمّلت بنفس المعدل هتقفل الشهر ناقص ${_money(f.projectedEnd.abs())} جنيه.'
                : 'لو كمّلت بنفس المعدل هيتبقى معاك ${_money(f.projectedEnd)} جنيه آخر الشهر.',
            style: const TextStyle(fontSize: 13, height: 1.5),
          ),
          const SizedBox(height: 10),
          Text(
            'صرفت ${_money(f.spentSoFar)} جنيه في ${today.day} يوم، يعني ${_money(f.dailyAverage)} في اليوم.',
            style: TextStyle(
                fontSize: 12,
                color: Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.6)),
          ),
        ],
      ),
    );
  }
}

// ------------------------------------------------------------ مراجعة أسبوعية

class ReviewCard extends StatelessWidget {
  const ReviewCard({super.key, required this.review});

  final WeeklyReview review;

  @override
  Widget build(BuildContext context) {
    final r = review;
    final change = r.changePct;
    return _Card(
      title: 'مراجعة الأسبوع',
      hint: 'آخر ٧ أيام',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: _Stat(label: 'صرفت', value: '${_money(r.spent)} جنيه'),
              ),
              Expanded(
                child: _Stat(label: 'دخل', value: '${_money(r.income)} جنيه'),
              ),
            ],
          ),
          const SizedBox(height: 12),
          if (r.topCategory != null)
            Text('أكبر بند: ${r.topCategory} بـ${_money(r.topCategoryAmount)} جنيه',
                style: const TextStyle(fontSize: 13)),
          if (change != null) ...[
            const SizedBox(height: 6),
            Text(
              change <= 0
                  ? 'أقل من الأسبوع اللي فات بنسبة ${(change.abs() * 100).round()}٪'
                  : 'أكتر من الأسبوع اللي فات بنسبة ${(change * 100).round()}٪',
              style: TextStyle(
                  fontSize: 13,
                  color: change <= 0 ? AppTheme.accentGreen : AppTheme.accentRed),
            ),
          ],
          const SizedBox(height: 6),
          Text(
            '${r.completedEvents} مواعيد خلصت'
            '${r.missedEvents == 0 ? '' : r.missedEvents == 1 ? '، وميعاد واحد فات من غير ما تتعلّم' : '، و${r.missedEvents} مواعيد فاتت من غير ما تتعلّم'}',
            style: TextStyle(
                fontSize: 12,
                color: Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.6)),
          ),
        ],
      ),
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat({required this.label, required this.value});
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label,
            style: TextStyle(
                fontSize: 12,
                color: Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.55))),
        const SizedBox(height: 2),
        Text(value,
            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
      ],
    );
  }
}

// -------------------------------------------------------- استغلال الوقت الفاضي

class IdleCard extends StatelessWidget {
  const IdleCard({super.key, required this.slots, required this.today});

  final List<IdleSlot> slots;
  final DateTime today;

  @override
  Widget build(BuildContext context) {
    return _Card(
      title: 'وقت فاضي',
      hint: slots.isEmpty
          ? 'مفيش فراغ محترم في يومك'
          : slots.length == 1
              ? 'فراغ واحد في يومك'
              : '${slots.length} فراغات في يومك',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final s in slots)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Row(
                children: [
                  Container(
                    width: 4,
                    height: 28,
                    decoration: BoxDecoration(
                      color: AppTheme.primaryBlue,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Text(_hhmm(s.start),
                      style: const TextStyle(fontSize: 15)),
                  Container(
                    width: 12,
                    height: 2,
                    margin: const EdgeInsets.symmetric(horizontal: 8),
                    color: Theme.of(context)
                        .colorScheme
                        .onSurface
                        .withValues(alpha: 0.35),
                  ),
                  Text(_hhmm(s.end),
                      style: const TextStyle(fontSize: 15)),
                  const Spacer(),
                  Text(_duration(s.minutes),
                      style: TextStyle(
                          fontSize: 12,
                          color:
                              Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.6))),
                ],
              ),
            ),
        ],
      ),
    );
  }
}


/// نافذة إضافة عادة. StatefulWidget عشان الـcontroller بيتقفل بعد ما النافذة
/// تختفي بالكامل، مش وهي لسه بتتقفل.
class _NewHabitDialog extends StatefulWidget {
  const _NewHabitDialog();

  @override
  State<_NewHabitDialog> createState() => _NewHabitDialogState();
}

class _NewHabitDialogState extends State<_NewHabitDialog> {
  final _controller = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('عادة جديدة'),
      content: TextField(
        controller: _controller,
        autofocus: true,
        decoration: const InputDecoration(hintText: 'مثال: مشي نص ساعة'),
        onSubmitted: (v) => Navigator.of(context).pop(v),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('إلغاء'),
        ),
        FilledButton(
          onPressed: () => Navigator.of(context).pop(_controller.text),
          child: const Text('أضف'),
        ),
      ],
    );
  }
}
