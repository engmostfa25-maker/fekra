import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import '../../../models/fekra_models.dart';
import '../agenda_common.dart';

/// كانبان: نفس المواعيد والمهام ككروت في أعمدة حسب حالتها.
class KanbanBoardView extends StatelessWidget {
  final List<FekraEvent> events;
  final String currency;
  final DateTime now;
  final void Function(FekraEvent event, AgendaBucket bucket) onMoveTo;
  final ValueChanged<FekraEvent> onToggleComplete;
  final ValueChanged<FekraEvent>? onEditTime;

  const KanbanBoardView({
    Key? key,
    required this.events,
    required this.currency,
    required this.now,
    required this.onMoveTo,
    required this.onToggleComplete,
    this.onEditTime,
  }) : super(key: key);

  @override
  Widget build(BuildContext context) {
    final grouped = <AgendaBucket, List<FekraEvent>>{
      for (final b in agendaBucketOrder) b: <FekraEvent>[],
    };
    for (final e in events) {
      grouped[agendaBucketOf(e, now)]!.add(e);
    }
    for (final b in agendaBucketOrder) {
      grouped[b]!.sort((a, c) => a.startTime.compareTo(c.startTime));
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        // عمودين وأكتر باينين مع بعض + لمحة من اللي بعده، مش عمود واحد واخد الشاشة.
        final columnWidth = ((constraints.maxWidth - 32) / 2.15).clamp(140.0, 240.0);
        return ListView(
          scrollDirection: Axis.horizontal,
          physics: const BouncingScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(16, 2, 16, 100),
          children: [
            for (final bucket in agendaBucketOrder)
              _KanbanColumn(
                bucket: bucket,
                events: grouped[bucket]!,
                currency: currency,
                now: now,
                width: columnWidth,
                onMoveTo: onMoveTo,
                onToggleComplete: onToggleComplete,
                onEditTime: onEditTime,
              ),
          ],
        );
      },
    );
  }
}

class _KanbanColumn extends StatelessWidget {
  final AgendaBucket bucket;
  final List<FekraEvent> events;
  final String currency;
  final DateTime now;
  final void Function(FekraEvent event, AgendaBucket bucket) onMoveTo;
  final ValueChanged<FekraEvent> onToggleComplete;
  final ValueChanged<FekraEvent>? onEditTime;
  final double width;

