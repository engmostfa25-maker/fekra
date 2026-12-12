import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import '../../../models/fekra_models.dart';
import '../agenda_common.dart';
import 'agenda_event_tile.dart';

/// كالندر الشهر: نفس المواعيد والمهام، بس على شبكة أيام.
class CalendarMonthView extends StatelessWidget {
  final List<FekraEvent> events;
  final String currency;
  final DateTime visibleMonth;
  final DateTime selectedDay;
  final DateTime now;
  final ValueChanged<DateTime> onSelectDay;
  final ValueChanged<DateTime> onShiftMonth;
  final ValueChanged<FekraEvent> onToggleComplete;
  final VoidCallback onAddEvent;
  final ValueChanged<FekraEvent>? onEditTime;

  const CalendarMonthView({
    Key? key,
    required this.events,
    required this.currency,
    required this.visibleMonth,
    required this.selectedDay,
    required this.now,
    required this.onSelectDay,
    required this.onShiftMonth,
    required this.onToggleComplete,
    required this.onAddEvent,
    this.onEditTime,
  }) : super(key: key);

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final first = DateTime(visibleMonth.year, visibleMonth.month, 1);
    final daysInMonth = DateTime(visibleMonth.year, visibleMonth.month + 1, 0).day;
    final leading = agendaWeekColumn(first);
    final cellCount = ((leading + daysInMonth) / 7).ceil() * 7;
    final dayEvents = agendaEventsForDay(events, selectedDay);

