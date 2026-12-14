import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../models/fekra_models.dart';
import '../../../providers/fekra_provider.dart';
import '../services/bank_notification_service.dart';

/// Confirmation sheet for a transaction detected from a bank notification.
/// Nothing enters the user's books until they tap تأكيد.
class BankTxConfirmSheet extends ConsumerStatefulWidget {
  const BankTxConfirmSheet({
    Key? key,
    required this.parsed,
    required this.sourceApp,
  }) : super(key: key);

  final ParsedBankTransaction parsed;
  final String sourceApp;

  static Future<void> show(
    BuildContext context,
    ParsedBankTransaction parsed, {
    String sourceApp = '',
  }) {
    return showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => Directionality(
        textDirection: TextDirection.rtl,
        child: BankTxConfirmSheet(parsed: parsed, sourceApp: sourceApp),
      ),
    );
  }

  @override
  ConsumerState<BankTxConfirmSheet> createState() => _BankTxConfirmSheetState();
}

class _BankTxConfirmSheetState extends ConsumerState<BankTxConfirmSheet> {
  String? _category;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final s = ref.watch(fekraProvider);
    final parsed = widget.parsed;
    final categories = s.settings.categories;
    _category ??= categories.isNotEmpty ? categories.first : 'عام';

    return Container(
      margin: const EdgeInsets.all(12),
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 28),
      decoration: BoxDecoration(
        color: theme.scaffoldBackgroundColor,
        borderRadius: BorderRadius.circular(24),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: (parsed.isExpense
                          ? const Color(0xFFFF3B30)
                          : const Color(0xFF34C759))
                      .withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(
                  parsed.isExpense
                      ? CupertinoIcons.arrow_up_right
                      : CupertinoIcons.arrow_down_left,
                  color: parsed.isExpense
                      ? const Color(0xFFFF3B30)
                      : const Color(0xFF34C759),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      parsed.isExpense ? 'عملية خصم مكتشفة' : 'عملية إيداع مكتشفة',
                      style: const TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    Text(
                      'من إشعار ${widget.sourceApp}',
                      style: TextStyle(
                        fontSize: 13,
                        color: theme.colorScheme.onSurface.withValues(alpha: 0.55),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),
          Center(
            child: Text(
              '${parsed.amount.toStringAsFixed(parsed.amount % 1 == 0 ? 0 : 2)} ${s.profile.currency}',
              style: TextStyle(
                fontSize: 34,
                fontWeight: FontWeight.w900,
                color: parsed.isExpense
                    ? const Color(0xFFFF3B30)
                    : const Color(0xFF34C759),
              ),
            ),
          ),
          if (parsed.counterparty.isNotEmpty) ...[
            const SizedBox(height: 4),
            Center(
              child: Text(
                parsed.counterparty,
                style: TextStyle(
                  fontSize: 14,
                  color: theme.colorScheme.onSurface.withValues(alpha: 0.7),
                ),
              ),
            ),
          ],
          const SizedBox(height: 20),
          if (parsed.isExpense && categories.isNotEmpty) ...[
            Text(
              'التصنيف',
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: theme.colorScheme.onSurface.withValues(alpha: 0.6),
              ),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final c in categories.take(8))
                  ChoiceChip(
                    label: Text(c),
                    selected: _category == c,
                    onSelected: (_) => setState(() => _category = c),
                  ),
              ],
            ),
            const SizedBox(height: 20),
          ],
          CupertinoButton(
            color: const Color(0xFF007AFF),
            borderRadius: BorderRadius.circular(14),
            onPressed: () {
              ref.read(fekraProvider.notifier).addTransaction(
                    type: parsed.isExpense
                        ? TransactionType.expense
                        : TransactionType.income,
                    amount: parsed.amount,
                    category: parsed.isExpense ? (_category ?? 'عام') : 'دخل',
                    description: parsed.counterparty.isNotEmpty
                        ? '${widget.sourceApp}: ${parsed.counterparty}'
                        : 'من إشعار ${widget.sourceApp}',
                    // فلوس اتصرفت فعلًا في البنك: تتسجل مهما كان، ولو خلّت
                    // الرصيد بالسالب المحفظة بتقول كده مع السبب.
                    external: true,
                  );
              Navigator.pop(context);
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('اتسجلت العملية في المحفظة')),
              );
            },
            child: const Text(
              'تأكيد وإضافة للمحفظة',
              style: TextStyle(fontWeight: FontWeight.w700, color: Colors.white),
            ),
          ),
          const SizedBox(height: 8),
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('تجاهل'),
          ),
        ],
      ),
    );
  }
}
