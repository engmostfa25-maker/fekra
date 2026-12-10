import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import '../../../models/fekra_models.dart';
import '../agenda_common.dart';

/// صف ميعاد مختصر، بنفس شكل صفوف الأجندة الحالية.
class AgendaEventTile extends StatelessWidget {
  final FekraEvent event;
  final String currency;
  final VoidCallback onToggle;
  final VoidCallback? onTap;

  const AgendaEventTile({
    Key? key,
    required this.event,
    required this.currency,
    required this.onToggle,
    this.onTap,
  }) : super(key: key);

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    // الثابت ليه لونه الخاص، عشان مايتلخبطش مع مواعيد المستخدم.
    final color = switch (event.source) {
      EventSource.workHours => const Color(0xFF5856D6),
      EventSource.prayer => const Color(0xFF10B981),
      EventSource.meal => const Color(0xFFF59E0B),
      EventSource.user => agendaEventColor(event.type),
    };
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        child: Row(
          children: [
            if (event.isFixed)
              Icon(
                event.source == EventSource.prayer
                    ? CupertinoIcons.time_solid
                    : CupertinoIcons.briefcase,
                color: color,
                size: 20,
              )
            else
            CupertinoButton(
              padding: EdgeInsets.zero,
              minSize: 0,
              onPressed: onToggle,
              child: Icon(
                event.isCompleted ? CupertinoIcons.checkmark_circle_fill : CupertinoIcons.circle,
                color: event.isCompleted ? color : const Color(0xFFC7C7CC),
                size: 22,
              ),
            ),
            const SizedBox(width: 8),
            Container(
              width: 4,
              height: 34,
              decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(3)),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    event.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: theme.colorScheme.onSurface,
                      decoration: event.isCompleted ? TextDecoration.lineThrough : null,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    agendaTimeRange(event),
                    style: TextStyle(fontSize: 11.5, color: theme.colorScheme.onSurfaceVariant),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 6),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                agendaEntryLabel(event),
                style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w700, color: color),
              ),
            ),
            if (event.linkedAmount != null) ...[
              const SizedBox(width: 6),
              Text(
                '${event.linkedAmount!.toStringAsFixed(0)} $currency',
                style: const TextStyle(fontSize: 11, color: Color(0xFFFF3B30), fontWeight: FontWeight.w700),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
