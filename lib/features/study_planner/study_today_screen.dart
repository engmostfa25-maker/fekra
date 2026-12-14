import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../models/fekra_models.dart';
import '../../providers/fekra_provider.dart';
import 'exam_models.dart';
import 'study_planner_sheet.dart';

/// مذاكرة النهاردة: جلسات النهاردة من المواعيد، والعد التنازلي للامتحانات.
///
/// كل حاجة من داتا المستخدم الموجودة (المواعيد والامتحانات اللي سجلها)، فمفيش
/// أي استدعاء موديل ولا سيرفر: صفر سنت.
class StudyTodayScreen extends ConsumerWidget {
  const StudyTodayScreen({super.key, this.clock});

  final DateTime Function()? clock;

  DateTime get _now => (clock ?? DateTime.now)();

  /// جلسات المذاكرة بتتكتب من خطة المذاكرة بعنوان «مذاكرة <المادة>» (ومكتوب
  /// في قاعدة البيانات بـcategory = study_session)، وبنعتمد على العنوان هنا
  /// عشان الشاشة تشتغل من الحالة نفسها من غير استعلام زيادة.
  static bool _isStudy(FekraEvent event) => event.title.contains('مذاكرة');

  static String _time(DateTime at) {
    final h = at.hour % 12 == 0 ? 12 : at.hour % 12;
    final suffix = at.hour < 12 ? 'ص' : 'م';
    return '$h:${at.minute.toString().padLeft(2, '0')} $suffix';
  }

