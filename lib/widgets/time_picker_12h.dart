import 'package:flutter/material.dart';

import '../core/utils/time_format.dart';

/// A 12-hour time entry: hour 1-12, minutes (optional), ص / م.
/// It reports a 24-hour hour and minute, which is how times are stored.
class Time12Field extends StatelessWidget {
  final int hour24;
  final int minute;
  final bool showMinutes;
  final int minuteStep;
  final void Function(int hour24, int minute) onChanged;

  const Time12Field({
    super.key,
    required this.hour24,
    this.minute = 0,
    this.showMinutes = true,
    this.minuteStep = 5,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final isPm = hour24 >= 12;
    final h12 = hour12Of(hour24);
    final minutes = [for (var m = 0; m < 60; m += minuteStep) m];
    final shownMinute = minutes.contains(minute) ? minute : minutes.reduce((a, b) => (a - minute).abs() <= (b - minute).abs() ? a : b);

    return Directionality(
      textDirection: TextDirection.ltr,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          DropdownButton<int>(
            value: h12,
            items: [for (var h = 1; h <= 12; h++) DropdownMenuItem(value: h, child: Text('$h'))],
            onChanged: (v) => onChanged(hour24From(v ?? h12, isPm), showMinutes ? shownMinute : 0),
          ),
          if (showMinutes) ...[
            const Padding(padding: EdgeInsets.symmetric(horizontal: 4), child: Text(':')),
            DropdownButton<int>(
              value: shownMinute,
              items: [
                for (final m in minutes)
                  DropdownMenuItem(value: m, child: Text(m.toString().padLeft(2, '0'))),
              ],
              onChanged: (v) => onChanged(hour24, v ?? shownMinute),
            ),
          ],
          const SizedBox(width: 8),
          DropdownButton<bool>(
            value: isPm,
            items: const [
              DropdownMenuItem(value: false, child: Text('ص')),
              DropdownMenuItem(value: true, child: Text('م')),
            ],
            onChanged: (v) => onChanged(hour24From(h12, v ?? isPm), showMinutes ? shownMinute : 0),
          ),
        ],
      ),
    );
  }
}
