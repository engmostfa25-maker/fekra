import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';

/// زرارين سريعين تحت أي سؤال تأكيد من ميرا: «أثبت» و«إلغاء».
///
/// قبل كده المستخدم كان لازم يكتب «أيوه» أو «لأ» عشان يكمّل أو يقفل. الزرارين
/// بيعملوا نفس الحاجة بالظبط، من غير كتابة ومن غير دور موديل.
class ConfirmActions extends StatelessWidget {
  const ConfirmActions({
    super.key,
    required this.onConfirm,
    required this.onCancel,
    this.resolved = false,
    this.resolvedLabel,
  });

  final VoidCallback onConfirm;
  final VoidCallback onCancel;

  /// بعد ما يختار، الزرارين بيفضلوا باهتين في مكانهم بدل ما يختفوا فجأة.
  final bool resolved;
  final String? resolvedLabel;

  @override
  Widget build(BuildContext context) {
    final faded = resolved ? 0.45 : 1.0;
    Widget button({
      required String label,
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
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 9),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(999),
                border: Border.all(
                  color: filled ? color : color.withValues(alpha: 0.45),
                ),
              ),
              child: Text(
                label,
                style: TextStyle(
                  fontFamily: 'Cairo',
                  fontSize: 13.5,
                  height: 1.2,
                  fontWeight: FontWeight.w700,
                  color: fg,
                ),
              ),
            ),
          ),
        ),
      );
    }

    if (resolved && (resolvedLabel ?? '').isNotEmpty) {
      return Padding(
        padding: const EdgeInsets.only(top: 8, right: 2),
        child: Text(
          resolvedLabel!,
          style: const TextStyle(
            fontFamily: 'Cairo',
            fontSize: 12,
            color: CupertinoGrey.text,
          ),
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          button(
            label: 'أثبت',
            color: const Color(0xFF4F46E5),
            filled: true,
            onTap: onConfirm,
          ),
          const SizedBox(width: 8),
          button(
            label: 'إلغاء',
            color: const Color(0xFF8A8A8E),
            onTap: onCancel,
          ),
        ],
      ),
    );
  }
}

/// لون الرمادي المستخدم في نص الحالة، مكتوب هنا عشان الملف يبقى مستقل.
class CupertinoGrey {
  static const Color text = Color(0xFF8A8A8E);
}