    return ListView(
      physics: const BouncingScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 100),
      children: [
        Row(
          children: [
            _ArrowButton(
              icon: CupertinoIcons.chevron_right,
              onTap: () => onShiftMonth(DateTime(first.year, first.month - 1, 1)),
            ),
            Expanded(
              child: Text(
                agendaMonthLabel(first),
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontFamily: 'Cairo',
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                  color: theme.colorScheme.onSurface,
                ),
              ),
            ),
            _ArrowButton(
              icon: CupertinoIcons.chevron_left,
              onTap: () => onShiftMonth(DateTime(first.year, first.month + 1, 1)),
            ),
          ],
        ),
        const SizedBox(height: 6),
        Container(
          decoration: BoxDecoration(
            color: theme.colorScheme.surface,
            borderRadius: BorderRadius.circular(18),
          ),
          padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 6),
          child: Column(
            children: [
              Row(
                children: agendaWeekdayShort
                    .map(
                      (d) => Expanded(
                        child: Text(
                          d,
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 10.5,
                            fontWeight: FontWeight.w600,
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ),
                    )
                    .toList(),
              ),
              const SizedBox(height: 4),
              for (int row = 0; row < cellCount ~/ 7; row++)
                Row(
                  children: List.generate(7, (col) {
                    final index = row * 7 + col;
                    final dayNumber = index - leading + 1;
                    if (dayNumber < 1 || dayNumber > daysInMonth) {
                      return const Expanded(child: SizedBox(height: 56));
                    }
                    final date = DateTime(first.year, first.month, dayNumber);
                    return Expanded(
                      child: _DayCell(
                        date: date,
                        events: agendaEventsForDay(events, date),
                        isToday: agendaSameDay(date, now),
                        isSelected: agendaSameDay(date, selectedDay),
                        isDark: isDark,
                        onTap: () => onSelectDay(date),
                      ),
                    );
                  }),
                ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        Row(
          children: [
            Text(
              agendaRelativeDayLabel(selectedDay, now),
              style: TextStyle(
                fontFamily: 'Cairo',
                fontSize: 14,
                fontWeight: FontWeight.w700,
                color: theme.colorScheme.onSurface,
              ),
            ),
            const SizedBox(width: 8),
            Text(
              agendaCountLabel(dayEvents.length),
              style: TextStyle(fontSize: 11.5, color: theme.colorScheme.onSurfaceVariant),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Container(
          decoration: BoxDecoration(
            color: theme.colorScheme.surface,
            borderRadius: BorderRadius.circular(18),
          ),
          child: Column(
            children: [
              if (dayEvents.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 22, horizontal: 16),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(CupertinoIcons.calendar, size: 18, color: theme.colorScheme.onSurfaceVariant),
                      const SizedBox(width: 8),
                      Flexible(
                        child: Text(
                          'مفيش مواعيد اليوم ده',
                          style: TextStyle(fontSize: 12.5, color: theme.colorScheme.onSurfaceVariant),
                        ),
                      ),
                    ],
                  ),
                )
              else
                for (int i = 0; i < dayEvents.length; i++) ...[
                  if (i > 0) Divider(height: 1, indent: 46, color: theme.colorScheme.outlineVariant),
                  AgendaEventTile(
                    event: dayEvents[i],
                    currency: currency,
                    onToggle: () => onToggleComplete(dayEvents[i]),
                    onTap: onEditTime == null || dayEvents[i].isFixed
                        ? null
                        : () => onEditTime!(dayEvents[i]),
                  ),
                ],
            ],
          ),
        ),
        const SizedBox(height: 12),
        CupertinoButton(
          color: const Color(0xFF007AFF),
          borderRadius: BorderRadius.circular(14),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
          onPressed: onAddEvent,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(CupertinoIcons.add_circled_solid, color: Colors.white, size: 18),
              const SizedBox(width: 8),
              Flexible(
                child: Text(
                  'ضيف ميعاد في ${agendaDayMonthLabel(selectedDay)}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: Colors.white, fontFamily: 'Cairo', fontWeight: FontWeight.w600, fontSize: 13),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _DayCell extends StatelessWidget {
  final DateTime date;
  final List<FekraEvent> events;
  final bool isToday;
  final bool isSelected;
  final bool isDark;
  final VoidCallback onTap;

  const _DayCell({
    Key? key,
    required this.date,
    required this.events,
    required this.isToday,
    required this.isSelected,
    required this.isDark,
    required this.onTap,
  }) : super(key: key);

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final dots = events.take(3).toList();
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Container(
        height: 56,
        margin: const EdgeInsets.all(1.5),
        decoration: BoxDecoration(
          color: isSelected
              ? const Color(0xFF007AFF).withValues(alpha: isDark ? 0.18 : 0.08)
              : Colors.transparent,
          borderRadius: BorderRadius.circular(10),
          border: isSelected ? Border.all(color: const Color(0xFF007AFF).withValues(alpha: 0.35)) : null,
        ),
        child: Column(
          children: [
            const SizedBox(height: 5),
            Container(
              width: 23,
              height: 23,
              alignment: Alignment.center,
              decoration: isToday
                  ? const BoxDecoration(color: Color(0xFF007AFF), shape: BoxShape.circle)
                  : null,
              child: Text(
                '${date.day}',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: isToday ? FontWeight.w700 : FontWeight.w500,
                  color: isToday ? Colors.white : theme.colorScheme.onSurface,
                ),
              ),
            ),
            const SizedBox(height: 3),
            SizedBox(
              height: 7,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  for (final e in dots)
                    Container(
                      width: 5,
                      height: 5,
                      margin: const EdgeInsets.symmetric(horizontal: 1),
                      decoration: BoxDecoration(
                        color: agendaEventColor(e.type).withValues(alpha: e.isCompleted ? 0.35 : 1),
                        shape: BoxShape.circle,
                      ),
                    ),
                  // "+2": علامة الزائد مش موجودة في خط التطبيق، فبتطلع مربع
                  // فاضي على الموبايل. بنرسمها أيقونة بدلها.
                  // الشارة (+N) بعرض الخلية: على 320dp الأيقونة والرقم بيزيدوا
                  // عن العرض بـ0.4px، فمن غير الـpadding بتقعد جوّه.
                  if (events.length > 3)
                    Padding(
                      padding: EdgeInsets.zero,
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.add,
                              size: 7,
                              color: theme.colorScheme.onSurfaceVariant),
                          Text(
                            '${events.length - 3}',
                            style: TextStyle(
                                fontSize: 8,
                                color: theme.colorScheme.onSurfaceVariant,
                                height: 1),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ArrowButton extends StatelessWidget {
  final IconData icon;
  final VoidCallback onTap;

  const _ArrowButton({Key? key, required this.icon, required this.onTap}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return CupertinoButton(
      padding: const EdgeInsets.all(6),
      minSize: 0,
      onPressed: onTap,
      child: Icon(icon, size: 17, color: theme.colorScheme.onSurfaceVariant),
    );
  }
}
