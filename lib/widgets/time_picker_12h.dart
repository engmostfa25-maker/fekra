import 'package:flutter/material.dart';

import '../core/utils/time_format.dart';

/// A 12-hour time entry: hour 1-12, minutes (optional), ص / م.
/// It reports a 24-hour hour and minute, which is how times are stored.
///
/// [requireExplicitPeriod]: لما المستخدم يختار الساعة 12، مفيش حاجة بتتحفظ
/// غير لما يختار ص أو م بنفسه. الساعة 12 مع "ص" معناها 12 بالليل = 0، وكانت
/// بتتحفظ بلمسة واحدة على القايمة من غير ما يقصد.
class Time12Field extends StatefulWidget {
  final int hour24;
  final int minute;
  final bool showMinutes;
  final int minuteStep;
  final bool requireExplicitPeriod;
  final void Function(int hour24, int minute) onChanged;

  const Time12Field({
    super.key,
    required this.hour24,
    this.minute = 0,
    this.showMinutes = true,
    this.minuteStep = 5,
    this.requireExplicitPeriod = false,
    required this.onChanged,
  });

  @override
  State<Time12Field> createState() => _Time12FieldState();
}

class _Time12FieldState extends State<Time12Field> {
  /// ساعة 12 مستنية اختيار ص/م واضح: مفيش حفظ لحد ما يختار.
  int? _pendingHour12;

  @override
  Widget build(BuildContext context) {
    final isPm = widget.hour24 >= 12;
    final h12 = hour12Of(widget.hour24);
    final minutes = [for (var m = 0; m < 60; m += widget.minuteStep) m];
    final shownMinute = minutes.contains(widget.minute)
        ? widget.minute
        : minutes.reduce((a, b) =>
            (a - widget.minute).abs() <= (b - widget.minute).abs() ? a : b);
    final waitingForPeriod = _pendingHour12 != null;

    void report(int hour24, int minute) =>
        widget.onChanged(hour24, widget.showMinutes ? minute : 0);

    return Directionality(
      textDirection: TextDirection.ltr,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          DropdownButton<int>(
            value: _pendingHour12 ?? h12,
            items: [
              for (var h = 1; h <= 12; h++)
                DropdownMenuItem(value: h, child: Text('$h')),
            ],
            onChanged: (v) {
              final h = v ?? h12;
              if (widget.requireExplicitPeriod && h == 12) {
                // 12 لوحدها مش قيمة: لازم ص أو م.
                setState(() => _pendingHour12 = 12);
                return;
              }
              setState(() => _pendingHour12 = null);
              report(hour24From(h, isPm), shownMinute);
            },
          ),
          if (widget.showMinutes) ...[
            const Padding(
                padding: EdgeInsets.symmetric(horizontal: 4), child: Text(':')),
            DropdownButton<int>(
              value: shownMinute,
              items: [
                for (final m in minutes)
                  DropdownMenuItem(
                      value: m, child: Text(m.toString().padLeft(2, '0'))),
              ],
              onChanged: waitingForPeriod
                  ? null
                  : (v) => report(widget.hour24, v ?? shownMinute),
            ),
          ],
          const SizedBox(width: 8),
          Container(
            padding: waitingForPeriod
                ? const EdgeInsets.symmetric(horizontal: 2)
                : EdgeInsets.zero,
            decoration: waitingForPeriod
                ? BoxDecoration(
                    border: Border.all(
                        color: Theme.of(context).colorScheme.primary,
                        width: 1.2),
                    borderRadius: BorderRadius.circular(8),
                  )
                : null,
            child: DropdownButton<bool>(
              value: isPm,
              items: const [
                DropdownMenuItem(value: false, child: Text('ص')),
                DropdownMenuItem(value: true, child: Text('م')),
              ],
              onChanged: (v) {
                final pm = v ?? isPm;
                final h = _pendingHour12 ?? h12;
                setState(() => _pendingHour12 = null);
                report(hour24From(h, pm), shownMinute);
              },
            ),
          ),
        ],
      ),
    );
  }
}
