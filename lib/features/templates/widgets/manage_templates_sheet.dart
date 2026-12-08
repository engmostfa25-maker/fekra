import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../providers/fekra_provider.dart';
import '../template_models.dart';

/// مكان تعديل القوالب: نفس القايمة اللي فوق الفورم، بس هنا بتتسمّى وتتمسح.
Future<void> showManageTemplatesSheet(
  BuildContext context,
  TemplateKind kind,
) {
  return showCupertinoModalPopup<void>(
    context: context,
    builder: (ctx) => Material(
      color: Colors.transparent,
      child: Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.of(ctx).viewInsets.bottom),
        child: Container(
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 24),
          constraints: const BoxConstraints(maxHeight: 520),
          decoration: BoxDecoration(
            color: Theme.of(ctx).scaffoldBackgroundColor,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
          ),
          child: Consumer(
            builder: (context, ref, _) {
              final theme = Theme.of(context);
              final templates = [
                for (final t in ref.watch(fekraProvider).templates)
                  if (t.kind == kind) t
              ];
              return Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Center(
                    child: Container(
                      width: 36,
                      height: 5,
                      margin: const EdgeInsets.only(bottom: 12),
                      decoration: BoxDecoration(
                        color: const Color(0xFFC7C7CC),
                        borderRadius: BorderRadius.circular(3),
                      ),
                    ),
                  ),
                  Text(
                    'قوالبك',
                    style: TextStyle(
                      fontFamily: 'Cairo',
                      fontSize: 17,
                      fontWeight: FontWeight.w700,
                      color: theme.colorScheme.onSurface,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'دوس على القالب عشان تغيّر اسمه، أو على السلة عشان تمسحه.',
                    style: TextStyle(
                      fontFamily: 'Cairo',
                      fontSize: 12,
                      height: 1.5,
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 12),
                  if (templates.isEmpty)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 18),
                      child: Text(
                        'مفيش قوالب لسه. اكتب العملية عادي، وبعدها دوس «احفظ كقالب».',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontFamily: 'Cairo',
                          fontSize: 12.5,
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    )
                  else
                    Flexible(
                      child: ListView.separated(
                        shrinkWrap: true,
                        itemCount: templates.length,
                        separatorBuilder: (_, __) => const SizedBox(height: 8),
                        itemBuilder: (context, i) {
                          final t = templates[i];
                          return Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 12, vertical: 4),
                            decoration: BoxDecoration(
                              color: theme.colorScheme.surface,
                              borderRadius: BorderRadius.circular(14),
                              border:
                                  Border.all(color: theme.colorScheme.outlineVariant),
                            ),
                            child: Row(
                              children: [
                                Expanded(
                                  child: GestureDetector(
                                    behavior: HitTestBehavior.opaque,
                                    onTap: () => _rename(context, ref, t),
                                    child: Padding(
                                      padding:
                                          const EdgeInsets.symmetric(vertical: 12),
                                      child: Text(
                                        t.name,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          fontFamily: 'Cairo',
                                          fontSize: 13.5,
                                          fontWeight: FontWeight.w600,
                                          color: theme.colorScheme.onSurface,
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                                CupertinoButton(
                                  padding: EdgeInsets.zero,
                                  minimumSize: const Size(34, 34),
                                  onPressed: () => _confirmDelete(context, ref, t),
                                  child: const Icon(
                                    CupertinoIcons.delete,
                                    size: 18,
                                    color: Color(0xFFEF4444),
                                  ),
                                ),
                              ],
                            ),
                          );
                        },
                      ),
                    ),
                  const SizedBox(height: 12),
                  CupertinoButton(
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    color: theme.colorScheme.surfaceContainerHighest,
                    borderRadius: BorderRadius.circular(14),
                    onPressed: () => Navigator.pop(ctx),
                    child: Text(
                      'تمام',
                      style: TextStyle(
                        fontFamily: 'Cairo',
                        fontWeight: FontWeight.w600,
                        fontSize: 15,
                        color: theme.colorScheme.onSurface,
                      ),
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    ),
  );
}

Future<void> _rename(BuildContext context, WidgetRef ref, ItemTemplate t) async {
  final ctrl = TextEditingController(text: t.name);
  final name = await showCupertinoDialog<String>(
    context: context,
    builder: (ctx) => CupertinoAlertDialog(
      title: const Text('اسم القالب', style: TextStyle(fontFamily: 'Cairo')),
      content: Material(
        color: Colors.transparent,
        child: Padding(
          padding: const EdgeInsets.only(top: 10),
          child: CupertinoTextField(
            controller: ctrl,
            autofocus: true,
            style: const TextStyle(fontFamily: 'Cairo'),
          ),
        ),
      ),
      actions: [
        CupertinoDialogAction(
          onPressed: () => Navigator.pop(ctx),
          child: const Text('إلغاء', style: TextStyle(fontFamily: 'Cairo')),
        ),
        CupertinoDialogAction(
          isDefaultAction: true,
          onPressed: () => Navigator.pop(ctx, ctrl.text),
          child: const Text('احفظ', style: TextStyle(fontFamily: 'Cairo')),
        ),
      ],
    ),
  );
  if (name == null) return;
  ref.read(fekraProvider.notifier).renameTemplate(t.id, name);
}

Future<void> _confirmDelete(
  BuildContext context,
  WidgetRef ref,
  ItemTemplate t,
) async {
  final ok = await showCupertinoDialog<bool>(
    context: context,
    builder: (ctx) => CupertinoAlertDialog(
      title: const Text('تمسح القالب؟', style: TextStyle(fontFamily: 'Cairo')),
      content: Padding(
        padding: const EdgeInsets.only(top: 8),
        child: Text(
          '«${t.name}» هيتشال من القوالب. اللي اتسجل بالقالب قبل كده مش بيتأثر.',
          style: const TextStyle(fontFamily: 'Cairo', fontSize: 13),
        ),
      ),
      actions: [
        CupertinoDialogAction(
          onPressed: () => Navigator.pop(ctx, false),
          child: const Text('إلغاء', style: TextStyle(fontFamily: 'Cairo')),
        ),
        CupertinoDialogAction(
          isDestructiveAction: true,
          onPressed: () => Navigator.pop(ctx, true),
          child: const Text('امسح', style: TextStyle(fontFamily: 'Cairo')),
        ),
      ],
    ),
  );
  if (ok == true) {
    ref.read(fekraProvider.notifier).deleteTemplate(t.id);
  }
}
