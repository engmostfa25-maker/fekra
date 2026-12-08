import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../providers/fekra_provider.dart';
import '../template_models.dart';
import 'manage_templates_sheet.dart';

/// صف القوالب اللي بيقعد فوق الفورم.
/// الدوسة بتملا الحقول بس؛ مفيش أي حفظ بيحصل من اللمسة دي.
/// لو مفيش قوالب من النوع ده، الصف بيختفي خالص.
class TemplatesRow extends ConsumerWidget {
  final TemplateKind kind;
  final ValueChanged<ItemTemplate> onPick;

  const TemplatesRow({super.key, required this.kind, required this.onPick});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final all = ref.watch(fekraProvider).templates;
    final templates = [for (final t in all) if (t.kind == kind) t];
    if (templates.isEmpty) return const SizedBox.shrink();

    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Text(
              'قوالب',
              style: TextStyle(
                fontFamily: 'Cairo',
                fontSize: 11.5,
                fontWeight: FontWeight.w700,
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            const Spacer(),
            GestureDetector(
              onTap: () => showManageTemplatesSheet(context, kind),
              behavior: HitTestBehavior.opaque,
              child: const Padding(
                padding: EdgeInsets.symmetric(horizontal: 2, vertical: 2),
                child: Text(
                  'تعديل',
                  style: TextStyle(
                    fontFamily: 'Cairo',
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                    color: Color(0xFF007AFF),
                  ),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        SizedBox(
          height: 34,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            padding: EdgeInsets.zero,
            itemCount: templates.length,
            separatorBuilder: (_, __) => const SizedBox(width: 8),
            itemBuilder: (ctx, i) {
              final t = templates[i];
              return GestureDetector(
                onTap: () => onPick(t),
                onLongPress: () => showManageTemplatesSheet(context, kind),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                  decoration: BoxDecoration(
                    color: theme.colorScheme.surface,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: theme.colorScheme.outlineVariant),
                  ),
                  child: Center(
                    child: Text(
                      t.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontFamily: 'Cairo',
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                        color: theme.colorScheme.onSurface,
                      ),
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}
