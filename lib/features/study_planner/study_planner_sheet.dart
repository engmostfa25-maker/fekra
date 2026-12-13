import '../../core/utils/time_format.dart';
import 'package:drift/drift.dart' show Value;
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart' hide TextDirection;
import 'package:uuid/uuid.dart';

import '../../providers/fekra_provider.dart';
import '../../database/app_database.dart';
import '../ai_router/models/parsed_command_models.dart';
import '../ai_router/services/smart_reminder_service.dart';
import 'study_plan.dart';

/// Study planner: exams + daily time -> real study_session events.
class StudyPlannerSheet extends ConsumerStatefulWidget {
  const StudyPlannerSheet({super.key});

  static Future<void> show(BuildContext context) {
    return showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => const StudyPlannerSheet(),
    );
  }

  @override
  ConsumerState<StudyPlannerSheet> createState() => _StudyPlannerSheetState();
}

class _ExamRow {
  final TextEditingController subject = TextEditingController();
  DateTime? date;
}

class _StudyPlannerSheetState extends ConsumerState<StudyPlannerSheet> {
  final List<_ExamRow> _rows = [_ExamRow()];
  int _minutes = 90;
  int _startHour = 17;
  List<PlannedSession>? _plan;
  String? _error;
  bool _saving = false;

  @override
  void dispose() {
    for (final r in _rows) {
      r.subject.dispose();
    }
    super.dispose();
  }

  Future<void> _pickDate(_ExamRow row) async {
    final now = DateTime.now();
    final d = await showDatePicker(
      context: context,
      initialDate: row.date ?? now.add(const Duration(days: 7)),
      firstDate: now.add(const Duration(days: 1)),
      lastDate: now.add(const Duration(days: 365)),
    );
    if (d != null) setState(() {
      row.date = d;
      _plan = null;
    });
  }

  Future<void> _preview() async {
    final exams = <ExamInput>[
      for (final r in _rows)
        if (r.subject.text.trim().isNotEmpty && r.date != null) ExamInput(r.subject.text.trim(), r.date!),
    ];
    if (exams.isEmpty) {
      setState(() => _error = 'اكتب اسم مادة واحدة على الأقل واختار تاريخ الامتحان.');
      return;
    }
    final db = ref.read(appDatabaseProvider);
    final existing = await db.select(db.eventsTable).get();
    final plan = buildStudyPlan(
      exams: exams,
      today: DateTime.now(),
      minutesPerDay: _minutes,
      startHour: _startHour,
      busy: [for (final e in existing) BusySlot(e.startTime, e.endTime)],
    );
    setState(() {
      _plan = plan;
      _error = plan.isEmpty ? 'مفيش أيام كفاية قبل الامتحان. اختار تاريخ بعد بكرة على الأقل.' : null;
    });
  }

