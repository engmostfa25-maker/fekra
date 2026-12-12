import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../models/fekra_models.dart';
import '../providers/fekra_provider.dart';
import '../widgets/freelance_card.dart';

Future<double?> askFreelanceAmount(BuildContext context, String title, String hint) {
    final ctrl = TextEditingController();
    return showCupertinoDialog<double>(
      context: context,
      builder: (ctx) => CupertinoAlertDialog(
        title: Text(title),
        content: Padding(
          padding: const EdgeInsets.only(top: 12),
          child: CupertinoTextField(
            controller: ctrl,
            placeholder: hint,
            keyboardType: TextInputType.number,
            autofocus: true,
          ),
        ),
        actions: [
          CupertinoDialogAction(onPressed: () => Navigator.pop(ctx), child: const Text('إلغاء')),
          CupertinoDialogAction(
            isDefaultAction: true,
            onPressed: () => Navigator.pop(ctx, double.tryParse(ctrl.text.trim())),
            child: const Text('تأكيد'),
          ),
        ],
      ),
    );
}

const _gradient = LinearGradient(colors: [Color(0xFF007AFF), Color(0xFF5856D6)]);

String _money(double v) => '${v.round()}';

class FreelanceScreen extends ConsumerWidget {
  const FreelanceScreen({Key? key}) : super(key: key);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(fekraProvider);
    final groups = groupProjectsByClient(state.projects)
      ..sort((a, b) => b.openCount.compareTo(a.openCount));
    final open = state.projects.where((p) => !p.delivered).length;
    final receivable = state.projects.fold<double>(0, (s, p) => s + p.remaining);
    final theme = Theme.of(context);
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        appBar: AppBar(title: const Text('عملاء الفريلانس')),
        body: groups.isEmpty
            ? const Center(
                child: Padding(
                  padding: EdgeInsets.all(32),
                  child: Text(
                    'مفيش عملاء لسه.\nقول لفكرة: "أخدت مشروع من العميل أحمد واستلمت 2000 جنيه وهسلم بعد 3 أيام".',
                    textAlign: TextAlign.center,
                  ),
                ),
              )
            : ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: Text(
                      '${groups.length} عملاء • $open مشاريع شغالة${receivable > 0 ? ' • متبقي لك ${_money(receivable)} جنيه' : ''}',
                      style: TextStyle(fontSize: 13, color: theme.colorScheme.onSurfaceVariant),
                    ),
                  ),
                  for (final g in groups) FreelanceClientTile(group: g, onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => FreelanceClientScreen(clientName: g.name)),
                  )),
                ],
              ),
      ),
    );
  }
}

/// One client row: name, number of projects and the money totals.
class FreelanceClientTile extends StatelessWidget {
  final FreelanceClientGroup group;
  final VoidCallback? onTap;
  const FreelanceClientTile({Key? key, required this.group, this.onTap}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final g = group;
    final name = g.name.trim().isEmpty ? 'عميل غير محدد' : g.name;
    final progress = g.total > 0 ? (g.received / g.total).clamp(0.0, 1.0) : 0.0;
    final sub = theme.colorScheme.onSurfaceVariant;
    return GestureDetector(
      onTap: onTap,
      child: Container(
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: theme.colorScheme.surface,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: theme.colorScheme.outlineVariant),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(children: [
              Container(
                width: 44,
                height: 44,
                alignment: Alignment.center,
                decoration: const BoxDecoration(shape: BoxShape.circle, gradient: _gradient),
                child: Text(name.characters.first,
                    style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 18)),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(name, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
                  const SizedBox(height: 2),
                  Text('${g.projects.length} مشروع • ${g.openCount} شغال',
                      style: TextStyle(fontSize: 12.5, color: sub)),
                ]),
              ),
              Icon(Icons.chevron_left, color: sub),
            ]),
            const SizedBox(height: 12),
            ClipRRect(
              borderRadius: BorderRadius.circular(6),
              child: LinearProgressIndicator(value: progress, minHeight: 7),
            ),
            const SizedBox(height: 8),
            Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
              Text('استلمت ${_money(g.received)}',
                  style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: Color(0xFF22C55E))),
              Text(g.anyUnknownTotal ? 'فيه إجمالي ناقص' : 'المتبقي ${_money(g.remaining)}',
                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: g.anyUnknownTotal ? Colors.orange : null)),
            ]),
            if (g.total > 0)
              Padding(
                padding: const EdgeInsets.only(top: 2),
                child: Text('الإجمالي ${_money(g.total)} جنيه', style: TextStyle(fontSize: 12, color: sub)),
              ),
          ],
        ),
      ),
    );
  }
}

