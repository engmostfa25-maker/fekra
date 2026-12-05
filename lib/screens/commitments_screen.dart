import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../providers/fekra_provider.dart';
import '../widgets/gameya_card.dart';

class CommitmentsScreen extends ConsumerWidget {
  const CommitmentsScreen({Key? key}) : super(key: key);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(fekraProvider);
    final notifier = ref.read(fekraProvider.notifier);
    final list = state.commitments;
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        appBar: AppBar(title: const Text('الجمعيات والأقساط')),
        body: list.isEmpty
            ? const Center(
                child: Padding(
                  padding: EdgeInsets.all(32),
                  child: Text(
                    'مفيش جمعيات أو أقساط لسه.\nقول لفكرة: «جمعية 5000 جنيه 10 شهور».',
                    textAlign: TextAlign.center,
                  ),
                ),
              )
            : ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  for (final c in list)
                    GameyaCard(
                      item: c,
                      currency: 'جنيه',
                      onPay: () => notifier.markCommitmentPaid(c.id),
                      onUndo: () => notifier.undoCommitmentPayment(c.id),
                      onDelete: () => showCupertinoDialog<void>(
                        context: context,
                        builder: (ctx) => CupertinoAlertDialog(
                          title: Text('حذف ${c.title}؟'),
                          actions: [
                            CupertinoDialogAction(
                                onPressed: () => Navigator.pop(ctx), child: const Text('إلغاء')),
                            CupertinoDialogAction(
                              isDestructiveAction: true,
                              onPressed: () {
                                notifier.removeCommitment(c.id);
                                Navigator.pop(ctx);
                              },
                              child: const Text('حذف'),
                            ),
                          ],
                        ),
                      ),
                    ),
                ],
              ),
      ),
    );
  }
}
