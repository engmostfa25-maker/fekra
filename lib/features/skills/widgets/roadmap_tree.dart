import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import '../models/skill_roadmap_models.dart';

/// Roadmap view: a trunk line down the side, week nodes on it, and each step
/// as a branch with its title. Completed steps turn green and tick, the first
/// unfinished step is highlighted as the current one, the rest are muted.
class RoadmapTree extends StatelessWidget {
  final List<SkillStepItem> steps;
  final int weeks;
  final void Function(SkillStepItem step)? onToggle;
  const RoadmapTree({Key? key, required this.steps, required this.weeks, this.onToggle})
      : super(key: key);

  static const _green = Color(0xFF34C759);
  static const _indigo = Color(0xFF5856D6);

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final dark = theme.brightness == Brightness.dark;
    final ordered = [...steps]..sort((a, b) {
        final w = a.weekNumber.compareTo(b.weekNumber);
        return w != 0 ? w : a.stepOrder.compareTo(b.stepOrder);
      });
    if (ordered.isEmpty) {
      return Container(
        padding: const EdgeInsets.symmetric(vertical: 36, horizontal: 20),
        alignment: Alignment.center,
        child: Column(
          children: [
            Icon(CupertinoIcons.map, size: 40, color: theme.colorScheme.onSurfaceVariant),
            const SizedBox(height: 10),
            Text('الخريطة فاضية. اعمل خطة تعلم وهتظهر هنا خطوة بخطوة.',
                textAlign: TextAlign.center,
                style: TextStyle(color: theme.colorScheme.onSurfaceVariant, fontSize: 13.5)),
          ],
        ),
      );
    }
    final current = ordered.indexWhere((s) => !s.isCompleted);
    final weekNums = ordered.map((s) => s.weekNumber).toSet().toList()..sort();
    final rows = <Widget>[];
    Color? prevTrunk;
    for (final w in weekNums) {
      final ws = ordered.where((s) => s.weekNumber == w).toList();
      final done = ws.where((s) => s.isCompleted).length;
      final allDone = done == ws.length;
      final hasCurrent = current >= 0 && ordered[current].weekNumber == w;
      rows.add(_weekRow(theme, dark, w, done, ws.length, allDone, hasCurrent, prevTrunk));
      for (final s in ws) {
        final i = ordered.indexOf(s);
        rows.add(_stepRow(theme, dark, s, isCurrent: i == current, isLast: i == ordered.length - 1));
        prevTrunk = _trunk(theme, s.isCompleted, i == current);
      }
    }
    rows.add(_finishRow(theme, current < 0));
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: rows),
    );
  }

  Color _trunk(ThemeData theme, bool done, bool current) =>
      done ? _green : (current ? _indigo : theme.colorScheme.outlineVariant);

  Widget _weekRow(ThemeData theme, bool dark, int w, int done, int total, bool allDone, bool hasCurrent, Color? above) {
    final color = allDone ? _green : (hasCurrent ? _indigo : theme.colorScheme.outline);
    return SizedBox(
      height: 58,
      child: Row(
        children: [
          SizedBox(
            width: 56,
            child: Stack(
              alignment: Alignment.center,
              children: [
                if (above != null)
                  Positioned(top: 0, height: 29, child: Container(width: 3, color: above)),
                Positioned(
                  top: 29,
                  bottom: 0,
                  child: Container(width: 3, color: _trunk(theme, allDone, hasCurrent)),
                ),
                Container(
                  width: 40,
                  height: 40,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: allDone ? _green : theme.colorScheme.surface,
                    border: Border.all(color: color, width: 3),
                  ),
                  child: allDone
                      ? const Icon(CupertinoIcons.checkmark_alt, color: Colors.white, size: 20)
                      : Text('$w',
                          style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15, color: color)),
                ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text('الأسبوع $w',
                style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                    color: allDone || hasCurrent ? theme.colorScheme.onSurface : theme.colorScheme.onSurfaceVariant)),
          ),
          Text('$done/$total',
              style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: color)),
        ],
      ),
    );
  }

  Widget _stepRow(ThemeData theme, bool dark, SkillStepItem s, {required bool isCurrent, required bool isLast}) {
    final done = s.isCompleted;
    final accent = done ? _green : (isCurrent ? _indigo : theme.colorScheme.outlineVariant);
    final trunk = _trunk(theme, done, isCurrent);
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            width: 56,
            child: Stack(
              children: [
                // trunk segment
                Positioned(
                  right: 26.5,
                  top: 0,
                  bottom: isLast ? null : 0,
                  height: isLast ? 28 : null,
                  child: Container(width: 3, color: trunk),
                ),
                // branch elbow from trunk to the card
                Positioned(
                  right: 26.5,
                  left: 0,
                  top: 26.5,
                  child: Container(height: 3, color: accent),
                ),
                // branch node
                Positioned(
                  left: 4,
                  top: 21,
                  child: Container(
                    width: 14,
                    height: 14,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: done ? _green : (isCurrent ? _indigo : theme.colorScheme.surface),
                      border: Border.all(color: accent, width: 2.5),
                    ),
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: GestureDetector(
              onTap: onToggle == null ? null : () => onToggle!(s),
              behavior: HitTestBehavior.opaque,
              child: Container(
                margin: const EdgeInsets.only(bottom: 10, top: 4),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: done
                      ? _green.withOpacity(dark ? 0.14 : 0.08)
                      : (isCurrent ? _indigo.withOpacity(dark ? 0.2 : 0.08) : theme.colorScheme.surface),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: accent, width: isCurrent ? 2 : 1.2),
                ),
                child: Row(
                  children: [
                    Container(
                      width: 26,
                      height: 26,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: done
                            ? const LinearGradient(colors: [Color(0xFF34C759), Color(0xFF00A86B)])
                            : null,
                        border: done ? null : Border.all(color: isCurrent ? _indigo : theme.colorScheme.outline, width: 2),
                      ),
                      child: done ? const Icon(CupertinoIcons.checkmark_alt, size: 16, color: Colors.white) : null,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          if (isCurrent)
                            const Padding(
                              padding: EdgeInsets.only(bottom: 2),
                              child: Text('الخطوة الجاية',
                                  style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w800, color: _indigo)),
                            ),
                          Text(s.title,
                              style: TextStyle(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w700,
                                decoration: done ? TextDecoration.lineThrough : null,
                                color: done || (!isCurrent)
                                    ? theme.colorScheme.onSurfaceVariant
                                    : theme.colorScheme.onSurface,
                              )),
                          if (isCurrent && s.description.isNotEmpty)
                            Padding(
                              padding: const EdgeInsets.only(top: 3),
                              child: Text(s.description,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(fontSize: 12, color: theme.colorScheme.onSurfaceVariant)),
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _finishRow(ThemeData theme, bool complete) {
    final color = complete ? _green : theme.colorScheme.outline;
    return SizedBox(
      height: 54,
      child: Row(
        children: [
          SizedBox(
            width: 56,
            child: Center(
              child: Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: complete
                      ? const LinearGradient(colors: [Color(0xFF34C759), Color(0xFF00A86B)])
                      : null,
                  border: complete ? null : Border.all(color: color, width: 2.5),
                ),
                child: Icon(CupertinoIcons.flag_fill, size: 18, color: complete ? Colors.white : color),
              ),
            ),
          ),
          const SizedBox(width: 10),
          Text(complete ? 'خلصت الخطة، مبروك! 🎉' : 'الهدف',
              style: TextStyle(fontWeight: FontWeight.w800, fontSize: 14.5, color: color)),
        ],
      ),
    );
  }
}
