// كارت تذكير الوجبة اللي جات: بيظهر جوه التطبيق وقت ما الوجبة تحين، وفيه
// التأجيل (ربع ساعة / نص ساعة / وقت تاني). التأجيل بيحرّك الوجبة نفسها في
// مواعيدي، مش التنبيه بس.
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import '../../models/fekra_models.dart';
import 'meal_times_sheet.dart' show mealClockLabel;

class MealReminderCard extends StatelessWidget {
  final FekraEvent event;
  final VoidCallback onQuarter;
  final VoidCallback onHalf;
  final VoidCallback onPick;

  const MealReminderCard({
    super.key,
    required this.event,
    required this.onQuarter,
    required this.onHalf,
    required this.onPick,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final when =
        mealClockLabel(event.startTime.hour * 60 + event.startTime.minute);

    Widget action(String label, {bool filled = false, VoidCallback? onTap}) {
      return Padding(
        padding: const EdgeInsetsDirectional.only(start: 6),
        child: InkWell(
          borderRadius: BorderRadius.circular(9),
          onTap: onTap,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
            decoration: BoxDecoration(
              color: filled
                  ? const Color(0xFF2563EB).withValues(alpha: 0.12)
                  : Colors.transparent,
              borderRadius: BorderRadius.circular(9),
              border: Border.all(
                  color: filled
                      ? const Color(0xFF2563EB).withValues(alpha: 0.35)
                      : scheme.outlineVariant),
            ),
            child: Text(
              label,
              style: TextStyle(
                  fontFamily: 'Cairo',
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: filled ? const Color(0xFF1D4ED8) : scheme.onSurface),
            ),
          ),
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: scheme.surface,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.08),
            blurRadius: 16,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  color: const Color(0xFF2563EB),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(Icons.restaurant_outlined,
                    size: 18, color: Colors.white),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Text('فكرة',
                            style: TextStyle(
                                fontFamily: 'Cairo',
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                color: scheme.onSurfaceVariant)),
                        const Spacer(),
                        Text('دلوقتي',
                            style: TextStyle(
                                fontFamily: 'Cairo',
                                fontSize: 11.5,
                                color: scheme.onSurfaceVariant)),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(event.title,
                        style: const TextStyle(
                            fontFamily: 'Cairo',
                            fontSize: 15,
                            fontWeight: FontWeight.w800)),
                    const SizedBox(height: 2),
                    Text('ميعاد ${event.title} $when. مش جاهز؟ أجّله',
                        style: TextStyle(
                            fontFamily: 'Cairo',
                            fontSize: 13,
                            height: 1.5,
                            color: scheme.onSurfaceVariant)),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              action('وقت تاني', onTap: onPick),
              action('نص ساعة', onTap: onHalf),
              action('ربع ساعة', filled: true, onTap: onQuarter),
            ],
          ),
        ],
      ),
    );
  }
}
