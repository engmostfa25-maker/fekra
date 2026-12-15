import 'package:flutter/cupertino.dart';
import '../features/wallet/widgets/negative_balance_ask_card.dart';
import '../features/wallet/widgets/negative_balance_notice.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../models/fekra_models.dart';
import '../providers/fekra_provider.dart';
import '../widgets/fekra_shell.dart';
import 'commitments_screen.dart';
import 'freelance_screen.dart';
import '../core/format/signed_money.dart';

class WalletScreen extends ConsumerWidget {
  const WalletScreen({Key? key}) : super(key: key);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(fekraProvider);
    final notifier = ref.read(fekraProvider.notifier);
    final cur = state.profile.currency;

    // نفس حكم الرئيسية: قبل ما نسخة الحساب توصل، مفيش صفر بنعرضه.
    String fmt(double v) => !state.dataReady
        ? '…'
        : (state.hideBalances ? '•••••' : '${formatAmount(v)} $cur');
    final spendLimit = state.settings.monthlyBudgetLimit > 0 ? state.settings.monthlyBudgetLimit : 15000.0;
    final spentThisMonth = state.expensesThisMonth;
    final limitProgress = (spentThisMonth / spendLimit).clamp(0.05, 1.0);

    final theme = Theme.of(context);

    return Scaffold(
      extendBody: true,
      backgroundColor: theme.scaffoldBackgroundColor,
      body: SafeArea(
        bottom: false,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 680),
            child: ListView(
              physics: const BouncingScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 100),
              children: [
                const FekraTopHeader(),
                const SizedBox(height: 16),

                // Total Balance Card (Right Reference Screen)
                Container(
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    color: theme.colorScheme.surface,
                    borderRadius: BorderRadius.circular(24),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: theme.brightness == Brightness.dark ? 0.2 : 0.03),
                        blurRadius: 14,
                        offset: const Offset(0, 6),
                      ),
                    ],
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('إجمالي فلوسك', style: TextStyle(color: theme.colorScheme.onSurfaceVariant, fontSize: 13)),
                      const SizedBox(height: 4),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            fmt(state.moneyForDisplay),
                            style: TextStyle(
                              fontSize: 30,
                              fontWeight: FontWeight.w800,
                              letterSpacing: -0.5,
                              color: theme.colorScheme.onSurface,
                            ),
                          ),
                          GestureDetector(
                            onTap: notifier.toggleHideBalances,
                            child: Container(
                              padding: const EdgeInsets.all(7),
                              decoration: BoxDecoration(
                                color: theme.colorScheme.surfaceContainerHighest,
                                shape: BoxShape.circle,
                              ),
                              child: Icon(
                                state.hideBalances ? CupertinoIcons.eye_slash : CupertinoIcons.eye,
                                size: 16,
                                color: theme.colorScheme.onSurfaceVariant,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Text(
                        state.availableBalance < 0
                            ? 'المتاح للصرف 0 — الحجز أكبر من فلوسك.'
                            : (state.totalLockedInGoals > 0
                                ? 'منها ${fmt(state.totalLockedInGoals)} محجوزة في الحصالة • المتاح للصرف ${fmt(state.availableForDisplay)}'
                                : 'كله متاح للصرف'),
                        style: TextStyle(fontSize: 12, color: theme.colorScheme.onSurfaceVariant),
                      ),
                      if (state.overReserveForDisplay > 0) ...[
                        const SizedBox(height: 10),
                        NegativeBalanceNotice(
                          over: state.overReserveForDisplay,
                          lockedText: fmt(state.totalLockedInGoals),
                          moneyText: fmt(state.totalMoney),
                          overText: fmt(state.overReserveForDisplay),
                          fromGoalReserve: state.totalLockedInGoals > 0,
                        ),
                        // سؤال ميرا الواحد عن آخر حركة خصم: إزاي ده حصل.
                        if (state.transactions
                            .where((t) => t.type == TransactionType.expense)
                            .isNotEmpty)
                          NegativeBalanceAskCard(
                            tx: state.transactions
                                .firstWhere((t) => t.type == TransactionType.expense),
                            currency: state.profile.currency,
                            onEdit: () {
                              final tx = state.transactions.firstWhere(
                                  (t) => t.type == TransactionType.expense);
                              _showTxActions(context, notifier, tx,
                                  state.profile.currency);
                            },
                            onSaveReason: (reason) {
                              final tx = state.transactions.firstWhere(
                                  (t) => t.type == TransactionType.expense);
                              final desc = tx.description.trim();
                              notifier.updateTransaction(tx.id,
                                  description:
                                      desc.isEmpty ? reason : '$desc — $reason');
                            },
                            onRecordIncome: (amount, reason) {
                              notifier.addTransaction(
                                type: TransactionType.income,
                                amount: amount,
                                category: 'دخل',
                                description: reason.isEmpty
                                    ? 'دخل لتغطية السالب'
                                    : 'دخل: $reason',
                              );
                            },
                          ),
                      ],
                      const SizedBox(height: 16),
                      Row(
                        children: [
                          Expanded(
                            child: Container(
                              padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 12),
                              decoration: BoxDecoration(
                                color: theme.colorScheme.surfaceContainerHighest,
                                borderRadius: BorderRadius.circular(16),
                              ),
                              child: Column(
                                children: [
                                  Text('الالتزامات الجاية',
                                      style: TextStyle(fontSize: 11.5, color: theme.colorScheme.onSurfaceVariant)),
                                  const SizedBox(height: 4),
                                  Text(
                                    fmt(state.totalCommitments),
                                    style: TextStyle(
                                      fontSize: 16,
                                      fontWeight: FontWeight.w700,
                                      color: theme.colorScheme.onSurface,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Container(
                              padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 12),
                              decoration: BoxDecoration(
                                color: theme.colorScheme.surfaceContainerHighest,
                                borderRadius: BorderRadius.circular(16),
                              ),
                              child: Column(
                                children: [
                                  Text('الفايض الحقيقي',
                                      style: TextStyle(fontSize: 11.5, color: theme.colorScheme.onSurfaceVariant)),
                                  const SizedBox(height: 4),
                                  Text(
                                    fmt(state.realSurplus),
                                    style: TextStyle(
                                      fontSize: 16,
                                      fontWeight: FontWeight.w700,
                                      color: theme.colorScheme.onSurface,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),

                // Card Limits / Spending Limits with Striped Progress Bar
                Container(
                  padding: const EdgeInsets.all(18),
                  decoration: BoxDecoration(
                    color: theme.colorScheme.surface,
                    borderRadius: BorderRadius.circular(24),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: theme.brightness == Brightness.dark ? 0.2 : 0.03),
                        blurRadius: 14,
                        offset: const Offset(0, 6),
                      ),
                    ],
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'حد الصرف الشهري',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                          color: theme.colorScheme.onSurface,
                        ),
                      ),
                      const SizedBox(height: 14),
                      StripedProgressBar(progress: limitProgress),
                      const SizedBox(height: 10),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Flexible(
                            child: Text(
                              'صرفت لحد دلوقتي',
                              style: TextStyle(fontSize: 12, color: theme.colorScheme.onSurfaceVariant),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Flexible(
                            child: Text(
                              '${fmt(spentThisMonth)} / ${fmt(spendLimit)}',
                              style: TextStyle(
                                fontWeight: FontWeight.w700,
                                fontSize: 13,
                                color: theme.colorScheme.onSurface,
                              ),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      if (state.projects.isNotEmpty) ...[
                        GestureDetector(
                          onTap: () => Navigator.of(context).push(
                              MaterialPageRoute(builder: (_) => const FreelanceScreen())),
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                            decoration: BoxDecoration(
                              color: const Color(0xFF0EA5E9).withOpacity(0.10),
                              borderRadius: BorderRadius.circular(14),
                            ),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Flexible(
                                  child: Text(
                                    'شغل الفريلانس (${state.projects.length})',
                                    style: const TextStyle(
                                        fontWeight: FontWeight.w700, fontSize: 13.5, color: Color(0xFF0EA5E9)),
                                  ),
                                ),
                                const Icon(CupertinoIcons.chevron_left, size: 16, color: Color(0xFF0EA5E9)),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(height: 8),
                      ],
                      if (state.commitments.isNotEmpty) ...[
                        GestureDetector(
                          onTap: () => Navigator.of(context).push(
                              MaterialPageRoute(builder: (_) => const CommitmentsScreen())),
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                            decoration: BoxDecoration(
                              color: const Color(0xFF5856D6).withOpacity(0.10),
                              borderRadius: BorderRadius.circular(14),
                            ),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Flexible(
                                  child: Text(
                                    'شوف الجمعيات والأقساط (${state.commitments.length})',
                                    style: const TextStyle(
                                        fontWeight: FontWeight.w700, fontSize: 13.5, color: Color(0xFF5856D6)),
                                  ),
                                ),
                                const Icon(CupertinoIcons.chevron_left, size: 16, color: Color(0xFF5856D6)),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(height: 8),
                      ],
                      GestureDetector(
                        onTap: () => _showAddCommitmentDialog(context, ref),
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                          decoration: BoxDecoration(
                            color: theme.colorScheme.surfaceContainerHighest,
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Flexible(
                                child: Text(
                                  'ضيف قسط أو جمعية',
                                  style: TextStyle(
                                    fontWeight: FontWeight.w600,
                                    fontSize: 13.5,
                                    color: theme.colorScheme.onSurface,
                                  ),
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                              const SizedBox(width: 8),
                              Icon(CupertinoIcons.arrow_left, size: 17, color: theme.colorScheme.onSurface),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),

                // Transactions Section (matching "Transactions / Today / Yesterday" in reference)
                Container(
                  padding: const EdgeInsets.all(18),
                  decoration: BoxDecoration(
                    color: theme.colorScheme.surface,
                    borderRadius: BorderRadius.circular(24),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'العمليات',
                        style: TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w700,
                          color: theme.colorScheme.onSurface,
                        ),
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Text('الآخر', style: TextStyle(fontSize: 12, color: theme.colorScheme.onSurfaceVariant)),
                          const SizedBox(width: 8),
                          Expanded(child: Divider(color: theme.colorScheme.outlineVariant)),
                        ],
                      ),
                      const SizedBox(height: 8),
                      if (state.transactions.isEmpty)
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 24, horizontal: 16),
                          child: Center(
                            child: Column(
                              children: [
                                Icon(
                                  CupertinoIcons.creditcard,
                                  size: 36,
                                  color: theme.colorScheme.onSurfaceVariant.withValues(alpha: 0.5),
                                ),
                                const SizedBox(height: 8),
                                Text(
                                  'لسه مفيش معاملات',
                                  style: TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w600,
                                    color: theme.colorScheme.onSurface,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  'سجّل دخلك ومصاريفك وابدأ تتابع الفايض الحقيقي',
                                  style: TextStyle(fontSize: 12, color: theme.colorScheme.onSurfaceVariant),
                                  textAlign: TextAlign.center,
                                ),
                              ],
                            ),
                          ),
                        )
                      else
                        ...state.transactions.map((tx) {
                        final isIncome = tx.type == TransactionType.income;
                        return Padding(
                          padding: const EdgeInsets.symmetric(vertical: 8),
                          child: Row(
                            children: [
                              Container(
                                width: 40,
                                height: 40,
                                decoration: BoxDecoration(
                                  color: isIncome
                                      ? const Color(0xFFE8F8EE)
                                      : theme.colorScheme.surfaceContainerHighest,
                                  shape: BoxShape.circle,
                                ),
                                child: Icon(
                                  isIncome ? CupertinoIcons.arrow_down_left : CupertinoIcons.creditcard_fill,
                                  size: 18,
                                  color: isIncome ? const Color(0xFF34C759) : theme.colorScheme.onSurface,
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      tx.description,
                                      style: TextStyle(
                                        fontWeight: FontWeight.w700,
                                        color: theme.colorScheme.onSurface,
                                      ),
                                    ),
                                    Text(
                                      tx.category,
                                      style: TextStyle(fontSize: 11.5, color: theme.colorScheme.onSurfaceVariant),
                                    ),
                                  ],
                                ),
                              ),
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.end,
                                children: [
                                  Text(
                                    '${isIncome ? '+' : ''}${tx.amount.toStringAsFixed(0)} $cur',
                                    style: TextStyle(
                                      fontWeight: FontWeight.w700,
                                      color: isIncome ? const Color(0xFF34C759) : theme.colorScheme.onSurface,
                                    ),
                                  ),
                                  Text(
                                    '${tx.date.day}/${tx.date.month}',
                                    style: TextStyle(fontSize: 11, color: theme.colorScheme.onSurfaceVariant),
                                  ),
                                  GestureDetector(
                                    behavior: HitTestBehavior.opaque,
                                    onTap: () => _showTxActions(context, notifier, tx, cur),
                                    child: Padding(
                                      padding: const EdgeInsets.only(top: 2, left: 6),
                                      child: Icon(
                                        Icons.more_horiz,
                                        size: 18,
                                        color: theme.colorScheme.onSurfaceVariant,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        );
                      }),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
      bottomNavigationBar: const FekraBottomNav(currentIndex: 2),
    );
  }

  /// تعديل أو حذف عملية من سجل المحفظة. الحذف بيسأل الأول.
  void _showTxActions(
    BuildContext context,
    FekraNotifier notifier,
    FekraTransaction tx,
    String cur,
  ) {
    final isOpening = tx.category == 'رصيد افتتاحي';
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Material(
        color: Theme.of(ctx).colorScheme.surface,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
        child: SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 6),
                child: Text(
                  '${tx.description} · ${tx.amount.toStringAsFixed(0)} $cur',
                  style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
                ),
              ),
              ListTile(
                leading: const Icon(Icons.edit_outlined),
                title: const Text('تعديل العملية', style: TextStyle(fontFamily: 'Cairo')),
                onTap: () {
                  Navigator.pop(ctx);
                  _showEditTxDialog(context, notifier, tx, cur);
                },
              ),
              ListTile(
                leading: Icon(
                  Icons.delete_outline,
                  color: isOpening ? Theme.of(ctx).colorScheme.onSurfaceVariant : const Color(0xFFEF4444),
                ),
                title: Text(
                  isOpening ? 'الرصيد الافتتاحي بيتعدّل مش بيتمسح' : 'حذف العملية',
                  style: TextStyle(
                    fontFamily: 'Cairo',
                    color: isOpening ? Theme.of(ctx).colorScheme.onSurfaceVariant : const Color(0xFFEF4444),
                  ),
                ),
                subtitle: isOpening
                    ? const Text(
                        'لو الرقم غلط عدّله، عشان المحفظة متبقاش في حالة مكسورة',
                        style: TextStyle(fontFamily: 'Cairo', fontSize: 11),
                      )
                    : null,
                onTap: () {
                  Navigator.pop(ctx);
                  if (isOpening) return;
                  _confirmDeleteTx(context, notifier, tx);
                },
              ),
              const SizedBox(height: 8),
            ],
          ),
        ),
      ),
    );
  }

  void _confirmDeleteTx(BuildContext context, FekraNotifier notifier, FekraTransaction tx) {
    showCupertinoDialog<void>(
      context: context,
      builder: (ctx) => CupertinoAlertDialog(
        title: const Text('حذف العملية؟'),
        content: Text('${tx.description} · ${tx.amount.toStringAsFixed(0)}'),
        actions: [
          CupertinoDialogAction(onPressed: () => Navigator.pop(ctx), child: const Text('إلغاء')),
          CupertinoDialogAction(
            isDestructiveAction: true,
            onPressed: () {
              Navigator.pop(ctx);
              notifier.deleteTransaction(tx.id);
            },
            child: const Text('حذف'),
          ),
        ],
      ),
    );
  }

  void _showEditTxDialog(
    BuildContext context,
    FekraNotifier notifier,
    FekraTransaction tx,
    String cur,
  ) {
    final amountCtrl = TextEditingController(text: tx.amount.toStringAsFixed(0));
    final descCtrl = TextEditingController(text: tx.description);
    var type = tx.type;
    final isOpening = tx.category == 'رصيد افتتاحي';

    showCupertinoDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setLocal) => CupertinoAlertDialog(
          title: const Text('تعديل العملية'),
          content: Material(
            color: Colors.transparent,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const SizedBox(height: 10),
                CupertinoTextField(
                  controller: amountCtrl,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  placeholder: 'المبلغ ($cur)',
                  textAlign: TextAlign.right,
                ),
                const SizedBox(height: 8),
                CupertinoTextField(
                  controller: descCtrl,
                  placeholder: 'الوصف',
                  textAlign: TextAlign.right,
                ),
                if (!isOpening) ...[
                  const SizedBox(height: 8),
                  CupertinoSlidingSegmentedControl<TransactionType>(
                    groupValue: type,
                    children: const {
                      TransactionType.expense: Text('مصروف', style: TextStyle(fontSize: 12)),
                      TransactionType.income: Text('دخل', style: TextStyle(fontSize: 12)),
                    },
                    onValueChanged: (v) => setLocal(() => type = v ?? type),
                  ),
                ],
              ],
            ),
          ),
          actions: [
            CupertinoDialogAction(onPressed: () => Navigator.pop(ctx), child: const Text('إلغاء')),
            CupertinoDialogAction(
              isDefaultAction: true,
              onPressed: () {
                final amount = double.tryParse(amountCtrl.text.trim());
                Navigator.pop(ctx);
                notifier.updateTransaction(
                  tx.id,
                  amount: amount ?? tx.amount,
                  description: descCtrl.text.trim().isEmpty ? tx.description : descCtrl.text.trim(),
                  type: isOpening ? tx.type : type,
                );
              },
              child: const Text('حفظ'),
            ),
          ],
        ),
      ),
    );
  }

  void _showAddCommitmentDialog(BuildContext context, WidgetRef ref) {
    final titleCtrl = TextEditingController();
    final amountCtrl = TextEditingController();
    final monthsCtrl = TextEditingController(text: '10');
    CommitmentType type = CommitmentType.gameya;

    showCupertinoDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setState) => CupertinoAlertDialog(
          title: const Text('ضيف التزام / جمعية'),
          content: Material(
            color: Colors.transparent,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const SizedBox(height: 10),
                CupertinoTextField(controller: titleCtrl, placeholder: 'الاسم'),
                const SizedBox(height: 8),
                CupertinoTextField(
                  controller: amountCtrl,
                  keyboardType: TextInputType.number,
                  placeholder: 'القسط في الشهر',
                ),
                const SizedBox(height: 8),
                CupertinoTextField(
                  controller: monthsCtrl,
                  keyboardType: TextInputType.number,
                  placeholder: 'كام شهر',
                ),
                const SizedBox(height: 8),
                CupertinoSlidingSegmentedControl<CommitmentType>(
                  groupValue: type,
                  children: const {
                    CommitmentType.gameya: Text('جمعية', style: TextStyle(fontSize: 12)),
                    CommitmentType.installment: Text('قسط', style: TextStyle(fontSize: 12)),
                    CommitmentType.fixedBill: Text('فاتورة', style: TextStyle(fontSize: 12)),
                  },
                  onValueChanged: (v) => setState(() => type = v ?? CommitmentType.gameya),
                ),
              ],
            ),
          ),
          actions: [
            CupertinoDialogAction(onPressed: () => Navigator.pop(ctx), child: const Text('إلغاء')),
            CupertinoDialogAction(
              isDefaultAction: true,
              onPressed: () {
                final amt = double.tryParse(amountCtrl.text) ?? 0;
                final months = int.tryParse(monthsCtrl.text) ?? 6;
                if (titleCtrl.text.trim().isEmpty || amt <= 0) return;
                ref.read(fekraProvider.notifier).addCommitment(
                      title: titleCtrl.text.trim(),
                      type: type,
                      monthlyAmount: amt,
                      totalMonths: months,
                      dueDay: 1,
                    );
                Navigator.pop(ctx);
              },
              child: const Text('إضافة'),
            ),
          ],
        ),
      ),
    );
  }
}
