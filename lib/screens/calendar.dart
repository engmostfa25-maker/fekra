import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart' hide TextDirection;
import '../features/muslim/models/muslim_settings_model.dart';
import '../features/muslim/providers/muslim_provider.dart';
import '../features/muslim/services/prayer_time_service.dart';
import '../models/fekra_models.dart';
import '../providers/fekra_provider.dart';
import '../widgets/fekra_shell.dart';

class CalendarScreen extends ConsumerWidget {
  const CalendarScreen({Key? key}) : super(key: key);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(fekraProvider);
    final notifier = ref.read(fekraProvider.notifier);
    final muslimSettings = ref.watch(muslimSettingsProvider);
    final todayPrayers = ref.watch(todayPrayersProvider);

    final List<_TimelineEntry> timelineEntries = [];
    for (final ev in state.events) {
      timelineEntries.add(_TimelineEntry.event(ev));
    }

    if (muslimSettings.isEnabled && muslimSettings.showPrayersOnTimeline) {
      for (final p in todayPrayers.mandatoryPrayers) {
        timelineEntries.add(_TimelineEntry.prayer(p));
      }
    }

    timelineEntries.sort((a, b) => a.time.compareTo(b.time));
    final theme = Theme.of(context);

    return Scaffold(
      extendBody: true,
      backgroundColor: theme.scaffoldBackgroundColor,
      appBar: AppBar(
        title: const Text('الأجندة الذكية'),
        actions: [
          CupertinoButton(
            padding: const EdgeInsets.symmetric(horizontal: 10),
            onPressed: () {
              final tomorrow = DateTime.now().add(const Duration(days: 1));
              notifier.addEvent(
                title: 'قناص الفراغات: ${state.profile.targetSkill}',
                type: EventType.skill,
                startTime: DateTime(tomorrow.year, tomorrow.month, tomorrow.day, 19),
                endTime: DateTime(tomorrow.year, tomorrow.month, tomorrow.day, 20, 30),
                scheduleReminders: true,
              );
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('تم إضافة جلسة تطوير مهارة (Anti-Burnout)')),
              );
            },
            child: const Row(
              children: [
                Icon(CupertinoIcons.sparkles, color: Color(0xFFFF9500), size: 18),
                SizedBox(width: 4),
                Text('قناص الفراغات', style: TextStyle(fontSize: 13, fontFamily: 'Cairo')),
              ],
            ),
          ),
        ],
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 680),
          child: ListView(
            physics: const BouncingScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 100),
            children: [
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  const _LegendChip('عمل رسمي', Color(0xFF5856D6)),
                  const _LegendChip('شخصي', Color(0xFF007AFF)),
                  const _LegendChip('تطوير مهارة', Color(0xFFFF9500)),
                  const _LegendChip('التزام مالي', Color(0xFFFF3B30)),
                  if (muslimSettings.isEnabled)
                    const _LegendChip('الصلوات الخمس (فواصل إيمانية)', Color(0xFF10B981)),
                ],
              ),
              const SizedBox(height: 16),
              Container(
                decoration: BoxDecoration(
                  color: theme.colorScheme.surface,
                  borderRadius: BorderRadius.circular(18),
                ),
                child: Column(
                  children: [
                    if (timelineEntries.isEmpty)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 36, horizontal: 16),
                        child: Center(
                          child: Column(
                            children: [
                              Icon(
                                CupertinoIcons.calendar_badge_plus,
                                size: 40,
                                color: theme.colorScheme.onSurfaceVariant.withValues(alpha: 0.5),
                              ),
                              const SizedBox(height: 10),
                              Text(
                                'لا توجد مواعيد أو حصص مسجلة اليوم',
                                style: TextStyle(
                                  fontSize: 15,
                                  fontWeight: FontWeight.w600,
                                  color: theme.colorScheme.onSurface,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                'اضغط على زر "إضافة ميعاد جديد" بالأسفل أو استخدم المساعد الصوتي',
                                style: TextStyle(fontSize: 12, color: theme.colorScheme.onSurfaceVariant),
                                textAlign: TextAlign.center,
                              ),
                            ],
                          ),
                        ),
                      )
                    else
                      for (int i = 0; i < timelineEntries.length; i++) ...[
                        if (i > 0) Divider(height: 1, indent: 48, color: theme.colorScheme.outlineVariant),
                        if (timelineEntries[i].isPrayer)
                          _buildPrayerAnchorTile(context, timelineEntries[i].prayer!)
                        else
                          _buildEventTile(context, timelineEntries[i].event!, state.profile.currency, notifier),
                      ],
                  ],
                ),
              ),
              const SizedBox(height: 16),
              CupertinoButton(
                color: const Color(0xFF007AFF),
                borderRadius: BorderRadius.circular(14),
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
                onPressed: () => _showAddEventDialog(context, ref),
                child: const Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(CupertinoIcons.add_circled_solid, color: Colors.white),
                    SizedBox(width: 8),
                    Flexible(
                      child: Text(
                        'إضافة ميعاد جديد',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(color: Colors.white, fontFamily: 'Cairo', fontWeight: FontWeight.w600),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
      bottomNavigationBar: const FekraBottomNav(currentIndex: 1),
    );
  }

  Widget _buildEventTile(BuildContext context, FekraEvent ev, String cur, FekraNotifier notifier) {
    final theme = Theme.of(context);
    final color = _colorFor(ev.type);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
      child: Row(
        children: [
          CupertinoButton(
            padding: EdgeInsets.zero,
            minSize: 0,
            onPressed: () => notifier.toggleEventCompleted(ev.id),
            child: Icon(
              ev.isCompleted ? CupertinoIcons.checkmark_circle_fill : CupertinoIcons.circle,
              color: ev.isCompleted ? color : const Color(0xFFC7C7CC),
              size: 24,
            ),
          ),
          const SizedBox(width: 10),
          Container(
            width: 5,
            height: 38,
            decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(3)),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  ev.title,
                  style: TextStyle(
                    fontWeight: FontWeight.w600,
                    fontSize: 15,
                    color: theme.colorScheme.onSurface,
                    decoration: ev.isCompleted ? TextDecoration.lineThrough : null,
                  ),
                ),
                Text(
                  '${ev.startTime.day}/${ev.startTime.month} • ${ev.startTime.hour.toString().padLeft(2, '0')}:${ev.startTime.minute.toString().padLeft(2, '0')} - ${ev.endTime.hour.toString().padLeft(2, '0')}:${ev.endTime.minute.toString().padLeft(2, '0')}',
                  style: TextStyle(fontSize: 12, color: theme.colorScheme.onSurfaceVariant),
                ),
              ],
            ),
          ),
          if (ev.linkedAmount != null)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: theme.brightness == Brightness.dark ? const Color(0xFF3B1D1D) : const Color(0xFFFFECEB),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(
                '${ev.linkedAmount!.toStringAsFixed(0)} $cur',
                style: const TextStyle(fontSize: 12, color: Color(0xFFFF3B30), fontWeight: FontWeight.w600),
              ),
            ),
        ],
      ),
    );
  }

  Color _colorFor(EventType type) {
    switch (type) {
      case EventType.work:
        return const Color(0xFF5856D6);
      case EventType.personal:
        return const Color(0xFF007AFF);
      case EventType.skill:
        return const Color(0xFFFF9500);
      case EventType.finance:
        return const Color(0xFFFF3B30);
    }
  }

  void _showAddEventDialog(BuildContext context, WidgetRef ref) {
    final titleCtrl = TextEditingController();
    final amountCtrl = TextEditingController();
    EventType selectedType = EventType.personal;
    int selectedHour = 19;

    showCupertinoDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setState) {
          final start = DateTime(DateTime.now().year, DateTime.now().month, DateTime.now().day, selectedHour);
          final end = start.add(const Duration(hours: 1));
          final conflict = ref.read(fekraProvider.notifier).isDuringWorkHours(start) &&
              selectedType != EventType.work;
          final muslimSettings = ref.read(muslimSettingsProvider);
          final prayerConflict = PrayerTimeService.checkPrayerConflict(
            startTime: start,
            endTime: end,
            settings: muslimSettings,
          );

          return CupertinoAlertDialog(
            title: const Text('ميعاد جديد'),
            content: Material(
              color: Colors.transparent,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const SizedBox(height: 10),
                  CupertinoTextField(controller: titleCtrl, placeholder: 'عنوان الميعاد'),
                  const SizedBox(height: 8),
                  CupertinoSlidingSegmentedControl<EventType>(
                    groupValue: selectedType,
                    children: const {
                      EventType.personal: Text('شخصي', style: TextStyle(fontSize: 12)),
                      EventType.skill: Text('مهارة', style: TextStyle(fontSize: 12)),
                      EventType.finance: Text('مالي', style: TextStyle(fontSize: 12)),
                    },
                    onValueChanged: (v) => setState(() => selectedType = v ?? EventType.personal),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text('الساعة:', style: TextStyle(fontSize: 13)),
                      DropdownButton<int>(
                        value: selectedHour,
                        items: List.generate(16, (i) => i + 8)
                            .map((h) => DropdownMenuItem(value: h, child: Text('$h:00')))
                            .toList(),
                        onChanged: (v) => setState(() => selectedHour = v ?? 19),
                      ),
                    ],
                  ),
                  if (conflict)
                    Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: const Color(0xFFFFF4E5),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: const Text(
                        'تنبيه (BR-04): يتقاطع مع ساعات العمل الرسمية!',
                        style: TextStyle(fontSize: 11, color: Color(0xFFB45309)),
                      ),
                    ),
                  if (prayerConflict != null)
                    Container(
                      margin: const EdgeInsets.only(top: 6),
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: const Color(0xFFE8F5E9),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: const Color(0xFFA5D6A7)),
                      ),
                      child: Row(
                        children: [
                          const Icon(CupertinoIcons.moon_fill, color: Color(0xFF2E7D32), size: 14),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              prayerConflict.message,
                              style: const TextStyle(fontSize: 11, color: Color(0xFF1B5E20), fontWeight: FontWeight.bold),
                            ),
                          ),
                        ],
                      ),
                    ),
                  const SizedBox(height: 8),
                  CupertinoTextField(
                    controller: amountCtrl,
                    keyboardType: TextInputType.number,
                    placeholder: 'مبلغ مالي مرتبط (اختياري)',
                  ),
                ],
              ),
            ),
            actions: [
              CupertinoDialogAction(onPressed: () => Navigator.pop(ctx), child: const Text('إلغاء')),
              CupertinoDialogAction(
                isDefaultAction: true,
                onPressed: () {
                  if (titleCtrl.text.trim().isEmpty) return;
                  final amt = double.tryParse(amountCtrl.text);
                  ref.read(fekraProvider.notifier).addEvent(
                        title: titleCtrl.text.trim(),
                        type: selectedType,
                        startTime: start,
                        endTime: start.add(const Duration(hours: 1)),
                        linkedAmount: amt,
                        linkedTxType: amt != null ? TransactionType.expense : null,
                        scheduleReminders: true,
                      );
                  Navigator.pop(ctx);
                },
                child: const Text('حفظ'),
              ),
            ],
          );
        },
      ),
    );
  }
  Widget _buildPrayerAnchorTile(BuildContext context, PrayerItem prayer) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF142921) : const Color(0xFFE8F3EE),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: isDark ? const Color(0xFF1F4436) : const Color(0xFFC6E7D9)),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(7),
            decoration: BoxDecoration(
              color: isDark ? const Color(0xFF1F4436) : const Color(0xFFC6E7D9),
              shape: BoxShape.circle,
            ),
            child: Icon(CupertinoIcons.moon_fill, color: isDark ? const Color(0xFF34D399) : const Color(0xFF2E6F56), size: 16),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        prayer.arabicName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontFamily: 'Cairo',
                          fontWeight: FontWeight.w800,
                          fontSize: 14,
                          color: isDark ? const Color(0xFF34D399) : const Color(0xFF2E6F56),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Flexible(
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1.5),
                        decoration: BoxDecoration(
                          color: isDark ? const Color(0xFF1F4436) : const Color(0xFFC6E7D9),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          'فاصل زمني ثابت',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 9.5,
                            fontWeight: FontWeight.bold,
                            color: isDark ? const Color(0xFF6EE7B7) : const Color(0xFF1E513F),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 1),
                Text(
                  'محطة إيمانية للصلاة والراحة',
                  style: TextStyle(fontSize: 11, color: isDark ? const Color(0xFFA7F3D0) : const Color(0xFF4A7C6A)),
                ),
              ],
            ),
          ),
          Text(
            prayer.formattedTime,
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.bold,
              color: isDark ? const Color(0xFF34D399) : const Color(0xFF2E6F56),
            ),
          ),
        ],
      ),
    );
  }
}

class _LegendChip extends StatelessWidget {
  final String label;
  final Color color;
  const _LegendChip(this.label, this.color);

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(color: theme.colorScheme.surface, borderRadius: BorderRadius.circular(14)),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          CircleAvatar(radius: 4.5, backgroundColor: color),
          const SizedBox(width: 6),
          Text(label, style: TextStyle(fontSize: 12, color: theme.colorScheme.onSurface)),
        ],
      ),
    );
  }
}

class _TimelineEntry {
  final DateTime time;
  final FekraEvent? event;
  final PrayerItem? prayer;

  _TimelineEntry.event(this.event)
      : time = event!.startTime,
        prayer = null;

  _TimelineEntry.prayer(this.prayer)
      : time = prayer!.time,
        event = null;

  bool get isPrayer => prayer != null;
}

