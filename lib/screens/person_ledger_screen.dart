import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../features/people/person_ledger.dart';
import '../models/fekra_models.dart';
import '../providers/fekra_provider.dart';

/// One person's page: every transaction with them, in order, and one running
/// balance that says plainly which way the money goes.
class PersonLedgerScreen extends ConsumerWidget {
  const PersonLedgerScreen({Key? key, required this.personId}) : super(key: key);

  final String personId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final state = ref.watch(fekraProvider);
    final ledger = ref.read(fekraProvider.notifier).ledgerFor(personId);
    final cur = state.profile.currency;

    if (ledger == null) {
      return Scaffold(
        backgroundColor: theme.scaffoldBackgroundColor,
        appBar: AppBar(title: const Text('حساب شخص')),
        body: const Center(child: Text('الشخص ده مش موجود')),
      );
    }

    final person = ledger.person;
    final statusColor = ledger.isSettled
        ? const Color(0xFF8E8E93)
        : (ledger.owesYou ? const Color(0xFF34C759) : const Color(0xFFFF3B30));

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      appBar: AppBar(
        title: Text(person.name),
        centerTitle: true,
        leading: CupertinoButton(
          padding: const EdgeInsets.symmetric(horizontal: 8),
          onPressed: () {
            if (context.canPop()) {
              context.pop();
            } else {
              context.go('/people');
            }
          },
          child: const Icon(CupertinoIcons.back, color: Color(0xFF007AFF), size: 22),
        ),
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 720),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 40),
            children: [
              _header(context, theme, ledger, cur, statusColor),
              const SizedBox(height: 14),
              _actions(context, ref, ledger, cur),
              if (ledger.unclassified.isNotEmpty) ...[
                const SizedBox(height: 18),
                _unclassified(context, theme, ref, ledger, cur),
              ],
              const SizedBox(height: 18),
              Text(
                'كل العمليات',
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w800,
                  color: theme.colorScheme.onSurface,
                  fontFamily: 'Cairo',
                ),
              ),
              const SizedBox(height: 8),
              if (ledger.entries.isEmpty)
                Container(
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    color: theme.colorScheme.surface,
                    borderRadius: BorderRadius.circular(18),
                  ),
                  child: Column(
                    children: [
                      Icon(CupertinoIcons.doc_text,
                          size: 32, color: theme.colorScheme.onSurfaceVariant),
                      const SizedBox(height: 8),
                      Text(
                        'لسه مفيش عمليات مع ${person.name}',
                        style: TextStyle(fontSize: 13, color: theme.colorScheme.onSurfaceVariant),
                        textAlign: TextAlign.center,
                      ),
                    ],
                  ),
                )
              else
                ...ledger.entries.map((e) => _row(context, theme, e, cur, person)),
              if (ledger.entries.isNotEmpty) ...[
                const SizedBox(height: 12),
                _footer(theme, ledger, cur),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _header(BuildContext context, ThemeData theme, PersonLedger ledger,
      String cur, Color statusColor) {
    final p = ledger.person;
    final label = ledger.isSettled
        ? 'الحساب متساوي'
        : (ledger.owesYou ? 'ليك عنده' : 'عليك ليه');
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        children: [
          Row(
            children: [
              CircleAvatar(
                radius: 24,
                backgroundColor: statusColor.withValues(alpha: 0.14),
                child: Text(
                  p.name.isEmpty ? '?' : p.name[0],
                  style: TextStyle(color: statusColor, fontWeight: FontWeight.bold, fontSize: 18),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      p.name,
                      style: TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 17,
                        color: theme.colorScheme.onSurface,
                      ),
                    ),
                    if (p.phone.isNotEmpty)
                      Text(
                        p.phone,
                        style: TextStyle(fontSize: 12, color: theme.colorScheme.onSurfaceVariant),
                      ),
                  ],
                ),
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    '${ledger.closingBalance.abs().toStringAsFixed(0)} $cur',
                    style: TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 20,
                      color: statusColor,
                    ),
                  ),
                  Text(label, style: TextStyle(fontSize: 12, color: statusColor)),
                ],
              ),
            ],
          ),
          if (p.openingBalance != 0) ...[
            const SizedBox(height: 12),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: theme.colorScheme.surfaceContainerHighest,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(
                'رصيد افتتاحي مرحّل من النسخة القديمة: '
                '${p.openingBalance.abs().toStringAsFixed(0)} $cur '
                '${p.openingBalance > 0 ? '(ليك عنده)' : '(عليك ليه)'}',
                style: TextStyle(fontSize: 11.5, color: theme.colorScheme.onSurfaceVariant),
              ),
            ),
          ],
          if (ledger.unclassified.isNotEmpty) ...[
            const SizedBox(height: 10),
            Text(
              'فيه ${ledger.unclassified.length} عملية لسه مش متصنفة، مش محسوبة في الرقم ده',
              style: const TextStyle(fontSize: 11.5, color: Color(0xFFF59E0B)),
              textAlign: TextAlign.center,
            ),
          ],
        ],
      ),
    );
  }

  Widget _actions(BuildContext context, WidgetRef ref, PersonLedger ledger, String cur) {
    return Row(
      children: [
        Expanded(
          child: CupertinoButton(
            color: const Color(0xFF007AFF),
            padding: const EdgeInsets.symmetric(vertical: 10),
            minSize: 0,
            onPressed: () => _addOperation(context, ref, ledger.person, cur),
            child: const Text('إضافة عملية',
                style: TextStyle(color: Colors.white, fontSize: 13, fontFamily: 'Cairo')),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: CupertinoButton(
            color: const Color(0xFF34C759),
            padding: const EdgeInsets.symmetric(vertical: 10),
            minSize: 0,
            onPressed: () => _settle(context, ref, ledger),
            child: const Text('سدد',
                style: TextStyle(color: Colors.white, fontSize: 13, fontFamily: 'Cairo')),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: CupertinoButton(
            color: const Color(0xFF8E8E93),
            padding: const EdgeInsets.symmetric(vertical: 10),
            minSize: 0,
            onPressed: () => _mergeWith(context, ref, ledger.person),
            child: const Text('دمج',
                style: TextStyle(color: Colors.white, fontSize: 13, fontFamily: 'Cairo')),
          ),
        ),
      ],
    );
  }

  Widget _row(BuildContext context, ThemeData theme, PersonLedgerEntry e, String cur,
      PersonAccount person) {
    final t = e.transaction;
    final delta = debtDelta(t.debtDirection, t.amount);
    final color = delta > 0 ? const Color(0xFF34C759) : const Color(0xFFFF3B30);
    final sign = delta > 0 ? '+' : '-';
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  t.description.isEmpty ? _directionLabel(t.debtDirection) : t.description,
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700,
                    color: theme.colorScheme.onSurface,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  '${t.date.year}/${t.date.month.toString().padLeft(2, '0')}/${t.date.day.toString().padLeft(2, '0')}'
                  ' • ${_directionLabel(t.debtDirection)}',
                  style: TextStyle(fontSize: 11, color: theme.colorScheme.onSurfaceVariant),
                ),
              ],
            ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                '$sign${t.amount.toStringAsFixed(0)} $cur',
                style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: color),
              ),
              Text(
                'الرصيد ${e.runningBalance.abs().toStringAsFixed(0)}',
                style: TextStyle(fontSize: 10.5, color: theme.colorScheme.onSurfaceVariant),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _footer(ThemeData theme, PersonLedger ledger, String cur) {
    final youOwe = ledger.closingBalance < 0 ? ledger.closingBalance.abs() : 0.0;
    final owesYou = ledger.closingBalance > 0 ? ledger.closingBalance : 0.0;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Text(
        'إجمالي اللي ليك: ${owesYou.toStringAsFixed(0)} $cur  •  '
        'إجمالي اللي عليك: ${youOwe.toStringAsFixed(0)} $cur  •  '
        '${ledger.entries.length} عملية',
        style: TextStyle(fontSize: 11.5, color: theme.colorScheme.onSurfaceVariant),
        textAlign: TextAlign.center,
      ),
    );
  }

  Widget _unclassified(BuildContext context, ThemeData theme, WidgetRef ref,
      PersonLedger ledger, String cur) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFFF59E0B).withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFF59E0B).withValues(alpha: 0.35)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'عمليات محتاجة تصنيف',
            style: TextStyle(
                fontSize: 13, fontWeight: FontWeight.w800, color: Color(0xFFB45309)),
          ),
          const SizedBox(height: 6),
          const Text(
            'مش عارفين إنت اللي خدت منه ولا هو اللي خد منك، فمش محسوبة في الرصيد.',
            style: TextStyle(fontSize: 11.5, color: Color(0xFFB45309)),
          ),
          const SizedBox(height: 8),
          ...ledger.unclassified.map((t) => Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        '${t.amount.toStringAsFixed(0)} $cur • '
                        '${t.date.year}/${t.date.month}/${t.date.day}',
                        style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700),
                      ),
                    ),
                    CupertinoButton(
                      padding: EdgeInsets.zero,
                      minSize: 0,
                      onPressed: () => _classify(context, ref, t),
                      child: const Text('حدد الاتجاه',
                          style: TextStyle(fontSize: 12, color: Color(0xFF007AFF))),
                    ),
                  ],
                ),
              )),
        ],
      ),
    );
  }

  String _directionLabel(String? d) {
    switch (d) {
      case 'lent_to_them':
        return 'سلفته';
      case 'borrowed_from_them':
        return 'استلفت منه';
      case 'repayment_received':
        return 'سدد لي';
      case 'repayment_paid':
        return 'سددت له';
      case 'unknown':
        return 'محتاج تصنيف';
      default:
        return 'عملية';
    }
  }

  Future<void> _classify(BuildContext context, WidgetRef ref, FekraTransaction t) async {
    final choice = await showCupertinoModalPopup<String>(
      context: context,
      builder: (ctx) => CupertinoActionSheet(
        title: const Text('العملية دي كانت إزاي؟'),
        actions: [
          CupertinoActionSheetAction(
            onPressed: () => Navigator.pop(ctx, 'lent_to_them'),
            child: const Text('أنا اللي سلفته / هو اللي خد مني'),
          ),
          CupertinoActionSheetAction(
            onPressed: () => Navigator.pop(ctx, 'borrowed_from_them'),
            child: const Text('أنا اللي استلفت منه / أنا اللي خدت منه'),
          ),
          CupertinoActionSheetAction(
            onPressed: () => Navigator.pop(ctx, 'repayment_received'),
            child: const Text('هو اللي سدد لي'),
          ),
          CupertinoActionSheetAction(
            onPressed: () => Navigator.pop(ctx, 'repayment_paid'),
            child: const Text('أنا اللي سددت له'),
          ),
        ],
        cancelButton: CupertinoActionSheetAction(
          onPressed: () => Navigator.pop(ctx),
          child: const Text('إلغاء'),
        ),
      ),
    );
    if (choice == null) return;
    ref.read(fekraProvider.notifier).classifyTransaction(t.id, choice);
  }

  Future<void> _addOperation(
      BuildContext context, WidgetRef ref, PersonAccount person, String cur) async {
    final amountCtrl = TextEditingController();
    final noteCtrl = TextEditingController();
    String direction = 'lent_to_them';
    final result = await showCupertinoDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setState) => CupertinoAlertDialog(
          title: Text('عملية مع ${person.name}'),
          content: Material(
            color: Colors.transparent,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const SizedBox(height: 10),
                  CupertinoTextField(
                    controller: amountCtrl,
                    keyboardType: TextInputType.number,
                    placeholder: 'المبلغ',
                  ),
                  const SizedBox(height: 8),
                  CupertinoTextField(controller: noteCtrl, placeholder: 'الوصف (اختياري)'),
                  const SizedBox(height: 12),
                  for (final opt in const [
                    ['lent_to_them', 'سلفته / خد مني'],
                    ['borrowed_from_them', 'استلفت منه / خدت منه'],
                    ['repayment_received', 'سدد لي'],
                    ['repayment_paid', 'سددت له'],
                  ])
                    RadioListTile<String>(
                      dense: true,
                      value: opt[0],
                      groupValue: direction,
                      title: Text(opt[1], style: const TextStyle(fontSize: 13)),
                      onChanged: (v) => setState(() => direction = v ?? direction),
                    ),
                ],
              ),
            ),
          ),
          actions: [
            CupertinoDialogAction(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('إلغاء'),
            ),
            CupertinoDialogAction(
              isDefaultAction: true,
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('حفظ'),
            ),
          ],
        ),
      ),
    );
    if (result != true) return;
    final amount = double.tryParse(amountCtrl.text.trim()) ?? 0;
    if (amount <= 0) return;
    ref.read(fekraProvider.notifier).recordPersonDebt(
          name: person.name,
          amount: amount,
          direction: direction,
          note: noteCtrl.text.trim().isEmpty ? null : noteCtrl.text.trim(),
        );
  }

  Future<void> _settle(BuildContext context, WidgetRef ref, PersonLedger ledger) async {
    final balance = ledger.closingBalance;
    if (balance.abs() < 0.005) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('الحساب متساوي، مفيش حاجة تتسدد')),
      );
      return;
    }
    final direction = balance > 0 ? 'repayment_received' : 'repayment_paid';
    final ok = await showCupertinoDialog<bool>(
      context: context,
      builder: (ctx) => CupertinoAlertDialog(
        title: const Text('تسوية الحساب'),
        content: Text(
          balance > 0
              ? 'هو سدد لك ${balance.toStringAsFixed(0)}؟'
              : 'إنت سددت له ${balance.abs().toStringAsFixed(0)}؟',
        ),
        actions: [
          CupertinoDialogAction(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('إلغاء'),
          ),
          CupertinoDialogAction(
            isDefaultAction: true,
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('تسوية'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    ref.read(fekraProvider.notifier).recordPersonDebt(
          name: ledger.person.name,
          amount: balance.abs(),
          direction: direction,
          note: 'تسوية الحساب',
        );
  }

  Future<void> _mergeWith(BuildContext context, WidgetRef ref, PersonAccount person) async {
    final state = ref.read(fekraProvider);
    final others = state.people.where((p) => p.id != person.id).toList();
    if (others.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('مفيش شخص تاني تدمجه معاه')),
      );
      return;
    }
    final chosen = await showCupertinoModalPopup<String>(
      context: context,
      builder: (ctx) => CupertinoActionSheet(
        title: Text('دمج ${person.name} مع'),
        actions: [
          for (final p in others)
            CupertinoActionSheetAction(
              onPressed: () => Navigator.pop(ctx, p.id),
              child: Text(p.name),
            ),
        ],
        cancelButton: CupertinoActionSheetAction(
          onPressed: () => Navigator.pop(ctx),
          child: const Text('إلغاء'),
        ),
      ),
    );
    if (chosen == null) return;
    final target = state.people.firstWhere((p) => p.id == chosen);
    final ok = await showCupertinoDialog<bool>(
      context: context,
      builder: (ctx) => CupertinoAlertDialog(
        title: const Text('تأكيد الدمج'),
        content: Text(
          'كل عمليات ${person.name} هتتنقل لـ ${target.name}، والاتنين هيبقوا شخص واحد. مش ممكن نرجع بعدها.',
        ),
        actions: [
          CupertinoDialogAction(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('إلغاء'),
          ),
          CupertinoDialogAction(
            isDefaultAction: true,
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('دمج'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    ref.read(fekraProvider.notifier).mergePeople(person.id, target.id);
    if (context.mounted) context.go('/people');
  }
}
