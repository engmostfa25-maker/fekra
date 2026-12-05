import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import '../models/fekra_models.dart';

/// One circle per month of a gam'eya / instalment plan. Paid months are
/// filled with the brand gradient and a check, the next month due has a ring,
/// the rest are muted.
class GameyaMonthsGrid extends StatelessWidget {
  final int total;
  final int paid;
  final double size;
  const GameyaMonthsGrid({Key? key, required this.total, required this.paid, this.size = 38})
      : super(key: key);

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final dark = theme.brightness == Brightness.dark;
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      alignment: WrapAlignment.start,
      children: [
        for (var i = 1; i <= total; i++) _circle(theme, dark, i),
      ],
    );
  }

  Widget _circle(ThemeData theme, bool dark, int month) {
    final isPaid = month <= paid;
    final isNext = month == paid + 1;
    final Widget child = isPaid
        ? const Icon(CupertinoIcons.checkmark_alt, color: Colors.white, size: 18)
        : Text('$month',
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w700,
              color: isNext
                  ? const Color(0xFF5856D6)
                  : theme.colorScheme.onSurfaceVariant.withOpacity(dark ? 0.8 : 0.7),
            ));
    return AnimatedContainer(
      duration: const Duration(milliseconds: 300),
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: isPaid
            ? const LinearGradient(
                colors: [Color(0xFF34C759), Color(0xFF00A86B)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight)
            : null,
        color: isPaid
            ? null
            : (isNext
                ? const Color(0xFF5856D6).withOpacity(dark ? 0.22 : 0.10)
                : theme.colorScheme.surfaceContainerHighest.withOpacity(dark ? 0.5 : 0.8)),
        border: isNext
            ? Border.all(color: const Color(0xFF5856D6), width: 2)
            : (isPaid ? null : Border.all(color: theme.colorScheme.outlineVariant)),
        boxShadow: isPaid
            ? [BoxShadow(color: const Color(0xFF34C759).withOpacity(0.28), blurRadius: 8, offset: const Offset(0, 3))]
            : null,
      ),
      child: child,
    );
  }
}

class GameyaCard extends StatelessWidget {
  final CommitmentItem item;
  final String currency;
  final VoidCallback? onPay;
  final VoidCallback? onUndo;
  final VoidCallback? onDelete;
  const GameyaCard({
    Key? key,
    required this.item,
    this.currency = 'جنيه',
    this.onPay,
    this.onUndo,
    this.onDelete,
  }) : super(key: key);

  String _n(double v) => v.round().toString().replaceAllMapped(RegExp(r'\B(?=(\d{3})+(?!\d))'), (m) => ',');

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final dark = theme.brightness == Brightness.dark;
    final done = !item.isActive;
    final label = item.type == CommitmentType.gameya
        ? 'جمعية'
        : (item.type == CommitmentType.installment ? 'قسط' : 'فاتورة');
    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(
            color: done ? const Color(0xFF34C759).withOpacity(0.6) : theme.colorScheme.outlineVariant),
        boxShadow: [
          BoxShadow(
              color: Colors.black.withOpacity(dark ? 0.25 : 0.04), blurRadius: 14, offset: const Offset(0, 4)),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
                decoration: BoxDecoration(
                  color: const Color(0xFF5856D6).withOpacity(0.12),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(label,
                    style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: Color(0xFF5856D6))),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(item.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: theme.colorScheme.onSurface)),
              ),
              if (onDelete != null)
                GestureDetector(
                  onTap: onDelete,
                  child: Icon(CupertinoIcons.trash, size: 18, color: theme.colorScheme.onSurfaceVariant),
                ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            '${_n(item.monthlyAmount)} $currency كل شهر • يوم ${item.dueDay}',
            style: TextStyle(fontSize: 12.5, color: theme.colorScheme.onSurfaceVariant),
          ),
          const SizedBox(height: 14),
          GameyaMonthsGrid(total: item.totalMonths, paid: item.paidMonths),
          const SizedBox(height: 14),
          ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: LinearProgressIndicator(
              value: item.totalMonths == 0 ? 0 : item.paidMonths / item.totalMonths,
              minHeight: 6,
              backgroundColor: theme.colorScheme.surfaceContainerHighest,
              valueColor: const AlwaysStoppedAnimation(Color(0xFF34C759)),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            done
                ? 'خلصت الجمعية، مبروك! دفعت ${_n(item.monthlyAmount * item.totalMonths)} $currency'
                : 'دفعت ${item.paidMonths} من ${item.totalMonths} شهور • فاضل ${_n(item.monthlyAmount * item.remainingMonths)} $currency',
            style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
                color: done ? const Color(0xFF00A86B) : theme.colorScheme.onSurfaceVariant),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              if (!done)
                Expanded(
                  child: GestureDetector(
                    onTap: onPay,
                    child: Container(
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(colors: [Color(0xFF007AFF), Color(0xFF5856D6)]),
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Text('سجلت دفعة شهر ${item.paidMonths + 1}',
                          style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 14)),
                    ),
                  ),
                ),
              if (item.paidMonths > 0) ...[
                if (!done) const SizedBox(width: 10),
                GestureDetector(
                  onTap: onUndo,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                    decoration: BoxDecoration(
                      color: theme.colorScheme.surfaceContainerHighest,
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Text('تراجع',
                        style: TextStyle(
                            fontWeight: FontWeight.w600, fontSize: 13.5, color: theme.colorScheme.onSurface)),
                  ),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }
}
