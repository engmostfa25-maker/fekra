// وقت الشغل كبلوك خلفية على الأجندة (قائمة + تايم لاين).
//
// البلوك ده مش ميعاد: مش بيتفتح، مش بيتشال، مش بيفكّر، ومش بيدخل في حسبة
// الفجوات الفاضية. هو بس بيورّي المستخدم الساعات اللي هو ظابطها في البروفايل.
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import '../../core/utils/time_format.dart';
import '../../models/fekra_models.dart';
import '../suggestions/gap_finder.dart' show weekdayFromArabicName;

/// ساعات الشغل في يوم واحد.
class WorkHoursWindow {
  final DateTime start;
  final DateTime end;
  const WorkHoursWindow({required this.start, required this.end});

  /// "من 11:00 ص لـ 6:00 م"
  /// بكلمات عربي مش بشرطة: «11:00 ص - 6:00 م» بتتقرأ مقلوبة في سياق RTL
  /// (بتطلع «6:00 م - 11:00 ص»)، وده كان بيخلي وقت الشغل يبان غلط.
  String get rangeLabel => 'من ${fmtHour12(start.hour)} لـ ${_endLabel(end)}';

  static String _endLabel(DateTime end) =>
      (end.hour == 0 && end.minute == 0) ? '12:00 ص' : fmtHour12(end.hour);
}

bool _isWorkDay(DateTime day, UserProfile profile) => profile.workDays
    .map(weekdayFromArabicName)
    .whereType<int>()
    .contains(day.weekday);

/// أطول نافذة شغل معقولة. أي حاجة أطول من كده مش يوم شغل، دي قيمة غلط
/// (مثلاً 12:00 ص - 10:00 م = 22 ساعة) وبنعاملها كأنها مش مظبوطة.
const int kMaxPlausibleWorkHours = 14;

bool _isImplausibleWindow(UserProfile profile) =>
    profile.workEndHour > profile.workStartHour &&
    (profile.workEndHour - profile.workStartHour) > kMaxPlausibleWorkHours;

/// بلوك وقت الشغل لليوم [day]، أو null لو مفيش حاجة تترسم خالص.
///
/// بترجع null في نفس الحالات اللي حاسبة الفجوات بتستبعدها:
/// مفيش أيام شغل مختارة، [day] مش من أيام الشغل، البداية = النهاية (يعني
/// المستخدم ما ظبطهاش)، النهاية قبل البداية، أو النافذة أطول من
/// [kMaxPlausibleWorkHours]. كده البلوك والفجوات متفقين.
WorkHoursWindow? workHoursOn(DateTime day, UserProfile profile) {
  if (!_isWorkDay(day, profile)) return null;
  if (profile.workEndHour <= profile.workStartHour) return null;
  if (_isImplausibleWindow(profile)) return null;
  if (profile.workStartHour < 0 || profile.workEndHour > 24) return null;
  final base = DateTime(day.year, day.month, day.day);
  return WorkHoursWindow(
    start: base.add(Duration(hours: profile.workStartHour)),
    end: base.add(Duration(hours: profile.workEndHour)),
  );
}

bool hasWorkHoursOn(DateTime day, UserProfile profile) =>
    workHoursOn(day, profile) != null;

/// اليوم ده من أيام شغله، بس الساعات المحفوظة مستحيلة (زي 0 - 22)؟
/// ساعتها بنعرض دعوة صغيرة يظبطها بدل ما نرسم بلوك 22 ساعة.
bool workHoursNeedSetup(DateTime day, UserProfile profile) =>
    _isWorkDay(day, profile) && _isImplausibleWindow(profile);

/// ألوان البلوك: بنفسجي/رمادي هادي، مش لون أي نوع ميعاد، عشان يبان خلفية.
class WorkHoursColors {
  final Color fill;
  final Color border;
  final Color ink;
  const WorkHoursColors(this.fill, this.border, this.ink);

