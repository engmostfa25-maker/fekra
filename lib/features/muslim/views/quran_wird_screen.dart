import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../providers/fekra_provider.dart';
import '../models/quran_wird_model.dart';
import '../services/quran_index.dart';

/// شاشة ورد القرآن: مقدار النهاردة، تقدّم الختمة، وورد كل ابن.
///
/// كل حاجة هنا بتتحسب من نص المصحف المخزّن مع التطبيق: مفيش نداء سيرفر ومفيش
/// موديل، فالتكلفة صفر. التنبيه اليومي بيتظبط من نفس الشاشة.
class QuranWirdScreen extends ConsumerStatefulWidget {
  const QuranWirdScreen({super.key, this.clock});

  /// ساعة قابلة للتثبيت للاختبارات والصور.
  final DateTime Function()? clock;

  @override
  ConsumerState<QuranWirdScreen> createState() => _QuranWirdScreenState();
}

class _QuranWirdScreenState extends ConsumerState<QuranWirdScreen> {
  QuranIndex? _index;
  bool _showReading = false;

  DateTime get _now => (widget.clock ?? DateTime.now)();

  @override
  void initState() {
    super.initState();
    QuranIndex.load().then((index) {
      if (mounted) setState(() => _index = index);
    });
  }

  QuranWird get _wird => ref.watch(fekraProvider).quranWird;

  void _save(QuranWird next) {
    final index = _index;
    String? body;
    if (index != null && next.enabled) {
      final portion = index.portionFor(next);
      if (portion.pageCount > 0) {
        body = portion.pageCount == 1
            ? 'ورد النهاردة صفحة ${portion.from}'
            : 'ورد النهاردة من صفحة ${portion.from} لصفحة ${portion.to}';
      }
    }
    ref.read(fekraProvider.notifier).setQuranWird(next, reminderBody: body);
  }

  void _markDone() {
    final index = _index;
    if (index == null) return;
    final wird = _wird;
    final portion = index.portionFor(wird);
    if (portion.pageCount == 0) return;
    final today = QuranWird.dayKey(_now);
    final doneDays = [today, ...wird.doneDays.where((d) => d != today)];
    _save(wird.copyWith(
      cursorPage: portion.to + 1,
      previousCursorPage: wird.cursorPage,
      doneDays: doneDays.take(60).toList(),
    ));
  }

  void _undo() {
    final wird = _wird;
    final previous = wird.previousCursorPage;
    if (previous == null) return;
    final today = QuranWird.dayKey(_now);
    _save(wird.copyWith(
      cursorPage: previous,
      clearPreviousCursor: true,
      doneDays: wird.doneDays.where((d) => d != today).toList(),
    ));
  }

  void _markKidDone(KidWird kid) {
    final index = _index;
    if (index == null) return;
    final wird = _wird;
    final portion = index.kidPortion(kid);
    if (portion.pageCount == 0) return;
    final today = QuranWird.dayKey(_now);
    final updated = wird.kids.map((k) {
      if (k.kidId != kid.kidId) return k;
      final days = [today, ...k.doneDays.where((d) => d != today)];
      return k.copyWith(cursorPage: portion.to + 1, doneDays: days.take(60).toList());
    }).toList();
    _save(wird.copyWith(kids: updated));
  }

