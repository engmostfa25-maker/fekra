import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../providers/fekra_provider.dart';
import 'azkar_models.dart';

/// أذكار الصباح والمساء: عدّاد لكل ذكر، وتنبيهين في اليوم.
///
/// النص من حصن المسلم زي ما هو، والعدّ محلي بالكامل: صفر سنت.
class AzkarScreen extends ConsumerStatefulWidget {
  const AzkarScreen({super.key, this.clock});

  final DateTime Function()? clock;

  @override
  ConsumerState<AzkarScreen> createState() => _AzkarScreenState();
}

class _AzkarScreenState extends ConsumerState<AzkarScreen> {
  List<AzkarItem>? _items;

  DateTime get _now => (widget.clock ?? DateTime.now)();

  @override
  void initState() {
    super.initState();
    AzkarLibrary.load(rootBundle.loadString).then((items) {
      if (mounted) setState(() => _items = items);
    });
  }

  AzkarProgress get _progress => ref.watch(fekraProvider).azkar;

  void _save(AzkarProgress next) {
    ref.read(fekraProvider.notifier).setAzkar(next);
  }

  static String _time(int hour, int minute) {
    final h = hour % 12 == 0 ? 12 : hour % 12;
    return '$h:${minute.toString().padLeft(2, '0')} ${hour < 12 ? 'ص' : 'م'}';
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final items = _items;
    final progress = _progress;
    final now = _now;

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
        title: const Text('أذكار الصباح والمساء'),
        actions: [
          IconButton(
            tooltip: 'ابدأ اليوم من جديد',
            onPressed: () => _save(progress.resetToday(now)),
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: items == null
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
              children: [
                card(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          const Expanded(
                            child: Text('أذكار النهاردة',
                                style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                          ),
                          Text('${progress.doneCount(now, items)} من ${items.length}',
                              style: TextStyle(
                                  fontSize: 13, color: theme.colorScheme.onSurfaceVariant)),
                        ],
                      ),
                      const SizedBox(height: 12),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(8),
                        child: LinearProgressIndicator(
                          value: items.isEmpty
                              ? 0
                              : progress.doneCount(now, items) / items.length,
                          minHeight: 8,
                          backgroundColor: theme.colorScheme.primary.withValues(alpha: 0.16),
                        ),
                      ),
                      const SizedBox(height: 14),
                      Material(
                        type: MaterialType.transparency,
                        child: SwitchListTile(
                          contentPadding: EdgeInsets.zero,
                          dense: true,
                          title: Text(
                              'تذكير الصبح ${_time(progress.morningHour, progress.morningMinute)}'),
                          value: progress.morningReminder,
                          onChanged: (v) => _save(progress.copyWith(morningReminder: v)),
                        ),
                      ),
                      Material(
                        type: MaterialType.transparency,
                        child: SwitchListTile(
                          contentPadding: EdgeInsets.zero,
                          dense: true,
                          title: Text(
                              'تذكير المساء ${_time(progress.eveningHour, progress.eveningMinute)}'),
                          value: progress.eveningReminder,
                          onChanged: (v) => _save(progress.copyWith(eveningReminder: v)),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                for (final item in items)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: Builder(builder: (context) {
                      final count = progress.countOf(now, item);
                      final done = count >= item.repeat;
                      return card(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Text(item.text,
                                style: const TextStyle(
                                    fontFamily: 'NaskhArabic',
                                    // النص فيه أقواس وأقواس مربعة لاتينية من
                                    // المصدر، وخط النسخ مفيهوش الحروف دي.
                                    fontFamilyFallback: ['Roboto'],
                                    fontSize: 17,
                                    height: 1.9)),
                            const SizedBox(height: 12),
                            Row(
                              children: [
                                Text(
                                  done ? 'تم' : '$count من ${item.repeat}',
                                  style: TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w600,
                                    color: done
                                        ? theme.colorScheme.primary
                                        : theme.colorScheme.onSurfaceVariant,
                                  ),
                                ),
                                const Spacer(),
                                if (done)
                                  Icon(Icons.check_circle, color: theme.colorScheme.primary)
                                else
                                  FilledButton.tonal(
                                    style: FilledButton.styleFrom(
                                      backgroundColor:
                                          theme.colorScheme.primary.withValues(alpha: 0.12),
                                      foregroundColor: theme.colorScheme.primary,
                                    ),
                                    onPressed: () => _save(progress.increment(now, item)),
                                    child: const Text('قلته'),
                                  ),
                              ],
                            ),
                          ],
                        ),
                      );
                    }),
                  ),
                Text(
                  'النص من حصن المسلم (hisnmuslim.com)، قسم أذكار الصباح والمساء، من غير تعديل.',
                  style: TextStyle(fontSize: 11, color: theme.colorScheme.onSurfaceVariant),
                ),
              ],
            ),
    );
  }
}
