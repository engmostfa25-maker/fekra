import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../features/agenda/agenda_common.dart';
import '../features/agenda/agenda_expander.dart';
import '../features/agenda/edit_time_sheet.dart';
import '../widgets/time_picker_12h.dart';
import '../features/agenda/views/agenda_view_switcher.dart';
import '../features/agenda/views/calendar_month_view.dart';
import '../features/agenda/views/kanban_view.dart';
import '../features/agenda/views/timeline_view.dart';
import '../features/agenda/fixed_agenda_entries.dart';
import '../features/meals/meal_entries.dart';
import '../features/agenda/recurrence.dart';
import '../features/agenda/work_hours.dart';
import '../features/meals/meal_reminder_card.dart';
import '../features/meals/meal_times_sheet.dart';
import '../features/muslim/models/muslim_settings_model.dart';
import '../features/muslim/providers/muslim_provider.dart';
import '../features/muslim/services/prayer_time_service.dart';
import '../features/suggestions/gap_finder.dart';
import '../features/suggestions/gap_suggestion_service.dart';
import '../core/utils/time_format.dart';
import '../models/fekra_models.dart';
import '../providers/fekra_provider.dart';
import '../features/templates/template_models.dart';
import '../features/templates/widgets/templates_row.dart';
import '../features/templates/widgets/save_template_sheet.dart';
import '../widgets/fekra_shell.dart';

class CalendarScreen extends ConsumerStatefulWidget {
  /// الشكل اللي الأجندة تفتح بيه: قائمة، كالندر، كانبان، تايم لاين.
  final AgendaViewMode initialMode;

  /// ساعة قابلة للتثبيت للصور والاختبارات؛ فاضية = ساعة الموبايل.
  final DateTime Function()? clock;

  const CalendarScreen(
      {Key? key,
      this.initialMode = AgendaViewMode.calendar,
      this.clock})
      : super(key: key);

  @override
  ConsumerState<CalendarScreen> createState() => _CalendarScreenState();
}

class _CalendarScreenState extends ConsumerState<CalendarScreen> {
  late AgendaViewMode _mode;
  late DateTime _visibleMonth;
  late DateTime _selectedDay;
  late DateTime _timelineStart;

  /// الوقت اللي الشاشة بتحسب بيه كل حاجة (النهارده، الشهر، «دلوقتي»).
  DateTime get _now => widget.clock?.call() ?? DateTime.now();

  @override
  void initState() {
    super.initState();
    final now = _now;
    // الشكل اللي المستخدم اختاره آخر مرة، وإلا الافتراضي اللي الشاشة جت بيه.
    _mode = agendaModeFromName(ref.read(fekraProvider).settings.agendaViewMode) ??
        widget.initialMode;
    _visibleMonth = DateTime(now.year, now.month, 1);
    _selectedDay = agendaDayOf(now);
    _timelineStart = agendaDayOf(now);
  }

  /// نقل ميعاد من عمود لعمود في الكانبان = تغيير تاريخه (أو حالته لو اتنقل لـ"خلص").
  /// المواعيد الثابتة (شغل/صلاة) مالهاش إكمال.
  void _toggleIfUser(FekraEvent event, FekraNotifier notifier) {
    if (event.isFixed) return;
    notifier.toggleEventCompleted(event.id);
  }

  /// تغيير وقت ميعاد. لو بيتكرر بنسأل: اليوم ده بس ولا كل الأيام.
  Future<void> _editTime(FekraEvent ev) async {
    if (ev.isFixed) return;
    final repeats = parseOccurrenceId(ev.id) != null ||
        ev.id.startsWith('meal-') ||
        ev.isException ||
        ev.isSeries;
    final notifier = ref.read(fekraProvider.notifier);
    final res = await showEditTimeSheet(
      context,
      event: ev,
      repeats: repeats,
      initialRule: notifier.recurrenceFor(ev),
      onSetRepeat: (rule) => notifier.setEventRecurrence(ev.id, rule),
    );
    if (res == null || !mounted) return;
    ref.read(fekraProvider.notifier).changeEventTime(ev,
        hour: res.hour,
        minute: res.minute,
        wholeSeries: res.scope == EditTimeScope.wholeSeries);
  }