  void _addExam(BuildContext context, WidgetRef ref) {
    final subject = TextEditingController();
    var date = DateTime(_now.year, _now.month, _now.day + 7);
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (sheetContext) {
        return StatefulBuilder(builder: (sheetContext, setSheetState) {
          return Padding(
            padding: EdgeInsets.only(
              left: 20,
              right: 20,
              bottom: MediaQuery.of(sheetContext).viewInsets.bottom + 20,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Align(
                  alignment: Alignment.centerRight,
                  child: Text('امتحان جديد',
                      style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                ),
                const SizedBox(height: 16),
                TextField(
                  controller: subject,
                  decoration: const InputDecoration(labelText: 'المادة'),
                ),
                const SizedBox(height: 12),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.event),
                  title: const Text('يوم الامتحان'),
                  trailing: Text('${date.year}-${date.month}-${date.day}'),
                  onTap: () async {
                    final picked = await showDatePicker(
                      context: sheetContext,
                      initialDate: date,
                      firstDate: DateTime(_now.year - 1),
                      lastDate: DateTime(_now.year + 3),
                    );
                    if (picked != null) setSheetState(() => date = picked);
                  },
                ),
                const SizedBox(height: 12),
                FilledButton(
                  onPressed: () {
                    final name = subject.text.trim();
                    if (name.isEmpty) return;
                    Navigator.of(sheetContext).pop();
                    final exams = [
                      ...ref.read(fekraProvider).exams,
                      ExamEntry(
                        id: 'exam-${DateTime.now().microsecondsSinceEpoch}',
                        subject: name,
                        date: date,
                      ),
                    ];
                    ref.read(fekraProvider.notifier).setExams(exams);
                  },
                  child: const Text('احفظ'),
                ),
              ],
            ),
          );
        });
      },
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final state = ref.watch(fekraProvider);
    final now = _now;
    final today = DateTime(now.year, now.month, now.day);

    final sessions = state.events.where(_isStudy).where((e) {
      final start = e.startTime;
      return start.year == today.year && start.month == today.month && start.day == today.day;
    }).toList()
      ..sort((a, b) => a.startTime.compareTo(b.startTime));

    final exams = state.exams
        .where((e) => e.daysLeft(now) >= 0)
        .toList()
      ..sort((a, b) => a.date.compareTo(b.date));

    final done = sessions.where((s) => s.isCompleted).length;

    Widget card({required Widget child}) => Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: theme.colorScheme.surface,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: theme.colorScheme.outlineVariant),
          ),
          child: child,
        );

    return Scaffold(
      appBar: AppBar(
        title: const Text('مذاكرة النهاردة'),
        actions: [
          IconButton(
            tooltip: 'امتحان جديد',
            onPressed: () => _addExam(context, ref),
            icon: const Icon(Icons.add),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
        children: [
          card(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    const Expanded(
                      child: Text('جلسات النهاردة',
                          style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                    ),
                    Text('$done من ${sessions.length}',
                        style: TextStyle(
                            fontSize: 13, color: theme.colorScheme.onSurfaceVariant)),
                  ],
                ),
                const SizedBox(height: 12),
                ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: LinearProgressIndicator(
                    value: sessions.isEmpty ? 0 : done / sessions.length,
                    minHeight: 8,
                    backgroundColor: theme.colorScheme.surfaceContainerHighest,
                  ),
                ),
                if (sessions.isEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 12),
                    child: Text(
                      'مفيش جلسات مذاكرة النهاردة. اعمل خطة من زر «خطة مذاكرة» وهيتملا بيها المواعيد.',
                      style: TextStyle(color: theme.colorScheme.onSurfaceVariant, height: 1.5),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          for (final session in sessions)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: card(
                child: Row(
                  children: [
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(_time(session.startTime),
                            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                        Text(_time(session.endTime),
                            style: TextStyle(
                                fontSize: 11, color: theme.colorScheme.onSurfaceVariant)),
                      ],
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      // العنوان اللي خطة المذاكرة بتكتبه بيبدأ بإيموجي؛ بنشيله
                      // من العرض عشان يبقى نص نضيف.
                      child: Text(
                          session.title.replaceFirst(RegExp(r'^[^\u0621-\u064Aa-zA-Z0-9]+'), ''),
                          style: const TextStyle(fontWeight: FontWeight.w600)),
                    ),
                    // علامة اختيار + كلمة بتقول الفعل، عشان مايتلخبطش مع علامة
                    // «خلصت» اللي على الجلسة اللي خلصت فعلًا.
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          session.isCompleted ? 'خلصت' : 'علّمها خلصت',
                          style: TextStyle(
                            fontSize: 12,
                            color: session.isCompleted
                                ? theme.colorScheme.primary
                                : theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                        Checkbox(
                          value: session.isCompleted,
                          onChanged: (_) => ref
                              .read(fekraProvider.notifier)
                              .toggleEventCompleted(session.id),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          const SizedBox(height: 4),
          Row(
            children: [
              const Expanded(
                child: Text('الامتحانات',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
              ),
              TextButton.icon(
                onPressed: () => _addExam(context, ref),
                icon: const Icon(Icons.add, size: 18),
                label: const Text('ضيف'),
              ),
            ],
          ),
          const SizedBox(height: 4),
          if (exams.isEmpty)
            Text('مفيش امتحانات مسجلة. ضيف امتحان وتشوف باقي كام يوم كل ما تفتح الشاشة.',
                style: TextStyle(color: theme.colorScheme.onSurfaceVariant, height: 1.5))
          else
            for (final exam in exams)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: card(
                  child: Row(
                    children: [
                      Container(
                        width: 64,
                        padding: const EdgeInsets.symmetric(vertical: 8),
                        decoration: BoxDecoration(
                          color: theme.colorScheme.primary.withValues(alpha: 0.1),
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: Column(
                          children: [
                            Text('${exam.daysLeft(now)}',
                                style: TextStyle(
                                    fontSize: 22,
                                    fontWeight: FontWeight.bold,
                                    color: theme.colorScheme.primary)),
                            Text(exam.daysLeft(now) == 0 ? 'النهاردة' : 'يوم',
                                style: TextStyle(
                                    fontSize: 10, color: theme.colorScheme.primary)),
                          ],
                        ),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(exam.subject,
                                style: const TextStyle(fontWeight: FontWeight.bold)),
                            const SizedBox(height: 2),
                            Text(DateFormat('d MMMM yyyy', 'ar').format(exam.date),
                                style: TextStyle(
                                    fontSize: 12, color: theme.colorScheme.onSurfaceVariant)),
                          ],
                        ),
                      ),
                      IconButton(
                        tooltip: 'مسح',
                        onPressed: () => ref
                            .read(fekraProvider.notifier)
                            .setExams(state.exams.where((e) => e.id != exam.id).toList()),
                        icon: const Icon(Icons.delete_outline, size: 20),
                      ),
                    ],
                  ),
                ),
              ),
          const SizedBox(height: 8),
          OutlinedButton.icon(
            onPressed: () => StudyPlannerSheet.show(context),
            icon: const Icon(Icons.event_note),
            label: const Text('خطة مذاكرة'),
          ),
        ],
      ),
    );
  }
}
