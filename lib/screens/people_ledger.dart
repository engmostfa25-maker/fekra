import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../providers/fekra_provider.dart';
import '../widgets/fekra_shell.dart';
import '../features/people/contact_picker.dart';

class PeopleLedgerScreen extends ConsumerWidget {
  const PeopleLedgerScreen({Key? key}) : super(key: key);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(fekraProvider);
    final cur = state.profile.currency;
    final theme = Theme.of(context);

    return Scaffold(
      extendBody: true,
      backgroundColor: theme.scaffoldBackgroundColor,
      appBar: AppBar(
        title: const Text('دفتر الناس'),
        actions: [
          CupertinoButton(
            padding: const EdgeInsets.symmetric(horizontal: 10),
            onPressed: () => _showSplitBillDialog(context, ref),
            child: const Row(
              children: [
                Icon(CupertinoIcons.rectangle_split_3x1, size: 18),
                SizedBox(width: 4),
                Text('تقسيم فاتورة', style: TextStyle(fontSize: 13, fontFamily: 'Cairo')),
              ],
            ),
          ),
        ],
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 680),
          child: ListView(
            physics: const BouncingScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 100),
            children: [
              // Batch Settlement Card
              Container(
                margin: const EdgeInsets.only(bottom: 14),
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(colors: [Color(0xFF1C1C1E), Color(0xFF2C2C2E)]),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Expanded(
                          child: Text(
                            'التحصيل الجماعي (الفلوس اللي ليك بره)',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(color: Color(0xFFAEAEB2), fontSize: 12),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Flexible(
                          child: Text(
                            'موزعة على ${state.owedPeopleCount} أشخاص',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(color: Color(0xFF64D2FF), fontSize: 11.5),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      '${state.totalOwedToYou.toStringAsFixed(0)} $cur',
                      style: const TextStyle(color: Colors.white, fontSize: 24, fontWeight: FontWeight.w800),
                    ),
                    const SizedBox(height: 10),
                    CupertinoButton(
                      color: const Color(0xFF007AFF),
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      borderRadius: BorderRadius.circular(12),
                      minSize: 0,
                      onPressed: () {
                        final owed = state.people.where((p) => p.netBalance > 0).toList();
                        final summary = owed
                            .map((p) => '• ${p.name}: ${p.netBalance.toStringAsFixed(0)} $cur')
                            .join('\n');
                        showCupertinoDialog(
                          barrierDismissible: true,
                          context: context,
                          builder: (ctx) => CupertinoAlertDialog(
                            title: const Text('تذكير مجمع بالمستحقات'),
                            content: Text(
                              owed.isEmpty ? 'مفيش مستحقات دلوقتي.' : summary,
                              textAlign: TextAlign.right,
                            ),
                            actions: [
                              CupertinoDialogAction(
                                isDefaultAction: true,
                                onPressed: () {
                                  Navigator.pop(ctx);
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    const SnackBar(content: Text('تم إرسال تذكير التحصيل الجماعي')),
                                  );
                                },
                                child: const Text('إرسال تذكير للكل'),
                              ),
                            ],
                          ),
                        );
                      },
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const Icon(CupertinoIcons.bell_circle_fill, color: Colors.white, size: 17),
                          const SizedBox(width: 6),
                          // على ٣٢٠ بكسل النص والزر كانوا بيفيضوا ٢٦ بكسل،
                          // فالنص بيقصر بدل ما يخرج بره الزر.
                          Flexible(
                            child: Text(
                              'تذكير مجمع بالمستحقات',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(color: Colors.white, fontSize: 12.5, fontFamily: 'Cairo', fontWeight: FontWeight.w600),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              if (state.people.isEmpty)
                Container(
                  margin: const EdgeInsets.only(top: 14),
                  padding: const EdgeInsets.symmetric(vertical: 36, horizontal: 16),
                  decoration: BoxDecoration(
                    color: theme.colorScheme.surface,
                    borderRadius: BorderRadius.circular(18),
                  ),
                  child: Center(
                    child: Column(
                      children: [
                        Icon(
                          CupertinoIcons.person_2_square_stack,
                          size: 40,
                          color: theme.colorScheme.onSurfaceVariant.withValues(alpha: 0.5),
                        ),
                        const SizedBox(height: 10),
                        Text(
                          'دفتر الناس لسه فاضي',
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                            color: theme.colorScheme.onSurface,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'دوس على "+ شخص جديد" تحت، أو سجّل ديونك ومستحقاتك بالصوت',
                          style: TextStyle(fontSize: 12, color: theme.colorScheme.onSurfaceVariant),
                          textAlign: TextAlign.center,
                        ),
                      ],
                    ),
                  ),
                )
              else
                ...state.people.map((p) {
                final isPositive = p.netBalance > 0;
                final isZero = p.netBalance == 0;
                final statusColor = isZero
                    ? const Color(0xFF8E8E93)
                    : (isPositive ? const Color(0xFF34C759) : const Color(0xFFFF3B30));
                final statusLabel = isZero ? 'خالص' : (isPositive ? 'ليك عنده' : 'عليك ليه');

                return GestureDetector(
                  onTap: () => context.go('/person', extra: p.id),
                  child: Container(
                  margin: const EdgeInsets.only(bottom: 12),
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: theme.colorScheme.surface,
                    borderRadius: BorderRadius.circular(18),
                  ),
                  child: Column(
                    children: [
                      Row(
                        children: [
                          CircleAvatar(
                            backgroundColor: statusColor.withValues(alpha: 0.14),
                            child: Text(
                              p.name[0],
                              style: TextStyle(color: statusColor, fontWeight: FontWeight.bold),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  p.name,
                                  style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15, color: theme.colorScheme.onSurface),
                                ),
                                Text(
                                  '${p.relationTag} • ${p.phone}',
                                  style: TextStyle(fontSize: 12, color: theme.colorScheme.onSurfaceVariant),
                                ),
                              ],
                            ),
                          ),
                          // المبلغ والحالة في عمود بياخد عرضه الطبيعي، فلو الرقم
                          // طويل على شاشة ضيقة بيخرج بره الكارت. Flexible +
                          // ellipsis بيخلّيه يقصر بدل ما يتقطع.
                          Flexible(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.end,
                              children: [
                                Text(
                                  '${p.netBalance.abs().toStringAsFixed(0)} $cur',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontWeight: FontWeight.w700,
                                    fontSize: 16,
                                    color: statusColor,
                                  ),
                                ),
                                Text(
                                  statusLabel,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(fontSize: 11, color: statusColor),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      Divider(height: 20, color: theme.colorScheme.outlineVariant),
                      Row(
                        children: [
                          Expanded(
                            child: CupertinoButton(
                              color: theme.colorScheme.surfaceContainerHighest,
                              padding: const EdgeInsets.symmetric(vertical: 8),
                              minSize: 0,
                              onPressed: () => _showBalanceAdjust(context, ref, p.id, p.name, true),
                              child: const Text(
                                'سلفته (+)',
                                style: TextStyle(color: Color(0xFF007AFF), fontSize: 13, fontFamily: 'Cairo'),
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: CupertinoButton(
                              color: theme.colorScheme.surfaceContainerHighest,
                              padding: const EdgeInsets.symmetric(vertical: 8),
                              minSize: 0,
                              onPressed: () => _showBalanceAdjust(context, ref, p.id, p.name, false),
                              child: const Text(
                                'سداد / استلفت (-)',
                                style: TextStyle(color: Color(0xFFFF3B30), fontSize: 13, fontFamily: 'Cairo'),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                );
              }),
              const SizedBox(height: 8),
              CupertinoButton(
                color: const Color(0xFF007AFF),
                borderRadius: BorderRadius.circular(14),
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
                onPressed: () => _showAddPersonDialog(context, ref),
                child: const Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(CupertinoIcons.person_add_solid, color: Colors.white),
                    SizedBox(width: 8),
                    Flexible(
                      child: Text(
                        'إضافة شخص جديد',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(color: Colors.white, fontFamily: 'Cairo', fontWeight: FontWeight.w600),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
      bottomNavigationBar: const FekraBottomNav(currentIndex: 3),
    );
  }

  void _showBalanceAdjust(BuildContext context, WidgetRef ref, String personId, String name, bool isLent) {
    final amountCtrl = TextEditingController();
    final noteCtrl = TextEditingController();
    showCupertinoDialog(
      context: context,
      builder: (ctx) => CupertinoAlertDialog(
        title: Text(isLent ? 'تسجيل مبلغ لـ $name' : 'تسجيل سداد من $name'),
        content: Material(
          color: Colors.transparent,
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
              CupertinoTextField(controller: noteCtrl, placeholder: 'ملاحظة'),
            ],
          ),
        ),
        actions: [
          CupertinoDialogAction(onPressed: () => Navigator.pop(ctx), child: const Text('إلغاء')),
          CupertinoDialogAction(
            isDefaultAction: true,
            onPressed: () {
              final amt = double.tryParse(amountCtrl.text) ?? 0;
              if (amt <= 0) return;
              ref.read(fekraProvider.notifier).recordPersonDebt(
                    name: name,
                    amount: amt,
                    direction: isLent ? 'lent_to_them' : 'borrowed_from_them',
                    note: noteCtrl.text.trim().isEmpty
                        ? (isLent ? 'سلفته' : 'استلفت منه / سداد')
                        : noteCtrl.text.trim(),
                  );
              Navigator.pop(ctx);
            },
            child: const Text('حفظ'),
          ),
        ],
      ),
    );
  }

  void _showAddPersonDialog(BuildContext context, WidgetRef ref) {
    final nameCtrl = TextEditingController();
    final phoneCtrl = TextEditingController();
    showCupertinoDialog(
      context: context,
      builder: (ctx) => CupertinoAlertDialog(
        title: const Text('شخص جديد'),
        content: Material(
          color: Colors.transparent,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const SizedBox(height: 10),
              CupertinoTextField(controller: nameCtrl, placeholder: 'الاسم'),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: CupertinoTextField(
                        controller: phoneCtrl, placeholder: 'رقم الهاتف'),
                  ),
                  const SizedBox(width: 6),
                  CupertinoButton(
                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
                    minSize: 0,
                    onPressed: () async {
                      final picked = await pickContactFromDevice(ctx);
                      if (picked == null) return;
                      phoneCtrl.text = picked.phone;
                      // الاسم اللي كتبه بنفسه مبنلمسوش.
                      if (nameCtrl.text.trim().isEmpty && picked.name.isNotEmpty) {
                        nameCtrl.text = picked.name;
                      }
                    },
                    child: const Icon(CupertinoIcons.person_crop_circle_badge_plus,
                        size: 21, color: Color(0xFF007AFF)),
                  ),
                ],
              ),
            ],
          ),
        ),
        actions: [
          CupertinoDialogAction(onPressed: () => Navigator.pop(ctx), child: const Text('إلغاء')),
          CupertinoDialogAction(
            isDefaultAction: true,
            onPressed: () {
              if (nameCtrl.text.trim().isEmpty) return;
              ref.read(fekraProvider.notifier).addPerson(
                    name: nameCtrl.text.trim(),
                    phone: phoneCtrl.text.trim(),
                    relationTag: 'صديق',
                  );
              Navigator.pop(ctx);
            },
            child: const Text('إضافة'),
          ),
        ],
      ),
    );
  }

  void _showSplitBillDialog(BuildContext context, WidgetRef ref) {
    final people = ref.read(fekraProvider).people;
    final amountCtrl = TextEditingController();
    final descCtrl = TextEditingController(text: 'خروجة / عشاء');
    final selectedIds = <String>{};

    showCupertinoDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setState) => CupertinoAlertDialog(
          title: const Text('تقسيم فاتورة ذكي'),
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
                    placeholder: 'إجمالي الفاتورة',
                  ),
                  const SizedBox(height: 8),
                  CupertinoTextField(controller: descCtrl, placeholder: 'الوصف'),
                  const SizedBox(height: 10),
                  const Text('اختر المشاركين معك:', style: TextStyle(fontSize: 12)),
                  ...people.map((p) {
                    return CheckboxListTile(
                      dense: true,
                      title: Text(p.name, style: const TextStyle(fontSize: 13)),
                      value: selectedIds.contains(p.id),
                      onChanged: (v) {
                        setState(() {
                          if (v == true) {
                            selectedIds.add(p.id);
                          } else {
                            selectedIds.remove(p.id);
                          }
                        });
                      },
                    );
                  }),
                ],
              ),
            ),
          ),
          actions: [
            CupertinoDialogAction(onPressed: () => Navigator.pop(ctx), child: const Text('إلغاء')),
            CupertinoDialogAction(
              isDefaultAction: true,
              onPressed: () {
                final total = double.tryParse(amountCtrl.text) ?? 0;
                if (total <= 0 || selectedIds.isEmpty) return;
                ref.read(fekraProvider.notifier).splitBill(
                      totalAmount: total,
                      personIds: selectedIds.toList(),
                      description: descCtrl.text.trim(),
                    );
                Navigator.pop(ctx);
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('تم تقسيم الفاتورة وتحديث الحسابات')),
                );
              },
              child: const Text('تقسيم'),
            ),
          ],
        ),
      ),
    );
  }
}