  void _moveEventToBucket(FekraEvent event, AgendaBucket bucket) {
    // وقت الشغل والصلوات ثابتة: مش بتتسحب ولا تتعلّم كمكتملة.
    if (event.isFixed) return;
    final notifier = ref.read(fekraProvider.notifier);
    if (bucket == AgendaBucket.done) {
      notifier.setEventCompleted(event.id, !event.isCompleted);
      return;
    }
    final target = agendaTargetDateForBucket(bucket, _now);
    if (target == null) return;
    final start = DateTime(target.year, target.month, target.day,
        event.startTime.hour, event.startTime.minute);
    notifier.rescheduleEvent(event.id, start);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('اتنقل لـ ${agendaBucketLabel(bucket)}'),
        duration: const Duration(seconds: 2),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(fekraProvider);
    final notifier = ref.read(fekraProvider.notifier);
    final muslimSettings = ref.watch(muslimSettingsProvider);
    final todayPrayers = ref.watch(todayPrayersProvider);
    final theme = Theme.of(context);
    final now = _now;
    final hint = agendaViewHints[_mode] ?? '';

    return Scaffold(
      extendBody: true,
      backgroundColor: theme.scaffoldBackgroundColor,
      appBar: AppBar(
        title: const Text('مواعيدي'),
        actions: [
          CupertinoButton(
            padding: const EdgeInsets.symmetric(horizontal: 10),
            onPressed: () {
              // The same free-gap finder the evening suggestion uses, so this
              // button never drops a session on top of work or an appointment.
              final tomorrow = _now.add(const Duration(days: 1));
              final day = DateTime(tomorrow.year, tomorrow.month, tomorrow.day);
              final gap = state.bestGapFor(day);
              if (gap == null) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text(
                        'مفيش فراغ مناسب بكرة. عدّل مواعيدك أو ساعات شغلك وجرب تاني'),
                  ),
                );
                return;
              }
              final session = sessionLengthFor(gap);
              final end = gap.start.add(session);
              notifier.addEvent(
                title: GapSuggestionService.sessionTitleFor(state.profile),
                type: EventType.skill,
                startTime: gap.start,
                endTime: end,
              );
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text(
                    'ضفنا جلسة من ${fmtTime12(gap.start)} لـ ${fmtTime12(end)}',
                  ),
                ),
              );
            },
            child: const Row(
              children: [
                Icon(CupertinoIcons.sparkles,
                    color: Color(0xFFFF9500), size: 18),
                SizedBox(width: 4),
                Text('قناص الفراغات',
                    style: TextStyle(fontSize: 13, fontFamily: 'Cairo')),
              ],
            ),
          ),
        ],
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 680),
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 2, 16, 0),
                child: AgendaViewSwitcher(
                  value: _mode,
                  onChanged: (mode) {
                    setState(() => _mode = mode);
                    // الاختيار بيتحفظ، فالشاشة تفتح تاني على نفس الشكل.
                    ref.read(fekraProvider.notifier).updateSettings(
                          ref
                              .read(fekraProvider)
                              .settings
                              .copyWith(agendaViewMode: mode.name),
                        );
                  },
                ),
              ),
              if (hint.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.fromLTRB(18, 6, 18, 0),
                  child: Text(
                    hint,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                        fontSize: 10.5,
                        color: theme.colorScheme.onSurfaceVariant),
                  ),
                ),
              Expanded(
                  child: _buildModeBody(
                      state, notifier, muslimSettings, todayPrayers, now)),
            ],
          ),
        ),
      ),
      bottomNavigationBar: const FekraBottomNav(currentIndex: 1),
    );
  }

  Widget _buildModeBody(
    FekraState state,
    FekraNotifier notifier,
    MuslimSettings muslimSettings,
    DailyPrayerTimes todayPrayers,
    DateTime now,
  ) {
    switch (_mode) {
      case AgendaViewMode.list:
        return _buildListView(
            state, notifier, muslimSettings, todayPrayers, now);
      case AgendaViewMode.calendar:
        return CalendarMonthView(
          events: [
            // الشهر كله من نفس المصدر: نسخ السلاسل + وقت الشغل + الأكل.
            for (final d in List.generate(
              DateUtils.getDaysInMonth(_visibleMonth.year, _visibleMonth.month),
              (i) => DateTime(_visibleMonth.year, _visibleMonth.month, i + 1),
            ))
              ...state.eventsOn(d),
            // أوقات الصلاة اللي عندنا ليوم النهارده بس؛ لو اليوم المختار
            // يوم تاني مبنعرضش أوقات يوم مختلف على إنها بتاعته.
            if (agendaSameDay(_selectedDay, now))
              ...prayerEntriesFor(
                day: _selectedDay,
                times: todayPrayers,
                muslimSettings: muslimSettings,
              ),
          ],
          currency: state.profile.currency,
          visibleMonth: _visibleMonth,
          selectedDay: _selectedDay,
          now: now,
          onSelectDay: (day) => setState(() => _selectedDay = day),
          onShiftMonth: (month) => setState(() => _visibleMonth = month),
          onToggleComplete: (event) => _toggleIfUser(event, notifier),
          onAddEvent: () =>
              _showAddEventDialog(context, ref, day: _selectedDay),
          onEditTime: _editTime,
        );
      case AgendaViewMode.kanban:
        return KanbanBoardView(
          events: [
            ...state.eventsOn(now),
            ...prayerEntriesFor(
                day: now, times: todayPrayers, muslimSettings: muslimSettings),
          ],
          currency: state.profile.currency,
          now: now,
          onMoveTo: _moveEventToBucket,
          onEditTime: _editTime,
          onToggleComplete: (event) => _toggleIfUser(event, notifier),
        );
      case AgendaViewMode.timeline:
        return TimelineAgendaView(
          events: [
            ...state.eventsBetween(
                _timelineStart, _timelineStart.add(const Duration(days: 6))),
            ...prayerEntriesFor(
                day: now, times: todayPrayers, muslimSettings: muslimSettings),
          ],
          profile: state.profile,
          windowStart: _timelineStart,
          days: 7,
          now: now,
          onShiftDays: (delta) => setState(
              () => _timelineStart = _timelineStart.add(Duration(days: delta))),
          onToggleComplete: (event) => _toggleIfUser(event, notifier),
          onEditTime: _editTime,
        );
    }
  }

  Widget _buildListView(
    FekraState state,
    FekraNotifier notifier,
    MuslimSettings muslimSettings,
    DailyPrayerTimes todayPrayers,
    DateTime now,
  ) {
    final theme = Theme.of(context);
    final workHours = workHoursOn(now, state.profile);

    // وجبة جات في آخر 90 دقيقة ولسه ما اتعلمتش خلصت: بنعرض كارت التأجيل.
    final todayEntries = state.eventsOn(now);
    final dueMeal = dueMealFrom(todayEntries, now);

    final List<_TimelineEntry> timelineEntries = [];
    for (final ev in todayEntries) {
      timelineEntries.add(_TimelineEntry.event(ev));
    }

    if (muslimSettings.isEnabled && muslimSettings.showPrayersOnTimeline) {
      for (final p in todayPrayers.mandatoryPrayers) {
        timelineEntries.add(_TimelineEntry.prayer(p));
      }
    }

    timelineEntries.sort((a, b) => a.time.compareTo(b.time));

    return ListView(
      physics: const BouncingScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 100),
      children: [
        if (dueMeal != null)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: MealReminderCard(
              event: dueMeal,
              onQuarter: () => notifier.postponeMeal(dueMeal!.id, 15),
              onHalf: () => notifier.postponeMeal(dueMeal!.id, 30),
              onPick: () async {
                final meal = dueMeal!;
                final picked = await pickMealMinuteOfDay(
                  context,
                  initialMinuteOfDay:
                      meal.startTime.hour * 60 + meal.startTime.minute,
                  title: 'وقت ${meal.title}',
                );
                if (picked == null) return;
                notifier.rescheduleEvent(
                  meal.id,
                  DateTime(now.year, now.month, now.day, (picked ~/ 60) % 24,
                      picked % 60),
                );
              },
            ),
          ),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            const _LegendChip('عمل رسمي', Color(0xFF5856D6)),
            const _LegendChip('شخصي', Color(0xFF007AFF)),
            const _LegendChip('تطوير مهارة', Color(0xFFFF9500)),
            const _LegendChip('التزام مالي', Color(0xFFFF3B30)),
            if (muslimSettings.isEnabled)
              const _LegendChip(
                  'الصلوات الخمس (فواصل إيمانية)', Color(0xFF10B981)),
          ],
        ),
        const SizedBox(height: 16),
        Container(
          decoration: BoxDecoration(
            color: theme.colorScheme.surface,
            borderRadius: BorderRadius.circular(18),
          ),
          child: Column(
            children: [
              if (workHours != null)
                WorkHoursTile(window: workHours)
              else if (workHoursNeedSetup(now, state.profile))
                WorkHoursSetupHint(
                  onTap: () => GoRouter.of(context).push('/profile'),
                ),
              if (timelineEntries.isEmpty)
                Padding(
                  padding:
                      const EdgeInsets.symmetric(vertical: 36, horizontal: 16),
                  child: Center(
                    child: Column(
                      children: [
                        Icon(
                          CupertinoIcons.calendar_badge_plus,
                          size: 40,
                          color: theme.colorScheme.onSurfaceVariant
                              .withValues(alpha: 0.5),
                        ),
                        const SizedBox(height: 10),
                        Text(
                          'مفيش مواعيد النهاردة',
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                            color: theme.colorScheme.onSurface,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'دوس على زرار "ضيف ميعاد" تحت، أو قولها للمساعد الصوتي',
                          style: TextStyle(
                              fontSize: 12,
                              color: theme.colorScheme.onSurfaceVariant),
                          textAlign: TextAlign.center,
                        ),
                      ],
                    ),
                  ),
                )
              else
                for (int i = 0; i < timelineEntries.length; i++) ...[
                  if (i > 0)
                    Divider(
                        height: 1,
                        indent: 48,
                        color: theme.colorScheme.outlineVariant),
                  if (timelineEntries[i].isPrayer)
                    _buildPrayerAnchorTile(context, timelineEntries[i].prayer!)
                  else
                    _buildEventTile(context, timelineEntries[i].event!,
                        state.profile.currency, notifier),
                ],
            ],
          ),
        ),
        const SizedBox(height: 16),
        CupertinoButton(
          color: const Color(0xFF007AFF),
          borderRadius: BorderRadius.circular(14),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
          onPressed: () => _showAddEventDialog(context, ref),
          child: const Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(CupertinoIcons.add_circled_solid, color: Colors.white),
              SizedBox(width: 8),
              Flexible(
                child: Text(
                  'ضيف ميعاد جديد',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                      color: Colors.white,
                      fontFamily: 'Cairo',
                      fontWeight: FontWeight.w600),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildEventTile(
      BuildContext context, FekraEvent ev, String cur, FekraNotifier notifier) {
    final theme = Theme.of(context);
    final color = _colorFor(ev.type);
    return InkWell(
      onTap: ev.isFixed ? null : () => _editTime(ev),
      child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
      child: Row(
        children: [
          CupertinoButton(
            padding: EdgeInsets.zero,
            minSize: 0,
            onPressed: () => notifier.toggleEventCompleted(ev.id),
            child: Icon(
              ev.isCompleted
                  ? CupertinoIcons.checkmark_circle_fill
                  : CupertinoIcons.circle,
              color: ev.isCompleted ? color : const Color(0xFFC7C7CC),
              size: 24,
            ),
          ),
          const SizedBox(width: 10),
          Container(
            width: 5,
            height: 38,
            decoration: BoxDecoration(
                color: color, borderRadius: BorderRadius.circular(3)),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  ev.title,
                  style: TextStyle(
                    fontWeight: FontWeight.w600,
                    fontSize: 15,
                    color: theme.colorScheme.onSurface,
                    decoration:
                        ev.isCompleted ? TextDecoration.lineThrough : null,
                  ),
                ),
                Text(
                  '${ev.startTime.day}/${ev.startTime.month} • ${agendaTimeRange(ev)}',
                  style: TextStyle(
                      fontSize: 12, color: theme.colorScheme.onSurfaceVariant),
                ),
              ],
            ),
          ),
          if (ev.linkedAmount != null)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: theme.brightness == Brightness.dark
                    ? const Color(0xFF3B1D1D)
                    : const Color(0xFFFFECEB),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(
                '${ev.linkedAmount!.toStringAsFixed(0)} $cur',
                style: const TextStyle(
                    fontSize: 12,
                    color: Color(0xFFFF3B30),
                    fontWeight: FontWeight.w600),
              ),
            ),
        ],
      ),
    ));
  }

  Color _colorFor(EventType type) {
    switch (type) {
      case EventType.work:
        return const Color(0xFF5856D6);
      case EventType.personal:
        return const Color(0xFF007AFF);
      case EventType.skill:
        return const Color(0xFFFF9500);
      case EventType.finance:
        return const Color(0xFFFF3B30);
      case EventType.medical:
        return const Color(0xFF30B0C7);
      case EventType.leisure:
        return const Color(0xFF34C759);
    }
  }

  void _showAddEventDialog(BuildContext context, WidgetRef ref,
      {DateTime? day}) {
    final titleCtrl = TextEditingController();
    final amountCtrl = TextEditingController();
    EventType selectedType = EventType.personal;
    int selectedHour = 19;
    int selectedMinute = 0;
    // التكرار: مرة واحدة (الافتراضي زي ما كان)، أو سلسلة بتتولد لوحدها.
    String repeat = 'once';

    showCupertinoDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setState) {
          final base = day ?? _now;
          final start = DateTime(
              base.year, base.month, base.day, selectedHour, selectedMinute);
          final end = start.add(const Duration(hours: 1));
          final conflict =
              ref.read(fekraProvider.notifier).isDuringWorkHours(start) &&
                  selectedType != EventType.work;
          final muslimSettings = ref.read(muslimSettingsProvider);
          final prayerConflict = PrayerTimeService.checkPrayerConflict(
            startTime: start,
            endTime: end,
            settings: muslimSettings,
          );

          return CupertinoAlertDialog(
            title: const Text('ميعاد جديد'),
            content: Material(
              color: Colors.transparent,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const SizedBox(height: 10),
                  CupertinoTextField(
                      controller: titleCtrl, placeholder: 'اسم الميعاد'),
                  TemplatesRow(
                    kind: TemplateKind.event,
                    onPick: (t) {
                      final v = t.values;
                      amountCtrl.text = templateAmountText(
                          v[EventTemplateValues.linkedAmount]);
                      setState(() {
                        titleCtrl.text =
                            (v[EventTemplateValues.title] as String?) ?? '';
                        selectedType = eventTypeFromName(
                            v[EventTemplateValues.eventType] as String?);
                        selectedHour =
                            (v[EventTemplateValues.hour] as num?)?.toInt() ??
                                selectedHour;
                        selectedMinute =
                            (v[EventTemplateValues.minute] as num?)?.toInt() ??
                                selectedMinute;
                      });
                    },
                  ),
                  const SizedBox(height: 8),
                  CupertinoSlidingSegmentedControl<EventType>(
                    groupValue: selectedType,
                    children: const {
                      EventType.personal:
                          Text('شخصي', style: TextStyle(fontSize: 12)),
                      EventType.skill:
                          Text('مهارة', style: TextStyle(fontSize: 12)),
                      EventType.finance:
                          Text('مالي', style: TextStyle(fontSize: 12)),
                    },
                    onValueChanged: (v) =>
                        setState(() => selectedType = v ?? EventType.personal),
                  ),
                  const SizedBox(height: 8),
                  CupertinoSlidingSegmentedControl<String>(
                    groupValue: repeat,
                    children: const {
                      'once': Text('مرة', style: TextStyle(fontSize: 11)),
                      'daily': Text('كل يوم', style: TextStyle(fontSize: 11)),
                      'weekly': Text('كل أسبوع', style: TextStyle(fontSize: 11)),
                      'monthly': Text('كل شهر', style: TextStyle(fontSize: 11)),
                    },
                    onValueChanged: (v) => setState(() => repeat = v ?? 'once'),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text('الساعة:', style: TextStyle(fontSize: 13)),
                      Time12Field(
                        hour24: selectedHour,
                        minute: selectedMinute,
                        onChanged: (h, m) => setState(() {
                          selectedHour = h;
                          selectedMinute = m;
                        }),
                      ),
                    ],
                  ),
                  if (conflict)
                    Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: const Color(0xFFFFF4E5),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: const Text(
                        'خد بالك: الميعاد ده جوه ساعات شغلك!',
                        style:
                            TextStyle(fontSize: 11, color: Color(0xFFB45309)),
                      ),
                    ),
                  if (prayerConflict != null)
                    Container(
                      margin: const EdgeInsets.only(top: 6),
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: const Color(0xFFE8F5E9),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: const Color(0xFFA5D6A7)),
                      ),
                      child: Row(
                        children: [
                          const Icon(CupertinoIcons.moon_fill,
                              color: Color(0xFF2E7D32), size: 14),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              prayerConflict.message,
                              style: const TextStyle(
                                  fontSize: 11,
                                  color: Color(0xFF1B5E20),
                                  fontWeight: FontWeight.bold),
                            ),
                          ),
                        ],
                      ),
                    ),
                  const SizedBox(height: 8),
                  CupertinoTextField(
                    controller: amountCtrl,
                    keyboardType: TextInputType.number,
                    placeholder: 'مبلغ مرتبط (اختياري)',
                  ),
                  GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () async {
                      final title = titleCtrl.text.trim();
                      final name = await showSaveTemplateSheet(
                        ctx,
                        defaultName: title.isEmpty ? 'ميعاد' : title,
                      );
                      if (name == null) return;
                      final linked = double.tryParse(amountCtrl.text.trim());
                      ref.read(fekraProvider.notifier).saveTemplate(
                            ItemTemplate(
                              id: DateTime.now()
                                  .microsecondsSinceEpoch
                                  .toString(),
                              kind: TemplateKind.event,
                              name: name,
                              values: {
                                EventTemplateValues.title: title,
                                EventTemplateValues.eventType:
                                    selectedType.name,
                                EventTemplateValues.hour: selectedHour,
                                EventTemplateValues.minute: selectedMinute,
                                EventTemplateValues.linkedAmount: linked,
                              },
                              createdAt: DateTime.now(),
                            ),
                          );
                    },
                    child: const Padding(
                      padding: EdgeInsets.only(top: 10),
                      child: Text(
                        'احفظ كقالب',
                        style: TextStyle(
                          fontFamily: 'Cairo',
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: Color(0xFF007AFF),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            actions: [
              CupertinoDialogAction(
                  onPressed: () => Navigator.pop(ctx),
                  child: const Text('إلغاء')),
              CupertinoDialogAction(
                isDefaultAction: true,
                onPressed: () {
                  if (titleCtrl.text.trim().isEmpty) return;
                  final amt = double.tryParse(amountCtrl.text);
                  Recurrence? rec;
                  if (repeat == 'daily') {
                    rec = Recurrence.daily();
                  } else if (repeat == 'weekly') {
                    rec = Recurrence.weekly({start.weekday});
                  } else if (repeat == 'monthly') {
                    rec = Recurrence.monthly(start.day);
                  }
                  ref.read(fekraProvider.notifier).addEvent(
                        title: titleCtrl.text.trim(),
                        type: selectedType,
                        startTime: start,
                        endTime: start.add(const Duration(hours: 1)),
                        linkedAmount: amt,
                        linkedTxType:
                            amt != null ? TransactionType.expense : null,
                        scheduleReminders: true,
                        recurrence: rec,
                      );
                  Navigator.pop(ctx);
                },
                child: const Text('حفظ'),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _buildPrayerAnchorTile(BuildContext context, PrayerItem prayer) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF142921) : const Color(0xFFE8F3EE),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
            color: isDark ? const Color(0xFF1F4436) : const Color(0xFFC6E7D9)),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(7),
            decoration: BoxDecoration(
              color: isDark ? const Color(0xFF1F4436) : const Color(0xFFC6E7D9),
              shape: BoxShape.circle,
            ),
            child: Icon(CupertinoIcons.moon_fill,
                color:
                    isDark ? const Color(0xFF34D399) : const Color(0xFF2E6F56),
                size: 16),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        prayer.arabicName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontFamily: 'Cairo',
                          fontWeight: FontWeight.w800,
                          fontSize: 14,
                          color: isDark
                              ? const Color(0xFF34D399)
                              : const Color(0xFF2E6F56),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Flexible(
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 6, vertical: 1.5),
                        decoration: BoxDecoration(
                          color: isDark
                              ? const Color(0xFF1F4436)
                              : const Color(0xFFC6E7D9),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          'وقت ثابت',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 9.5,
                            fontWeight: FontWeight.bold,
                            color: isDark
                                ? const Color(0xFF6EE7B7)
                                : const Color(0xFF1E513F),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 1),
                Text(
                  'وقفة للصلاة والراحة',
                  style: TextStyle(
                      fontSize: 11,
                      color: isDark
                          ? const Color(0xFFA7F3D0)
                          : const Color(0xFF4A7C6A)),
                ),
              ],
            ),
          ),
          Text(
            prayer.formattedTime,
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.bold,
              color: isDark ? const Color(0xFF34D399) : const Color(0xFF2E6F56),
            ),
          ),
        ],
      ),
    );
  }
}

class _LegendChip extends StatelessWidget {
  final String label;
  final Color color;
  const _LegendChip(this.label, this.color);

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
          color: theme.colorScheme.surface,
          borderRadius: BorderRadius.circular(14)),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          CircleAvatar(radius: 4.5, backgroundColor: color),
          const SizedBox(width: 6),
          Text(label,
              style:
                  TextStyle(fontSize: 12, color: theme.colorScheme.onSurface)),
        ],
      ),
    );
  }
}

class _TimelineEntry {
  final DateTime time;
  final FekraEvent? event;
  final PrayerItem? prayer;

  _TimelineEntry.event(this.event)
      : time = event!.startTime,
        prayer = null;

  _TimelineEntry.prayer(this.prayer)
      : time = prayer!.time,
        event = null;

  bool get isPrayer => prayer != null;
}