  void _addKidWird() {
    final state = ref.read(fekraProvider);
    final existing = _wird.kids.map((k) => k.kidId).toSet();
    final options = state.kids.where((k) => !existing.contains(k.id)).toList();
    if (options.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('كل الأولاد عندهم ورد. ضيف ابن من دفتر الأولاد الأول.')),
      );
      return;
    }
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (sheetContext) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Padding(
              padding: EdgeInsets.fromLTRB(20, 4, 20, 12),
              child: Align(
                alignment: Alignment.centerRight,
                child: Text('ورد لمين؟', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
              ),
            ),
            for (final kid in options)
              ListTile(
                leading: const Icon(Icons.child_care_outlined),
                title: Text(kid.name),
                onTap: () {
                  Navigator.of(sheetContext).pop();
                  _save(_wird.copyWith(kids: [
                    ..._wird.kids,
                    KidWird(kidId: kid.id, name: kid.name),
                  ]));
                },
              ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
  }

  void _openSetupSheet() {
    final wird = _wird;
    var unit = wird.unit;
    var amount = wird.dailyAmount;
    var days = wird.khatmaDays;
    var reminder = wird.reminderEnabled;
    var hour = wird.reminderHour;
    var minute = wird.reminderMinute;

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (sheetContext) {
        return StatefulBuilder(builder: (sheetContext, setSheetState) {
          Widget chips(List<int> values, int selected, String Function(int) label,
              ValueChanged<int> onPick) {
            return Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final value in values)
                  ChoiceChip(
                    label: Text(label(value)),
                    selected: value == selected,
                    onSelected: (_) => setSheetState(() => onPick(value)),
                  ),
              ],
            );
          }

          return Padding(
            padding: EdgeInsets.only(
              left: 20,
              right: 20,
              bottom: MediaQuery.of(sheetContext).viewInsets.bottom + 20,
            ),
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Align(
                    alignment: Alignment.centerRight,
                    child: Text('ظبط الورد', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                  ),
                  const SizedBox(height: 16),
                  const Text('المقدار', style: TextStyle(fontWeight: FontWeight.w600)),
                  const SizedBox(height: 8),
                  SegmentedButton<String>(
                    segments: const [
                      ButtonSegment(value: QuranWird.unitPages, label: Text('صفحات')),
                      ButtonSegment(value: QuranWird.unitJuz, label: Text('أجزاء')),
                    ],
                    selected: {unit},
                    onSelectionChanged: (selection) {
                      final picked = selection.first;
                      setSheetState(() {
                        unit = picked;
                        amount = picked == QuranWird.unitJuz ? 1 : 5;
                      });
                    },
                  ),
                  const SizedBox(height: 12),
                  if (unit == QuranWird.unitPages)
                    chips([5, 10, 15, 20], amount, (v) => '$v صفحات', (v) => amount = v)
                  else
                    chips([1, 2], amount, (v) => v == 1 ? 'جزء' : '$v أجزاء', (v) => amount = v),
                  const SizedBox(height: 20),
                  const Text('الختمة تخلص في', style: TextStyle(fontWeight: FontWeight.w600)),
                  const SizedBox(height: 8),
                  chips([30, 60, 90], days, (v) => '$v يوم', (v) => days = v),
                  const SizedBox(height: 20),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('تذكير يومي'),
                    value: reminder,
                    onChanged: (v) => setSheetState(() => reminder = v),
                  ),
                  if (reminder)
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text('وقت التذكير'),
                      trailing: Text(
                        _timeLabel(hour, minute),
                        style: const TextStyle(fontWeight: FontWeight.bold),
                      ),
                      onTap: () async {
                        final picked = await showTimePicker(
                          context: sheetContext,
                          initialTime: TimeOfDay(hour: hour, minute: minute),
                        );
                        if (picked != null) {
                          setSheetState(() {
                            hour = picked.hour;
                            minute = picked.minute;
                          });
                        }
                      },
                    ),
                  const SizedBox(height: 8),
                  FilledButton(
                    onPressed: () {
                      Navigator.of(sheetContext).pop();
                      _save(wird.copyWith(
                        enabled: true,
                        unit: unit,
                        dailyAmount: amount,
                        khatmaDays: days,
                        reminderEnabled: reminder,
                        reminderHour: hour,
                        reminderMinute: minute,
                      ));
                    },
                    child: const Text('احفظ'),
                  ),
                ],
              ),
            ),
          );
        });
      },
    );
  }

  static String _timeLabel(int hour, int minute) {
    final h = hour % 12 == 0 ? 12 : hour % 12;
    final suffix = hour < 12 ? 'ص' : 'م';
    return '$h:${minute.toString().padLeft(2, '0')} $suffix';
  }

  @override
  Widget build(BuildContext context) {
    final index = _index;
    final wird = _wird;
    return Scaffold(
      appBar: AppBar(
        title: const Text('ورد القرآن'),
        actions: [
          IconButton(
            tooltip: 'ظبط الورد',
            onPressed: _openSetupSheet,
            icon: const Icon(Icons.tune),
          ),
        ],
      ),
      body: index == null
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
              children: [
                if (!wird.enabled) _startCard() else ...[
                  _todayCard(index, wird),
                  const SizedBox(height: 12),
                  _statsRow(index, wird),
                  const SizedBox(height: 12),
                  _readingToggle(index, wird),
                  const SizedBox(height: 20),
                  _kidsSection(index, wird),
                ],
              ],
            ),
    );
  }

  Widget _card({required Widget child, Color? color}) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: color ?? theme.colorScheme.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: theme.colorScheme.outlineVariant),
      ),
      child: child,
    );
  }

  Widget _startCard() {
    return _card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text('ابدأ ختمة', style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
          const SizedBox(height: 8),
          Text(
            'حدد مقدارك اليومي، ومدة الختمة، ووقت التذكير. المصحف كامل جوه التطبيق، فمحتاجش نت.',
            style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant, height: 1.6),
          ),
          const SizedBox(height: 16),
          FilledButton(
            onPressed: _openSetupSheet,
            child: const Text('اختار مقدار الورد'),
          ),
        ],
      ),
    );
  }

  Widget _todayCard(QuranIndex index, QuranWird wird) {
    final theme = Theme.of(context);
    final portion = index.portionFor(wird);
    final done = wird.doneOn(_now);
    final streak = wird.streak(_now);
    final progress = (wird.pagesRead / QuranWird.totalPages).clamp(0.0, 1.0);
    return _card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const Expanded(
                child: Text('ورد النهاردة', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
              ),
              if (streak > 1)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: theme.colorScheme.primary.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text('$streak أيام ورا بعض',
                      style: TextStyle(fontSize: 12, color: theme.colorScheme.primary)),
                ),
            ],
          ),
          const SizedBox(height: 10),
          if (wird.finished)
            Text('خلّصت الختمة. من هنا ختمة جديدة.',
                style: TextStyle(fontSize: 16, color: theme.colorScheme.onSurfaceVariant))
          else ...[
            Text(
              portion.pageCount == 1
                  ? 'صفحة ${portion.from}'
                  : 'من صفحة ${portion.from} لصفحة ${portion.to}',
              style: const TextStyle(fontSize: 26, fontWeight: FontWeight.bold),
            ),
            if (portion.surahLabel.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(portion.surahLabel,
                    style: TextStyle(color: theme.colorScheme.onSurfaceVariant)),
              ),
          ],
          const SizedBox(height: 16),
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: LinearProgressIndicator(
              value: progress,
              minHeight: 8,
              backgroundColor: theme.colorScheme.surfaceContainerHighest,
            ),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Text('${wird.pagesRead} من ${QuranWird.totalPages} صفحة',
                  style: TextStyle(fontSize: 12, color: theme.colorScheme.onSurfaceVariant)),
              const Spacer(),
              Text('باقي ${wird.pagesLeft}',
                  style: TextStyle(fontSize: 12, color: theme.colorScheme.onSurfaceVariant)),
            ],
          ),
          const SizedBox(height: 16),
          if (done)
            Row(
              children: [
                Icon(Icons.check_circle, color: theme.colorScheme.primary, size: 20),
                const SizedBox(width: 8),
                const Text('خلّصت ورد النهاردة', style: TextStyle(fontWeight: FontWeight.w600)),
                const Spacer(),
                TextButton(onPressed: _undo, child: const Text('رجّع')),
              ],
            )
          else
            FilledButton(
              onPressed: wird.finished ? null : _markDone,
              child: const Text('خلّصت ورد النهاردة'),
            ),
        ],
      ),
    );
  }

  Widget _statsRow(QuranIndex index, QuranWird wird) {
    final theme = Theme.of(context);
    final days = index.daysToFinish(wird);
    final needed = index.neededPagesPerDay(wird);
    final perDay = index.portionFor(wird).pageCount;
    final behind = needed > perDay;
    Widget stat(String label, String value, String hint) => Expanded(
          child: _card(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label, style: TextStyle(fontSize: 12, color: theme.colorScheme.onSurfaceVariant)),
                const SizedBox(height: 6),
                Text(value, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                const SizedBox(height: 2),
                Text(hint, style: TextStyle(fontSize: 11, color: theme.colorScheme.onSurfaceVariant)),
              ],
            ),
          ),
        );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // IntrinsicHeight عشان الكارتين ياخدوا نفس الطول من غير ما الطول
        // يبقى لانهائي جوه ListView.
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              stat('باقي للختمة', '${wird.pagesLeft}', 'صفحة'),
              const SizedBox(width: 12),
              stat('بالسرعة دي', '$days', 'يوم وتخلص'),
            ],
          ),
        ),
        if (behind)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text(
              'عشان تخلص في ${wird.khatmaDays} يوم محتاج $needed صفحة في اليوم.',
              style: TextStyle(fontSize: 12, color: theme.colorScheme.onSurfaceVariant),
            ),
          ),
      ],
    );
  }

  Widget _readingToggle(QuranIndex index, QuranWird wird) {
    final theme = Theme.of(context);
    final portion = index.portionFor(wird);
    if (portion.isEmpty) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        OutlinedButton.icon(
          onPressed: () => setState(() => _showReading = !_showReading),
          icon: Icon(_showReading ? Icons.unfold_less : Icons.menu_book_outlined),
          label: Text(_showReading ? 'اقفل النص' : 'اقرا ورد النهاردة من هنا'),
        ),
        if (_showReading) ...[
          const SizedBox(height: 12),
          _card(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (var page = portion.from; page <= portion.to; page++) ...[
                  Text('صفحة $page',
                      style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                          color: theme.colorScheme.onSurfaceVariant)),
                  const SizedBox(height: 6),
                  Text(
                    index.ayahsOfPage(page).map((a) => a.text).join(' '),
                    textAlign: TextAlign.justify,
                    // خط نسخ كامل مع التطبيق: نص المصحف فيه علامات (الأقواس
                    // المزخرفة وغيرها) مش موجودة في خط الواجهة.
                    style: const TextStyle(
                        fontFamily: 'NaskhArabic', fontSize: 20, height: 2.0),
                  ),
                  if (page < portion.to) const Divider(height: 28),
                ],
              ],
            ),
          ),
        ],
      ],
    );
  }

  Widget _kidsSection(QuranIndex index, QuranWird wird) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            const Expanded(
              child: Text('ورد الأولاد', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
            ),
            TextButton.icon(
              onPressed: _addKidWird,
              icon: const Icon(Icons.add, size: 18),
              label: const Text('ضيف'),
            ),
          ],
        ),
        const SizedBox(height: 4),
        if (wird.kids.isEmpty)
          Text(
            'مفيش ورد لأولادك لسه. ضيف واحد لكل ابن وحدد له صفحاته.',
            style: TextStyle(color: theme.colorScheme.onSurfaceVariant, height: 1.5),
          )
        else
          for (final kid in wird.kids) ...[
            Builder(builder: (context) {
              final portion = index.kidPortion(kid);
              final done = kid.doneDays.contains(QuranWird.dayKey(_now));
              return Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: _card(
                  child: Row(
                    children: [
                      CircleAvatar(
                        backgroundColor: theme.colorScheme.primary.withValues(alpha: 0.12),
                        child: Text(
                          kid.name.isEmpty ? '?' : kid.name.characters.first,
                          style: TextStyle(color: theme.colorScheme.primary),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(kid.name, style: const TextStyle(fontWeight: FontWeight.bold)),
                            const SizedBox(height: 2),
                            Text(
                              kid.finished
                                  ? 'خلّص المصحف'
                                  : portion.pageCount == 1
                                      ? 'صفحة ${portion.from}، ${kid.pagesPerDay} في اليوم'
                                      : 'من صفحة ${portion.from} لصفحة ${portion.to}، ${kid.pagesPerDay} في اليوم',
                              style: TextStyle(fontSize: 12, color: theme.colorScheme.onSurfaceVariant),
                            ),
                          ],
                        ),
                      ),
                      if (done)
                        Icon(Icons.check_circle, color: theme.colorScheme.primary)
                      else
                        FilledButton.tonal(
                          // نفس الأزرق الأساسي: زر الإجراء الأساسي مايتلونش
                          // بلون تاني في نفس الشاشة.
                          style: FilledButton.styleFrom(
                            backgroundColor:
                                theme.colorScheme.primary.withValues(alpha: 0.12),
                            foregroundColor: theme.colorScheme.primary,
                          ),
                          onPressed: kid.finished ? null : () => _markKidDone(kid),
                          child: const Text('خلّص'),
                        ),
                    ],
                  ),
                ),
              );
            }),
          ],
      ],
    );
  }
}