/// A client page: totals summary on top, one ticket (card) per project.
class FreelanceClientScreen extends ConsumerWidget {
  final String clientName;
  const FreelanceClientScreen({Key? key, required this.clientName}) : super(key: key);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(fekraProvider);
    final notifier = ref.read(fekraProvider.notifier);
    final now = DateTime.now();
    final list = state.projects.where((p) => sameClientName(p.client, clientName)).toList()
      ..sort((a, b) {
        if (a.delivered != b.delivered) return a.delivered ? 1 : -1;
        return a.dueDate.compareTo(b.dueDate);
      });
    final g = FreelanceClientGroup(clientName, list);
    return FreelanceClientView(
      group: g,
      now: now,
      onPayment: (p) async {
        final v = await askFreelanceAmount(context, 'دفعة جديدة لمشروع ${p.title}', 'المبلغ');
        if (v != null && v > 0) notifier.addProjectPayment(p.id, v);
      },
      onSetTotal: (p) async {
        final v = await askFreelanceAmount(context, 'إجمالي مبلغ ${p.title}', 'الإجمالي');
        if (v != null && v > 0) notifier.setProjectTotal(p.id, v);
      },
      onDelivered: (p) => notifier.setProjectDelivered(p.id, true),
      onReopen: (p) => notifier.setProjectDelivered(p.id, false),
      onDelete: (p) => showCupertinoDialog<void>(
        context: context,
        builder: (ctx) => CupertinoAlertDialog(
          title: Text('حذف ${p.title}؟'),
          content: const Text('الدخل المسجل من المشروع هيفضل في حساباتك.'),
          actions: [
            CupertinoDialogAction(onPressed: () => Navigator.pop(ctx), child: const Text('إلغاء')),
            CupertinoDialogAction(
              isDestructiveAction: true,
              onPressed: () {
                notifier.removeProject(p.id);
                Navigator.pop(ctx);
              },
              child: const Text('حذف'),
            ),
          ],
        ),
      ),
    );
  }
}

/// Pure view of a client page (also used by the preview renders).
class FreelanceClientView extends StatelessWidget {
  final FreelanceClientGroup group;
  final DateTime now;
  final void Function(FreelanceProject)? onPayment, onSetTotal, onDelivered, onReopen, onDelete;
  const FreelanceClientView({
    Key? key,
    required this.group,
    required this.now,
    this.onPayment,
    this.onSetTotal,
    this.onDelivered,
    this.onReopen,
    this.onDelete,
  }) : super(key: key);

  Widget _stat(BuildContext c, String label, String value, Color? color) {
    final t = Theme.of(c);
    return Expanded(
      child: Column(children: [
        Text(value, style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: color)),
        const SizedBox(height: 2),
        Text(label, style: TextStyle(fontSize: 12, color: t.colorScheme.onSurfaceVariant)),
      ]),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final g = group;
    final name = g.name.trim().isEmpty ? 'عميل غير محدد' : g.name;
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        appBar: AppBar(title: Text(name)),
        body: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Container(
              padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 8),
              decoration: BoxDecoration(
                color: theme.colorScheme.surface,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: theme.colorScheme.outlineVariant),
              ),
              child: Row(children: [
                _stat(context, 'الإجمالي', g.anyUnknownTotal && g.total == 0 ? '-' : _money(g.total), null),
                _stat(context, 'استلمت', _money(g.received), const Color(0xFF22C55E)),
                _stat(context, 'المتبقي', _money(g.remaining), g.remaining > 0 ? const Color(0xFFEF4444) : null),
              ]),
            ),
            if (g.anyUnknownTotal)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Text('بعض المشاريع ملهاش إجمالي محدد، فمش داخلة في الإجمالي والمتبقي.',
                    style: TextStyle(fontSize: 12, color: theme.colorScheme.onSurfaceVariant)),
              ),
            Padding(
              padding: const EdgeInsets.only(top: 16, bottom: 10),
              child: Text('المشاريع (${g.projects.length})',
                  style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800)),
            ),
            for (final p in g.projects)
              FreelanceCard(
                project: p,
                now: now,
                showClient: false,
                onPayment: onPayment == null ? null : () => onPayment!(p),
                onSetTotal: onSetTotal == null ? null : () => onSetTotal!(p),
                onDelivered: onDelivered == null ? null : () => onDelivered!(p),
                onReopen: onReopen == null ? null : () => onReopen!(p),
                onDelete: onDelete == null ? null : () => onDelete!(p),
              ),
          ],
        ),
      ),
    );
  }
}
