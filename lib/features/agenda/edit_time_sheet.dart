// شيت تعديل وقت ميعاد: لو الميعاد بيتكرر، المستخدم بيختار يغيّر اليوم ده بس
// ولا كل الأيام. الاختيار بيروح لـ editOccurrence / updateSeries اللي
// موجودين في الـ provider.
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import '../../models/fekra_models.dart';
import '../../widgets/time_picker_12h.dart';
import 'agenda_common.dart';

enum EditTimeScope { thisDay, wholeSeries }

typedef EditTimeResult = ({int hour, int minute, EditTimeScope scope});

Future<EditTimeResult?> showEditTimeSheet(
  BuildContext context, {
  required FekraEvent event,
  required bool repeats,
}) {
  return showModalBottomSheet<EditTimeResult>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (_) => EditTimeSheet(event: event, repeats: repeats),
  );
}

class EditTimeSheet extends StatefulWidget {
  final FekraEvent event;
  final bool repeats;
  const EditTimeSheet({super.key, required this.event, required this.repeats});

  @override
  State<EditTimeSheet> createState() => _EditTimeSheetState();
}

class _EditTimeSheetState extends State<EditTimeSheet> {
  late int _hour = widget.event.startTime.hour;
  late int _minute = widget.event.startTime.minute;

  void _done(EditTimeScope scope) =>
      Navigator.pop(context, (hour: _hour, minute: _minute, scope: scope));

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return SafeArea(
      child: Container(
        margin: const EdgeInsets.all(10),
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
        decoration: BoxDecoration(
          color: theme.colorScheme.surface,
          borderRadius: BorderRadius.circular(20),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'غيّر وقت «${widget.event.title}»',
              style: TextStyle(
                fontFamily: 'Cairo',
                fontSize: 15,
                fontWeight: FontWeight.w700,
                color: theme.colorScheme.onSurface,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              'دلوقتي: ${agendaTimeRange(widget.event)}',
              style: TextStyle(
                  fontSize: 12, color: theme.colorScheme.onSurfaceVariant),
            ),
            const SizedBox(height: 12),
            Time12Field(
              hour24: _hour,
              minute: _minute,
              onChanged: (h, m) => setState(() {
                _hour = h;
                _minute = m;
              }),
            ),
            const SizedBox(height: 14),
            if (widget.repeats) ...[
              _ScopeButton(
                key: const Key('scope_this_day'),
                icon: CupertinoIcons.calendar_today,
                title: 'اليوم ده بس',
                subtitle: 'باقي الأيام تفضل زي ما هي',
                color: const Color(0xFF007AFF),
                onTap: () => _done(EditTimeScope.thisDay),
              ),
              const SizedBox(height: 8),
              _ScopeButton(
                key: const Key('scope_series'),
                icon: CupertinoIcons.repeat,
                title: 'كل الأيام',
                subtitle: 'الوقت الجديد يمشي على كل التكرار',
                color: const Color(0xFFF59E0B),
                onTap: () => _done(EditTimeScope.wholeSeries),
              ),
            ] else
              _ScopeButton(
                key: const Key('scope_single'),
                icon: CupertinoIcons.checkmark_circle,
                title: 'احفظ الوقت',
                subtitle: '',
                color: const Color(0xFF34C759),
                onTap: () => _done(EditTimeScope.thisDay),
              ),
          ],
        ),
      ),
    );
  }
}

class _ScopeButton extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final Color color;
  final VoidCallback onTap;
  const _ScopeButton({
    super.key,
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
        decoration: BoxDecoration(
          color: color.withOpacity(0.10),
          borderRadius: BorderRadius.circular(14),
        ),
        child: Row(
          children: [
            Icon(icon, size: 20, color: color),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title,
                      style: TextStyle(
                          fontFamily: 'Cairo',
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          color: theme.colorScheme.onSurface)),
                  if (subtitle.isNotEmpty)
                    Text(subtitle,
                        style: TextStyle(
                            fontSize: 11.5,
                            color: theme.colorScheme.onSurfaceVariant)),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
