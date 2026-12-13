import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import '../../../models/fekra_models.dart';
import '../agenda_common.dart';
import '../work_hours.dart';

/// تايم لاين: نفس المواعيد كبارات على محور أيام.
/// المحور بيتسحب أفقيًا (عمود لكل يوم بعرض مقروء) عشان الوقت يفضل جوه البار
/// والأسماء ما تتقصّش، وبيعرض الأسبوع بداية من النهاردة.
class TimelineAgendaView extends StatelessWidget {
  final List<FekraEvent> events;

  /// بروفايل المستخدم: منه بنعرف أيام وساعات الشغل اللي تترسم كبلوك خلفية.
  final UserProfile profile;
  final DateTime windowStart;
  final int days;
  final DateTime now;
  final ValueChanged<int> onShiftDays;
  final ValueChanged<FekraEvent> onToggleComplete;
  final ValueChanged<FekraEvent>? onEditTime;

  const TimelineAgendaView({
    Key? key,
    required this.events,
    required this.profile,
    required this.windowStart,
    required this.days,
    required this.now,
    required this.onShiftDays,
    required this.onToggleComplete,
    this.onEditTime,
  }) : super(key: key);

  static const double _labelWidth = 96;
  static const double _dayWidth = 76;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final start = agendaDayOf(windowStart);
    final visible = agendaEventsInWindow(events, start, days);
    final today = agendaDayOf(now);
    final todayIndex = today.difference(start).inDays;
    final nowFraction = (agendaMinutesOfDay(now) / 1440).clamp(0.0, 1.0);
    final chartWidth = days * _dayWidth;
    final hasWorkHours =
        List.generate(days, (i) => hasWorkHoursOn(start.add(Duration(days: i)), profile)).contains(true);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 2),
          child: Row(
            children: [
              CupertinoButton(
                padding: const EdgeInsets.all(6),
                minSize: 0,
                onPressed: () => onShiftDays(-days),
                child: Icon(CupertinoIcons.chevron_right, size: 17, color: theme.colorScheme.onSurfaceVariant),
              ),
              Expanded(
                child: Text(
                  agendaRangeLabel(start, days),
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontFamily: 'Cairo',
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: theme.colorScheme.onSurface,
                  ),
                ),
              ),
              CupertinoButton(
                padding: const EdgeInsets.all(6),
                minSize: 0,
                onPressed: () => onShiftDays(days),
                child: Icon(CupertinoIcons.chevron_left, size: 17, color: theme.colorScheme.onSurfaceVariant),
              ),
            ],
          ),
        ),
        if (visible.isEmpty && !hasWorkHours)
          Expanded(
            child: Center(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(CupertinoIcons.chart_bar, size: 34, color: theme.colorScheme.onSurfaceVariant.withValues(alpha: 0.5)),
                    const SizedBox(height: 10),
                    Text(
                      'مفيش مواعيد في الفترة دي',
                      style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: theme.colorScheme.onSurface),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'أي ميعاد أو مهمة بتضيفها من القائمة أو الكالندر بتظهر هنا على طول',
                      textAlign: TextAlign.center,
                      style: TextStyle(fontSize: 11.5, color: theme.colorScheme.onSurfaceVariant),
                    ),
                  ],
                ),
              ),
            ),
          )
        else
          Expanded(
            child: SingleChildScrollView(
              physics: const BouncingScrollPhysics(),
              padding: const EdgeInsets.only(bottom: 100),
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                physics: const BouncingScrollPhysics(),
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: SizedBox(
                  width: _labelWidth + chartWidth,
                  child: Stack(
                    children: [
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _DayHeaderRow(
                            start: start,
                            days: days,
                            today: today,
                            dayWidth: _dayWidth,
                            labelWidth: _labelWidth,
                            theme: theme,
                          ),
                          WorkHoursBandRow(
                            profile: profile,
                            windowStart: start,
                            days: days,
                            dayWidth: _dayWidth,
                            labelWidth: _labelWidth,
                            chartWidth: chartWidth,
                            theme: theme,
                          ),
                          for (final event in visible)
                            _TimelineRow(
                              event: event,
                              windowStart: start,
                              days: days,
                              dayWidth: _dayWidth,
                              chartWidth: chartWidth,
                              labelWidth: _labelWidth,
                              now: now,
                              onTap: () => onToggleComplete(event),
                              onEdit: onEditTime == null || event.isFixed
                                  ? null
                                  : () => onEditTime!(event),
                            ),
                        ],
                      ),
                      if (todayIndex >= 0 && todayIndex < days)
                        PositionedDirectional(
                          start: _labelWidth + (todayIndex + nowFraction) * _dayWidth,
                          top: 0,
                          bottom: 0,
                          child: IgnorePointer(
                            child: Container(
                              width: 1.4,
                              color: const Color(0xFF007AFF).withValues(alpha: 0.55),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

class _DayHeaderRow extends StatelessWidget {
  final DateTime start;
  final int days;
  final DateTime today;
  final double dayWidth;
  final double labelWidth;
  final ThemeData theme;

  const _DayHeaderRow({
    Key? key,
    required this.start,
    required this.days,
    required this.today,
    required this.dayWidth,
    required this.labelWidth,
    required this.theme,
  }) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        SizedBox(
          width: labelWidth,
          child: Padding(
            padding: const EdgeInsetsDirectional.only(end: 8),
            child: Text(
              'الأسبوع',
              style: TextStyle(fontSize: 10, fontWeight: FontWeight.w600, color: theme.colorScheme.onSurfaceVariant),
            ),
          ),
        ),
        for (int i = 0; i < days; i++)
          Builder(
            builder: (context) {
              final d = start.add(Duration(days: i));
              final isToday = agendaSameDay(d, today);
              return SizedBox(
                width: dayWidth,
                child: Column(
                  children: [
                    Text(
                      agendaShortWeekday(d),
                      style: TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w600,
                        color: isToday ? const Color(0xFF007AFF) : theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Container(
                      width: 21,
                      height: 21,
                      alignment: Alignment.center,
                      decoration: isToday ? const BoxDecoration(color: Color(0xFF007AFF), shape: BoxShape.circle) : null,
                      child: Text(
                        '${d.day}',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: isToday ? FontWeight.w700 : FontWeight.w500,
                          color: isToday ? Colors.white : theme.colorScheme.onSurface,
                        ),
                      ),
                    ),
                    const SizedBox(height: 6),
                  ],
                ),
              );
            },
          ),
      ],
    );
  }
}

class _TimelineRow extends StatelessWidget {
  final FekraEvent event;
  final DateTime windowStart;
  final int days;
  final double dayWidth;
  final double chartWidth;
  final double labelWidth;
  final DateTime now;
  final VoidCallback onTap;
  final VoidCallback? onEdit;

  const _TimelineRow({
    Key? key,
    required this.event,
    required this.windowStart,
    required this.days,
    required this.dayWidth,
    required this.chartWidth,
    required this.labelWidth,
    required this.now,
    required this.onTap,
    this.onEdit,
  }) : super(key: key);

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final color = switch (event.source) {
      EventSource.workHours => const Color(0xFF5856D6),
      EventSource.prayer => const Color(0xFF10B981),
      EventSource.meal => const Color(0xFFF59E0B),
      EventSource.user => agendaEventColor(event.type),
    };
    final todayIndex = agendaDayOf(now).difference(windowStart).inDays;

    // البار بياخد اليوم/الأيام اللي الميعاد فيها (زي تايم لاين نوتيون)، مش الساعات.
    final startDay = agendaDayOf(event.startTime).difference(windowStart).inDays.clamp(0, days - 1).toDouble();
    final endDay = agendaDayOf(event.endTime).difference(windowStart).inDays.clamp(startDay.toInt(), days - 1).toDouble();
    final left = startDay * dayWidth + 2;
    final width = ((endDay - startDay + 1) * dayWidth - 4).clamp(10.0, chartWidth - left);
    final showTitle = width > 96;

    return SizedBox(
      height: 46,
      child: Row(
        children: [
          SizedBox(
            width: labelWidth,
            child: InkWell(
              onTap: onEdit,
              child: Padding(
              padding: const EdgeInsetsDirectional.only(end: 8),
              child: Text(
                event.title,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.start,
                style: TextStyle(
                  fontFamily: 'Cairo',
                  fontSize: 11.5,
                  fontWeight: FontWeight.w600,
                  height: 1.2,
                  color: theme.colorScheme.onSurface,
                  decoration: event.isCompleted ? TextDecoration.lineThrough : null,
                ),
              ),
            ),
            ),
          ),
          SizedBox(
            width: chartWidth,
            height: 46,
            child: Stack(
              clipBehavior: Clip.hardEdge,
              children: [
                Positioned.fill(
                  child: Row(
                    children: List.generate(
                      days,
                      (i) => Container(
                        width: dayWidth,
                        decoration: BoxDecoration(
                          color: i == todayIndex ? const Color(0xFF007AFF).withValues(alpha: 0.04) : null,
                          border: BorderDirectional(
                            start: BorderSide(color: theme.colorScheme.outlineVariant, width: 0.8),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                PositionedDirectional(
                  start: left,
                  width: width,
                  top: 9,
                  child: GestureDetector(
                    onTap: onTap,
                    onLongPress: onEdit,
                    child: Container(
                      height: 28,
                      padding: const EdgeInsets.symmetric(horizontal: 5),
                      decoration: BoxDecoration(
                        color: color.withValues(alpha: event.isCompleted ? 0.35 : 0.92),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Row(
                        children: [
                          if (event.isCompleted) ...[
                            const Icon(CupertinoIcons.checkmark_alt, size: 10, color: Colors.white),
                            const SizedBox(width: 2),
                          ],
                          // البار ممكن يبقى يوم واحد بالعرض، فبنصغّر الوقت
                          // بدل ما يتقطع من أول رقم.
                          FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(
                              agendaTimeText(event.startTime),
                              maxLines: 1,
                              softWrap: false,
                              style: const TextStyle(
                                fontFamily: 'Cairo',
                                fontSize: 9.5,
                                fontWeight: FontWeight.w700,
                                color: Colors.white,
                                height: 1.1,
                              ),
                            ),
                          ),
                          if (showTitle) ...[
                            const SizedBox(width: 4),
                            Expanded(
                              child: Text(
                                event.title,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontFamily: 'Cairo',
                                  fontSize: 9.5,
                                  fontWeight: FontWeight.w600,
                                  color: Colors.white,
                                  height: 1.1,
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
