// شيت التكرار: بيخلي ميعاد موجود يتكرر من غير ما يتمسح ويتعمل من جديد.
//
// الاختيار بيرجع كـ Recurrence، واللي بيحفظه الـ provider على الميعاد نفسه.
// مفيش نسخ بتتحفظ: كل الشاشات بتولّد الأيام من القاعدة.
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import 'recurrence.dart';

/// بترجع القاعدة اللي اختارها، أو null لو قفل الشيت من غير اختيار.
/// [Recurrence.none] معناها "وقّف التكرار".
Future<Recurrence?> showRepeatSheet(
  BuildContext context, {
  required Recurrence current,
  required DateTime startsAt,
}) {
  return showModalBottomSheet<Recurrence>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (_) => RepeatSheet(current: current, startsAt: startsAt),
  );
}

class RepeatSheet extends StatelessWidget {
  final Recurrence current;

  /// وقت الميعاد الأصلي: منه بناخد يوم الأسبوع ويوم الشهر.
  final DateTime startsAt;

  const RepeatSheet({super.key, required this.current, required this.startsAt});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final weekly = Recurrence.weekly({startsAt.weekday});
    final monthly = Recurrence.monthly(startsAt.day);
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
              'يتكرر إمتى؟',
              style: TextStyle(
                fontFamily: 'Cairo',
                fontSize: 15,
                fontWeight: FontWeight.w700,
                color: theme.colorScheme.onSurface,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              current.repeats ? 'دلوقتي: ${current.label}' : 'دلوقتي: مش متكرر',
              style: TextStyle(
                  fontSize: 12, color: theme.colorScheme.onSurfaceVariant),
            ),
            const SizedBox(height: 12),
            if (current.repeats) ...[
              _RepeatOption(
                key: const Key('repeat_none'),
                icon: CupertinoIcons.xmark_circle,
                title: 'مش متكرر',
                subtitle: 'يفضل ميعاد في يومه بس',
                color: const Color(0xFF8E8E93),
                onTap: () => Navigator.pop(context, Recurrence.none),
              ),
              const SizedBox(height: 8),
            ],
            _RepeatOption(
              key: const Key('repeat_daily'),
              icon: CupertinoIcons.repeat,
              title: 'كل يوم',
              subtitle: 'نفس الوقت كل يوم',
              color: const Color(0xFF007AFF),
              onTap: () => Navigator.pop(context, Recurrence.daily()),
            ),
            const SizedBox(height: 8),
            _RepeatOption(
              key: const Key('repeat_weekly'),
              icon: CupertinoIcons.calendar,
              title: 'كل أسبوع',
              subtitle: weekly.label,
              color: const Color(0xFF34C759),
              onTap: () => Navigator.pop(context, weekly),
            ),
            const SizedBox(height: 8),
            _RepeatOption(
              key: const Key('repeat_monthly'),
              icon: CupertinoIcons.calendar_today,
              title: 'كل شهر',
              subtitle: monthly.label,
              color: const Color(0xFFF59E0B),
              onTap: () => Navigator.pop(context, monthly),
            ),
          ],
        ),
      ),
    );
  }
}

class _RepeatOption extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final Color color;
  final VoidCallback onTap;

  const _RepeatOption({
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
          color: color.withValues(alpha: 0.10),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: color.withValues(alpha: 0.35)),
        ),
        child: Row(
          children: [
            Icon(icon, size: 20, color: color),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: TextStyle(
                      fontFamily: 'Cairo',
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      color: theme.colorScheme.onSurface,
                    ),
                  ),
                  if (subtitle.isNotEmpty)
                    Text(
                      subtitle,
                      style: TextStyle(
                        fontSize: 11.5,
                        color: theme.colorScheme.onSurfaceVariant,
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