  Future<void> _save() async {
    final plan = _plan;
    if (plan == null || plan.isEmpty || _saving) return;
    setState(() => _saving = true);
    final db = ref.read(appDatabaseProvider);
    const uuid = Uuid();
    var saved = 0;
    try {
      for (final s in plan) {
        final sid = uuid.v4();
        await db.into(db.eventsTable).insert(
              EventsTableCompanion.insert(
                id: sid,
                title: '✍️ مذاكرة ${s.subject}',
                category: 'study_session',
                subjectName: Value(s.subject),
                startTime: s.start,
                endTime: s.end,
                reminderMinutesBefore: const Value(30),
                reminderType: const Value('notification'),
              ),
            );
        SmartReminderService.scheduleEventNotifications(ParsedEventItem(
          id: sid,
          title: '✍️ مذاكرة ${s.subject}',
          category: 'study_session',
          subjectName: s.subject,
          startTime: s.start,
          durationMinutes: s.end.difference(s.start).inMinutes,
          reminderType: 'notification',
        ));
        saved++;
      }
      for (final r in _rows) {
        if (r.subject.text.trim().isEmpty || r.date == null) continue;
        final d = r.date!;
        final eid = uuid.v4();
        await db.into(db.eventsTable).insert(
              EventsTableCompanion.insert(
                id: eid,
                title: '📝 امتحان ${r.subject.text.trim()}',
                category: 'appointment',
                subjectName: Value(r.subject.text.trim()),
                startTime: DateTime(d.year, d.month, d.day, 9),
                endTime: DateTime(d.year, d.month, d.day, 11),
                reminderMinutesBefore: const Value(60),
                reminderType: const Value('notification'),
              ),
            );
        SmartReminderService.scheduleEventNotifications(ParsedEventItem(
          id: eid,
          title: '📝 امتحان ${r.subject.text.trim()}',
          category: 'appointment',
          subjectName: r.subject.text.trim(),
          startTime: DateTime(d.year, d.month, d.day, 9),
          durationMinutes: 120,
          reminderType: 'notification',
        ));
      }
      await ref.read(fekraProvider.notifier).refreshFromDb(db);
      if (!mounted) return;
      Navigator.pop(context);
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('اتحفظ $saved جلسة مذاكرة في المواعيد')));
    } catch (e) {
      // Honest failure: report exactly how many made it.
      if (mounted) {
        setState(() {
          _saving = false;
          _error = 'حصل خطأ أثناء الحفظ (اتحفظ $saved من ${plan.length}). حاول تاني.';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final df = DateFormat('EEE d MMM', 'ar');
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Container(
        decoration: BoxDecoration(
          color: theme.scaffoldBackgroundColor,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
        ),
        padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom + 16, left: 18, right: 18, top: 14),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 44,
                  height: 4,
                  decoration: BoxDecoration(color: theme.colorScheme.outlineVariant, borderRadius: BorderRadius.circular(10)),
                ),
              ),
              const SizedBox(height: 14),
              Text('مخطط المذاكرة الذكي',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: theme.colorScheme.onSurface)),
              const SizedBox(height: 4),
              Text('اكتب موادك وتواريخ الامتحانات، وأنا أوزع الجلسات على الأيام وأسجلها في مواعيدك.',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 12.5, color: theme.colorScheme.onSurfaceVariant)),
              const SizedBox(height: 14),
              for (final r in _rows)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: r.subject,
                          onChanged: (_) => setState(() => _plan = null),
                          decoration: InputDecoration(
                            hintText: 'المادة (مثال: فيزياء)',
                            filled: true,
                            fillColor: theme.colorScheme.surface,
                            border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      OutlinedButton(
                        onPressed: () => _pickDate(r),
                        child: Text(r.date == null ? 'تاريخ الامتحان' : df.format(r.date!)),
                      ),
                    ],
                  ),
                ),
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: TextButton.icon(
                  onPressed: () => setState(() => _rows.add(_ExamRow())),
                  icon: const Icon(CupertinoIcons.add_circled, size: 18),
                  label: const Text('ضيف مادة'),
                ),
              ),
              const SizedBox(height: 6),
              Text('وقت المذاكرة في اليوم', style: TextStyle(fontWeight: FontWeight.w700, color: theme.colorScheme.onSurface)),
              const SizedBox(height: 6),
              Wrap(
                spacing: 8,
                children: [
                  for (final m in [60, 90, 120, 180])
                    ChoiceChip(
                      label: Text(m % 60 == 0 ? '${m ~/ 60} ساعة' : '$m دقيقة'),
                      selected: _minutes == m,
                      onSelected: (_) => setState(() {
                        _minutes = m;
                        _plan = null;
                      }),
                    ),
                ],
              ),
              const SizedBox(height: 10),
              Text('أبدأ من الساعة', style: TextStyle(fontWeight: FontWeight.w700, color: theme.colorScheme.onSurface)),
              const SizedBox(height: 6),
              Wrap(
                spacing: 8,
                children: [
                  for (final h in [9, 14, 17, 19])
                    ChoiceChip(
                      label: Text(fmtHour12(h)),
                      selected: _startHour == h,
                      onSelected: (_) => setState(() {
                        _startHour = h;
                        _plan = null;
                      }),
                    ),
                ],
              ),
              if (_error != null) ...[
                const SizedBox(height: 10),
                Text(_error!, style: const TextStyle(color: Color(0xFFEF4444), fontWeight: FontWeight.w600)),
              ],
              if (_plan != null && _plan!.isNotEmpty) ...[
                const SizedBox(height: 14),
                Text('الخطة المقترحة (${_plan!.length} جلسة)',
                    style: TextStyle(fontWeight: FontWeight.w800, color: theme.colorScheme.onSurface)),
                const SizedBox(height: 6),
                ConstrainedBox(
                  constraints: const BoxConstraints(maxHeight: 200),
                  child: ListView(
                    shrinkWrap: true,
                    children: [
                      for (final s in _plan!)
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 3),
                          child: Row(
                            children: [
                              Text(df.format(s.start), style: TextStyle(color: theme.colorScheme.onSurfaceVariant, fontSize: 12.5)),
                              const SizedBox(width: 10),
                              Text('من ${fmtTime12(s.start)} لـ ${fmtTime12(s.end)}',
                                  style: TextStyle(color: theme.colorScheme.onSurfaceVariant, fontSize: 12.5)),
                              const SizedBox(width: 10),
                              Expanded(child: Text(s.subject, style: TextStyle(fontWeight: FontWeight.w700, color: theme.colorScheme.onSurface))),
                            ],
                          ),
                        ),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: 14),
              FilledButton(
                onPressed: _saving ? null : (_plan != null && _plan!.isNotEmpty ? _save : _preview),
                style: FilledButton.styleFrom(
                  backgroundColor: const Color(0xFF4F46E5),
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                ),
                child: Text(
                  _saving ? 'بحفظ...' : (_plan != null && _plan!.isNotEmpty ? 'احفظ الخطة في مواعيدي' : 'اعرض الخطة'),
                  style: const TextStyle(fontWeight: FontWeight.w800, color: Colors.white),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