  const _KanbanColumn({
    Key? key,
    required this.bucket,
    required this.events,
    required this.currency,
    required this.now,
    required this.width,
    required this.onMoveTo,
    required this.onToggleComplete,
    this.onEditTime,
  }) : super(key: key);

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final color = agendaBucketColor(bucket);
    return SizedBox(
      width: width,
      child: Padding(
        padding: const EdgeInsetsDirectional.only(end: 10),
        child: DragTarget<FekraEvent>(
          onWillAcceptWithDetails: (details) => agendaBucketOf(details.data, now) != bucket,
          onAcceptWithDetails: (details) => onMoveTo(details.data, bucket),
          builder: (context, candidate, rejected) {
            final hovering = candidate.isNotEmpty;
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(4, 4, 4, 8),
                  child: Row(
                    children: [
                      Container(
                        width: 8,
                        height: 8,
                        decoration: BoxDecoration(color: color, shape: BoxShape.circle),
                      ),
                      const SizedBox(width: 7),
                      Text(
                        agendaBucketLabel(bucket),
                        style: TextStyle(
                          fontFamily: 'Cairo',
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: theme.colorScheme.onSurface,
                        ),
                      ),
                      const SizedBox(width: 6),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                        decoration: BoxDecoration(
                          color: theme.colorScheme.surfaceContainerHighest,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          '${events.length}',
                          style: TextStyle(
                            fontSize: 10.5,
                            fontWeight: FontWeight.w700,
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                Expanded(
                  child: Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: hovering
                          ? color.withValues(alpha: isDark ? 0.16 : 0.08)
                          : (isDark ? const Color(0xFF171A20) : const Color(0xFFF0F2F5)),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                        color: hovering ? color.withValues(alpha: 0.5) : Colors.transparent,
                        width: 1.2,
                      ),
                    ),
                    child: events.isEmpty
                        ? Center(
                            child: Padding(
                              padding: const EdgeInsets.all(12),
                              child: Text(
                                hovering ? 'سيبه هنا' : 'مفيش حاجة',
                                textAlign: TextAlign.center,
                                style: TextStyle(fontSize: 11.5, color: theme.colorScheme.onSurfaceVariant),
                              ),
                            ),
                          )
                        : ListView.builder(
                            padding: EdgeInsets.zero,
                            physics: const BouncingScrollPhysics(),
                            itemCount: events.length,
                            itemBuilder: (context, i) {
                              final event = events[i];
                              return _DraggableCard(
                                event: event,
                                currency: currency,
                                now: now,
                                onTap: () => _openCardSheet(context, event),
                              );
                            },
                          ),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  void _openCardSheet(BuildContext context, FekraEvent event) {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        final theme = Theme.of(ctx);
        return SafeArea(
          child: Container(
            margin: const EdgeInsets.all(10),
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 10),
            decoration: BoxDecoration(
              color: theme.colorScheme.surface,
              borderRadius: BorderRadius.circular(20),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  event.title,
                  style: TextStyle(
                    fontFamily: 'Cairo',
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: theme.colorScheme.onSurface,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  '${agendaRelativeDayLabel(event.startTime, now)} • ${agendaTimeRange(event)}',
                  style: TextStyle(fontSize: 12, color: theme.colorScheme.onSurfaceVariant),
                ),
                const SizedBox(height: 10),
                _SheetAction(
                  icon: event.isCompleted ? CupertinoIcons.arrow_uturn_left : CupertinoIcons.checkmark_circle,
                  label: event.isCompleted ? 'رجّعه مش منجز' : 'علّمه إنه خلص',
                  color: const Color(0xFF34C759),
                  onTap: () {
                    Navigator.pop(ctx);
                    onToggleComplete(event);
                  },
                ),
                if (onEditTime != null && !event.isFixed)
                  _SheetAction(
                    icon: CupertinoIcons.clock,
                    label: 'غيّر الوقت',
                    color: const Color(0xFFF59E0B),
                    onTap: () {
                      Navigator.pop(ctx);
                      onEditTime!(event);
                    },
                  ),
                for (final target in [AgendaBucket.today, AgendaBucket.tomorrow, AgendaBucket.later])
                  _SheetAction(
                    icon: CupertinoIcons.arrow_right_arrow_left,
                    label: 'انقله لـ ${agendaBucketLabel(target)}',
                    color: agendaBucketColor(target),
                    onTap: () {
                      Navigator.pop(ctx);
                      onMoveTo(event, target);
                    },
                  ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _DraggableCard extends StatelessWidget {
  final FekraEvent event;
  final String currency;
  final DateTime now;
  final VoidCallback onTap;

  const _DraggableCard({
    Key? key,
    required this.event,
    required this.currency,
    required this.now,
    required this.onTap,
  }) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return LongPressDraggable<FekraEvent>(
      data: event,
      feedback: Material(
        color: Colors.transparent,
        child: SizedBox(width: 238, child: _card(context, dragging: true)),
      ),
      childWhenDragging: Opacity(opacity: 0.3, child: _card(context)),
      child: GestureDetector(onTap: onTap, child: _card(context)),
    );
  }

  Widget _card(BuildContext context, {bool dragging = false}) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final color = agendaEventColor(event.type);
    final lateDays = agendaDayOf(now).difference(agendaDayOf(event.startTime)).inDays;
    return Container(
      margin: const EdgeInsets.only(bottom: 7),
      padding: const EdgeInsets.fromLTRB(8, 8, 8, 8),
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: theme.colorScheme.outlineVariant),
        boxShadow: dragging
            ? [BoxShadow(color: Colors.black.withValues(alpha: 0.18), blurRadius: 16, offset: const Offset(0, 6))]
            : null,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 6,
                height: 6,
                decoration: BoxDecoration(color: color, shape: BoxShape.circle),
              ),
              const SizedBox(width: 6),
              Flexible(
                child: Text(
                  agendaEntryLabel(event),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 10, fontWeight: FontWeight.w700, color: color),
                ),
              ),
              const Spacer(),
              if (event.linkedAmount != null)
                Flexible(
                  child: Text(
                    '${event.linkedAmount!.toStringAsFixed(0)} $currency',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                        fontSize: 10.5, fontWeight: FontWeight.w700, color: Color(0xFFFF3B30)),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 5),
          Text(
            event.title,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontFamily: 'Cairo',
              fontSize: 13,
              fontWeight: FontWeight.w600,
              height: 1.25,
              color: theme.colorScheme.onSurface,
              decoration: event.isCompleted ? TextDecoration.lineThrough : null,
            ),
          ),
          const SizedBox(height: 6),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.only(top: 1),
                child: Icon(CupertinoIcons.clock,
                    size: 11, color: theme.colorScheme.onSurfaceVariant),
              ),
              const SizedBox(width: 4),
              // اليوم في سطر والنطاق في سطر تحته: النطاق "من … لـ …" أطول من
              // إنه يتقطع في كارت ضيق.
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      agendaRelativeDayLabel(event.startTime, now),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                          fontSize: 10.5,
                          color: theme.colorScheme.onSurfaceVariant),
                    ),
                    Text(
                      agendaTimeRange(event),
                      maxLines: 1,
                      style: TextStyle(
                          fontSize: 10.5,
                          color: theme.colorScheme.onSurfaceVariant),
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (!event.isCompleted && lateDays > 0) ...[
            const SizedBox(height: 6),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
              decoration: BoxDecoration(
                color: const Color(0xFFFF3B30).withValues(alpha: isDark ? 0.22 : 0.1),
                borderRadius: BorderRadius.circular(6),
              ),
              child: Text(
                'متأخر $lateDays يوم',
                style: const TextStyle(fontSize: 9.5, fontWeight: FontWeight.w700, color: Color(0xFFFF3B30)),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _SheetAction extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback onTap;

  const _SheetAction({
    Key? key,
    required this.icon,
    required this.label,
    required this.color,
    required this.onTap,
  }) : super(key: key);

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 11, horizontal: 4),
        child: Row(
          children: [
            Icon(icon, size: 17, color: color),
            const SizedBox(width: 10),
            Text(
              label,
              style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600, color: theme.colorScheme.onSurface),
            ),
          ],
        ),
      ),
    );
  }
}
