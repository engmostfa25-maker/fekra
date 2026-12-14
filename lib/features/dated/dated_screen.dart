import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../providers/fekra_provider.dart';
import 'dated_models.dart';

/// شاشة واحدة للتلات أنواع (فواتير، أوراق، مناسبات) باختلاف النصوص بس.
class DatedScreen extends ConsumerWidget {
  const DatedScreen({super.key, required this.kind, this.clock});

  final DatedKind kind;
  final DateTime Function()? clock;

  DateTime get _now => (clock ?? DateTime.now)();

  static String titleOf(DatedKind kind) {
    switch (kind) {
      case DatedKind.bill:
        return 'الفواتير والاشتراكات';
      case DatedKind.document:
        return 'صلاحية الأوراق';
      case DatedKind.occasion:
        return 'المناسبات والواجب';
    }
  }

  static String itemLabel(DatedKind kind) {
    switch (kind) {
      case DatedKind.bill:
        return 'فاتورة أو اشتراك';
      case DatedKind.document:
        return 'ورقة رسمية';
      case DatedKind.occasion:
        return 'مناسبة';
    }
  }

  static String dateLabel(DatedKind kind) {
    switch (kind) {
      case DatedKind.bill:
        return 'تاريخ الاستحقاق';
      case DatedKind.document:
        return 'تاريخ الانتهاء';
      case DatedKind.occasion:
        return 'تاريخ المناسبة';
    }
  }

  static String amountLabel(DatedKind kind) {
    switch (kind) {
      case DatedKind.bill:
        return 'المبلغ (اختياري)';
      case DatedKind.document:
        return 'رقم الورقة (اختياري)';
      case DatedKind.occasion:
        return 'الهدية (اختياري)';
    }
  }

  static String daysText(int days) {
    if (days == 0) return 'النهاردة';
    if (days == 1) return 'بكرة';
    if (days < 0) return 'فات ${-days} يوم';
    return 'باقي $days يوم';
  }

  void _add(BuildContext context, WidgetRef ref, DatedBook book) {
    final title = TextEditingController();
    final amount = TextEditingController();
    var date = DateTime(_now.year, _now.month, _now.day + 7);
    var monthly = false;
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (sheetContext) => StatefulBuilder(builder: (sheetContext, setSheetState) {
        return Padding(
          padding: EdgeInsets.only(
            left: 20,
            right: 20,
            bottom: MediaQuery.of(sheetContext).viewInsets.bottom + 20,
          ),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Align(
                  alignment: Alignment.centerRight,
                  child: Text('ضيف ${itemLabel(kind)}',
                      style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                ),
                const SizedBox(height: 16),
                TextField(
                  controller: title,
                  decoration: const InputDecoration(labelText: 'الاسم'),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: amount,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  decoration: InputDecoration(labelText: amountLabel(kind)),
                ),
                const SizedBox(height: 12),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.event),
                  title: Text(dateLabel(kind)),
                  trailing: Text(DateFormat('d MMMM yyyy', 'ar').format(date)),
                  onTap: () async {
                    final picked = await showDatePicker(
                      context: sheetContext,
                      initialDate: date,
                      firstDate: DateTime(_now.year - 5),
                      lastDate: DateTime(_now.year + 10),
                    );
                    if (picked != null) setSheetState(() => date = picked);
                  },
                ),
                if (kind == DatedKind.bill)
                  Material(
                    type: MaterialType.transparency,
                    child: SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text('بتتكرر كل شهر'),
                      value: monthly,
                      onChanged: (v) => setSheetState(() => monthly = v),
                    ),
                  ),
                const SizedBox(height: 8),
                FilledButton(
                  onPressed: () {
                    final name = title.text.trim();
                    if (name.isEmpty) return;
                    Navigator.of(sheetContext).pop();
                    final value = double.tryParse(amount.text.trim().replaceAll(',', '.'));
                    ref.read(fekraProvider.notifier).setDated(book.add(DatedItem(
                          id: 'd-${DateTime.now().microsecondsSinceEpoch}',
                          title: name,
                          kind: kind,
                          date: date,
                          amount: value,
                          monthly: monthly,
                        )));
                  },
                  child: const Text('احفظ'),
                ),
              ],
            ),
          ),
        );
      }),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final now = _now;
    final book = ref.watch(fekraProvider).dated;
    final items = book.of(kind, now);
    final pending = items.where((i) => !i.done).toList();
    final currency = ref.watch(fekraProvider).profile.currency;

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
        title: Text(titleOf(kind)),
        actions: [
          IconButton(
            tooltip: 'ضيف',
            onPressed: () => _add(context, ref, book),
            icon: const Icon(Icons.add),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
        children: [
          card(
            child: Row(
              children: [
                Expanded(
                  child: Text('${pending.length} ${itemLabel(kind)} لسه',
                      style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                ),
                Text(
                  'أقرب واحد: ${pending.isEmpty ? 'مفيش' : daysText(pending.first.daysLeft(now))}',
                  style: TextStyle(fontSize: 12, color: theme.colorScheme.onSurfaceVariant),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          if (items.isEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(
                'مفيش حاجة متسجلة. ضيف ${itemLabel(kind)} بتاريخ، وهتشوف باقي كام يوم كل ما تفتح الشاشة.',
                style: TextStyle(color: theme.colorScheme.onSurfaceVariant, height: 1.6),
              ),
            )
          else
            for (final item in items)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: card(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(item.title,
                                    style: const TextStyle(fontWeight: FontWeight.bold)),
                                const SizedBox(height: 2),
                                Text(
                                  '${DateFormat('d MMMM yyyy', 'ar').format(item.date)}'
                                  '${item.amount == null ? '' : '، ${item.amount!.toStringAsFixed(item.amount! % 1 == 0 ? 0 : 2)} $currency'}'
                                  '${item.monthly ? '، كل شهر' : ''}',
                                  style: TextStyle(
                                      fontSize: 12, color: theme.colorScheme.onSurfaceVariant),
                                ),
                              ],
                            ),
                          ),
                          Container(
                            padding:
                                const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                            decoration: BoxDecoration(
                              color: (item.done
                                      ? theme.colorScheme.primary
                                      : item.overdue(now)
                                          ? const Color(0xFFFF3B30)
                                          : theme.colorScheme.onSurfaceVariant)
                                  .withValues(alpha: 0.12),
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: Text(
                              item.done ? 'خلصت' : daysText(item.daysLeft(now)),
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                                color: item.done
                                    ? theme.colorScheme.primary
                                    : item.overdue(now)
                                        ? const Color(0xFFFF3B30)
                                        : theme.colorScheme.onSurfaceVariant,
                              ),
                            ),
                          ),
                        ],
                      ),
                      Row(
                        children: [
                          TextButton(
                            onPressed: () => ref
                                .read(fekraProvider.notifier)
                                .setDated(book.replace(item.copyWith(done: !item.done))),
                            child: Text(item.done ? 'رجّعها' : 'خلصت'),
                          ),
                          const Spacer(),
                          IconButton(
                            tooltip: 'مسح',
                            onPressed: () => ref
                                .read(fekraProvider.notifier)
                                .setDated(book.remove(item.id)),
                            icon: const Icon(Icons.delete_outline, size: 20),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
        ],
      ),
    );
  }
}