  factory WorkHoursColors.of(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark
          ? const WorkHoursColors(
              Color(0xFF232842), Color(0xFF3D4370), Color(0xFFB9C0F5))
          : const WorkHoursColors(
              Color(0xFFEEF0FB), Color(0xFFC9CDF0), Color(0xFF4338CA));
}

/// صف وقت الشغل في القائمة. مش قابل للضغط ولا للحذف.
class WorkHoursTile extends StatelessWidget {
  final WorkHoursWindow window;
  const WorkHoursTile({Key? key, required this.window}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    final colors = WorkHoursColors.of(context);
    return Container(
      margin: const EdgeInsets.fromLTRB(12, 12, 12, 6),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: colors.fill,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: colors.border),
      ),
      child: Row(
        children: [
          Icon(CupertinoIcons.briefcase_fill, size: 13, color: colors.ink),
          const SizedBox(width: 8),
          Text(
            'وقت الشغل',
            maxLines: 1,
            style: TextStyle(
                fontFamily: 'Cairo',
                fontSize: 12.5,
                fontWeight: FontWeight.w700,
                color: colors.ink),
          ),
          const SizedBox(width: 8),
          Flexible(
            child: Text(
              window.rangeLabel,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w600,
                color: colors.ink.withValues(alpha: 0.85),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// صف "ظبط ساعات شغلك" في القائمة، مكان البلوك لما الساعات المحفوظة مستحيلة.
/// مش بلوك ومش ميعاد: مجرد دعوة يفتحها.
class WorkHoursSetupHint extends StatelessWidget {
  final VoidCallback? onTap;
  const WorkHoursSetupHint({Key? key, this.onTap}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    final colors = WorkHoursColors.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 6),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: onTap,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: colors.fill,
              borderRadius: BorderRadius.circular(12),
              border:
                  Border.all(color: colors.border, style: BorderStyle.solid),
            ),
            child: Row(
              children: [
                Icon(CupertinoIcons.time, size: 13, color: colors.ink),
                const SizedBox(width: 8),
                Text(
                  'ظبط ساعات شغلك',
                  maxLines: 1,
                  style: TextStyle(
                      fontFamily: 'Cairo',
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                      color: colors.ink),
                ),
                const SizedBox(width: 8),
                Flexible(
                  child: Text(
                    'الساعات المحفوظة مش منطقية',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                      color: colors.ink.withValues(alpha: 0.85),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// شريط وقت الشغل في التايم لاين: بلوك لكل مجموعة أيام شغل ورا بعضها،
/// وبيسيب الأيام اللي مش شغل فاضية.
class WorkHoursBandRow extends StatelessWidget {
  final UserProfile profile;
  final DateTime windowStart;
  final int days;
  final double dayWidth;
  final double labelWidth;
  final double chartWidth;
  final ThemeData theme;

  const WorkHoursBandRow({
    Key? key,
    required this.profile,
    required this.windowStart,
    required this.days,
    required this.dayWidth,
    required this.labelWidth,
    required this.chartWidth,
    required this.theme,
  }) : super(key: key);

  static const double _height = 46;

  @override
  Widget build(BuildContext context) {
    final colors = WorkHoursColors.of(context);
    final runs = <List<int>>[];
    int? runStart;
    for (int i = 0; i <= days; i++) {
      final isWork = i < days &&
          hasWorkHoursOn(windowStart.add(Duration(days: i)), profile);
      if (isWork && runStart == null) runStart = i;
      if (!isWork && runStart != null) {
        runs.add([runStart, i]);
        runStart = null;
      }
    }
    if (runs.isEmpty) return const SizedBox.shrink();

    final sample =
        workHoursOn(windowStart.add(Duration(days: runs.first[0])), profile);

    return SizedBox(
      height: _height,
      child: Row(
        children: [
          SizedBox(
            width: labelWidth,
            child: Padding(
              padding: const EdgeInsetsDirectional.only(end: 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    'وقت الشغل',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontFamily: 'Cairo',
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: colors.ink,
                    ),
                  ),
                  if (sample != null)
                    // «من 12:00 م لـ 10:00 م» أطول من العمود، فبنصغّرها بدل
                    // ما آخر رقم يتقطع.
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: AlignmentDirectional.centerStart,
                      child: Text(
                        sample.rangeLabel,
                        maxLines: 1,
                        style: TextStyle(
                            fontSize: 9.5,
                            fontWeight: FontWeight.w500,
                            color: colors.ink.withValues(alpha: 0.8)),
                      ),
                    ),
                ],
              ),
            ),
          ),
          SizedBox(
            width: chartWidth,
            height: _height,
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
                          border: BorderDirectional(
                            start: BorderSide(
                                color: theme.colorScheme.outlineVariant,
                                width: 0.8),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                for (final run in runs)
                  PositionedDirectional(
                    start: run[0] * dayWidth + 2,
                    width: (run[1] - run[0]) * dayWidth - 4,
                    top: 8,
                    height: 30,
                    child: Container(
                      alignment: Alignment.center,
                      padding: const EdgeInsets.symmetric(horizontal: 4),
                      decoration: BoxDecoration(
                        color: colors.fill,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: colors.border),
                      ),
                      child: (run[1] - run[0]) * dayWidth > 110
                          ? FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text(
                                'وقت الشغل: ${sample?.rangeLabel ?? ''}',
                                maxLines: 1,
                                style: TextStyle(
                                  fontFamily: 'Cairo',
                                  fontSize: 9.5,
                                  fontWeight: FontWeight.w700,
                                  color: colors.ink,
                                  height: 1.1,
                                ),
                              ),
                            )
                          : const SizedBox.shrink(),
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
