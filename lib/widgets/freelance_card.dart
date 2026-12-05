import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import '../models/fekra_models.dart';

/// Client project card: client, project, status, countdown to delivery and
/// how much was received versus what is left.
class FreelanceCard extends StatelessWidget {
  final FreelanceProject project;
  final DateTime now;
  final String currency;
  final VoidCallback? onPayment;
  final VoidCallback? onSetTotal;
  final VoidCallback? onDelivered;
  final VoidCallback? onReopen;
  final VoidCallback? onDelete;
  final bool showClient;

  const FreelanceCard({
    Key? key,
    this.showClient = true,
    required this.project,
    required this.now,
    this.currency = 'جنيه',
    this.onPayment,
    this.onSetTotal,
    this.onDelivered,
    this.onReopen,
    this.onDelete,
  }) : super(key: key);

  static const _blue = Color(0xFF0EA5E9);
  static const _green = Color(0xFF34C759);
  static const _red = Color(0xFFFF3B30);
  static const _amber = Color(0xFFFF9F0A);

  String _n(double v) => v.round().toString().replaceAllMapped(RegExp(r'\B(?=(\d{3})+(?!\d))'), (m) => ',');
  String _d(DateTime t) => '${t.day}/${t.month}';

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final dark = theme.brightness == Brightness.dark;
    final p = project;
    final days = p.daysLeft(now);
    final overdue = p.isOverdue(now);

    late final String status;
    late final Color statusColor;
    late final String countdown;
    if (p.delivered) {
      status = 'اتسلّم';
      statusColor = _green;
      countdown = 'اتسلّم';
    } else if (overdue) {
      status = 'متأخر';
      statusColor = _red;
      countdown = days == -1 ? 'متأخر يوم' : 'متأخر ${-days} أيام';
    } else {
      status = 'جاري';
      statusColor = days <= 1 ? _amber : _blue;
      countdown = days == 0 ? 'التسليم النهارده' : (days == 1 ? 'التسليم بكرة' : 'باقي $days أيام');
    }
    final initial = (showClient && p.client.trim().isNotEmpty ? p.client.trim() : p.title.trim()).characters.first;
    final progress = p.hasTotal ? (p.receivedAmount / p.totalAmount).clamp(0.0, 1.0) : 0.0;

    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: overdue ? _red.withOpacity(0.7) : theme.colorScheme.outlineVariant, width: overdue ? 1.6 : 1),
        boxShadow: [BoxShadow(color: Colors.black.withOpacity(dark ? 0.25 : 0.04), blurRadius: 14, offset: const Offset(0, 4))],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                width: 44,
                height: 44,
                alignment: Alignment.center,
                decoration: const BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: LinearGradient(colors: [Color(0xFF007AFF), Color(0xFF5856D6)]),
                ),
                child: Text(initial, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 18)),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(p.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: theme.colorScheme.onSurface)),
                    if (showClient) const SizedBox(height: 2),
                    if (showClient)
                      Text(p.client.isEmpty ? 'عميل غير محدد' : 'العميل: ${p.client}',
                        style: TextStyle(fontSize: 12.5, color: theme.colorScheme.onSurfaceVariant)),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(color: statusColor.withOpacity(0.14), borderRadius: BorderRadius.circular(10)),
                child: Text(status, style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: statusColor)),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(child: _info(theme, 'بدأ', _d(p.startDate), CupertinoIcons.play_circle)),
              const SizedBox(width: 8),
              Expanded(child: _info(theme, 'التسليم', _d(p.dueDate), CupertinoIcons.flag)),
              const SizedBox(width: 8),
              Expanded(child: _info(theme, 'العد التنازلي', countdown, CupertinoIcons.timer, color: statusColor)),
            ],
          ),
          const SizedBox(height: 14),
          if (p.hasTotal) ...[
            ClipRRect(
              borderRadius: BorderRadius.circular(6),
              child: LinearProgressIndicator(
                value: progress,
                minHeight: 8,
                backgroundColor: theme.colorScheme.surfaceContainerHighest,
                valueColor: AlwaysStoppedAnimation(p.fullyPaid ? _green : _blue),
              ),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: Text('استلمت ${_n(p.receivedAmount)} $currency',
                      style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: _green)),
                ),
                Text(p.fullyPaid ? 'مدفوع بالكامل' : 'المتبقي ${_n(p.remaining)} $currency',
                    style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: p.fullyPaid ? _green : theme.colorScheme.onSurface)),
              ],
            ),
            Padding(
              padding: const EdgeInsets.only(top: 2),
              child: Text('الإجمالي ${_n(p.totalAmount)} $currency',
                  style: TextStyle(fontSize: 11.5, color: theme.colorScheme.onSurfaceVariant)),
            ),
          ] else ...[
            Row(
              children: [
                Expanded(
                  child: Text('استلمت ${_n(p.receivedAmount)} $currency',
                      style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: _green)),
                ),
                GestureDetector(
                  onTap: onSetTotal,
                  child: const Text('حدد الإجمالي',
                      style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: _blue)),
                ),
              ],
            ),
          ],
          const SizedBox(height: 14),
          Row(
            children: [
              if (!p.delivered) ...[
                Expanded(
                  child: _btn(theme, 'استلمت دفعة', onPayment, filled: false),
                ),
                const SizedBox(width: 10),
                Expanded(child: _btn(theme, 'تم التسليم', onDelivered, filled: true)),
              ] else
                Expanded(child: _btn(theme, 'رجّع المشروع شغال', onReopen, filled: false)),
              if (onDelete != null) ...[
                const SizedBox(width: 10),
                GestureDetector(
                  onTap: onDelete,
                  child: Icon(CupertinoIcons.trash, size: 19, color: theme.colorScheme.onSurfaceVariant),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }

  Widget _info(ThemeData theme, String label, String value, IconData icon, {Color? color}) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 9),
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerHighest.withOpacity(0.55),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            Icon(icon, size: 12, color: color ?? theme.colorScheme.onSurfaceVariant),
            const SizedBox(width: 4),
            Flexible(
              child: Text(label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 10.5, color: theme.colorScheme.onSurfaceVariant)),
            ),
          ]),
          const SizedBox(height: 3),
          Text(value,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800, color: color ?? theme.colorScheme.onSurface)),
        ],
      ),
    );
  }

  Widget _btn(ThemeData theme, String text, VoidCallback? onTap, {required bool filled}) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 12),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          gradient: filled ? const LinearGradient(colors: [Color(0xFF007AFF), Color(0xFF5856D6)]) : null,
          color: filled ? null : theme.colorScheme.surfaceContainerHighest,
          borderRadius: BorderRadius.circular(14),
        ),
        child: Text(text,
            style: TextStyle(
                fontWeight: FontWeight.w700,
                fontSize: 13.5,
                color: filled ? Colors.white : theme.colorScheme.onSurface)),
      ),
    );
  }
}
