import 'package:flutter/material.dart';
import '../../../core/theme/app_theme.dart';

/// تثبيت / تعديل / تأجيل تحت الاقتراح، في الشات نفسه.
///
/// الضغط على «تثبيت» بيثبت من غير دور كلام ولا نداء موديل: نفس مسار
/// «أيوه» اللي موجود. «تعديل» بيفتح شيت الوقت وهو مليان باللي اتقال.
/// «تأجيل» بيأجّل، ولو الاقتراح مالوش وقت بيسأل عن الوقت بس.
class ConfirmChips extends StatelessWidget {
  const ConfirmChips({
    super.key,
    required this.onConfirm,
    required this.onEdit,
    required this.onLater,
    this.resolved = false,
    this.resolvedLabel,
  });

  final VoidCallback onConfirm;
  final VoidCallback onEdit;
  final VoidCallback onLater;

  /// بعد ما اتحسم: الشيبس بتفضل في مكانها باهتة، مش بتختفي فجأة.
  final bool resolved;
  final String? resolvedLabel;

  @override
  Widget build(BuildContext context) {
    final faded = resolved ? 0.45 : 1.0;
    Widget chip({
      required String label,
      required IconData icon,
      required Color color,
      required VoidCallback onTap,
      bool filled = false,
    }) {
      final fg = filled ? AppTheme.labelOnFill(color) : color;
      return Opacity(
        opacity: faded,
        child: Material(
          color: filled ? color : Colors.transparent,
          borderRadius: BorderRadius.circular(999),
          child: InkWell(
            borderRadius: BorderRadius.circular(999),
            onTap: resolved ? null : onTap,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(999),
                border: Border.all(
                  color: filled ? color : color.withValues(alpha: 0.45),
                ),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(icon, size: 16, color: fg),
                  const SizedBox(width: 6),
                  Text(
                    label,
                    style: TextStyle(
                      fontFamily: 'Cairo',
                      fontSize: 13,
                      height: 1.2,
                      fontWeight: FontWeight.w600,
                      color: fg,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: Wrap(
        spacing: 8,
        runSpacing: 8,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          chip(
            label: 'تثبيت',
            icon: Icons.check_rounded,
            color: AppTheme.accentGreen,
            onTap: onConfirm,
            filled: true,
          ),
          chip(
            label: 'تعديل',
            icon: Icons.edit_outlined,
            color: AppTheme.primaryBlue,
            onTap: onEdit,
          ),
          chip(
            label: 'تأجيل',
            icon: Icons.schedule_rounded,
            color: AppTheme.accentOrange,
            onTap: onLater,
          ),
          if (resolved && resolvedLabel != null)
            Padding(
              padding: const EdgeInsets.only(right: 2),
              child: Text(
                resolvedLabel!,
                style: const TextStyle(
                  fontFamily: 'Cairo',
                  fontSize: 12,
                  color: AppTheme.lightOnSurfaceVariant,
                ),
              ),
            ),
        ],
      ),
    );
  }
}
