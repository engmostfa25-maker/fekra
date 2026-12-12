import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

/// شيت "احفظ كقالب": بياخد القيم اللي في الفورم دلوقتي،
/// ويسأل عن اسم — والاسم بيتكتب جاهز عشان المستخدم يوافق أو يعدّل.
/// بيرجع الاسم اللي اتكتب، أو null لو اتلغى.
Future<String?> showSaveTemplateSheet(
  BuildContext context, {
  required String defaultName,
  String hint = 'اسم القالب',
}) async {
  final ctrl = TextEditingController(text: defaultName);
  final theme = Theme.of(context);

  final name = await showCupertinoModalPopup<String>(
    context: context,
    builder: (ctx) => Material(
      color: Colors.transparent,
      child: Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.of(ctx).viewInsets.bottom),
        child: Container(
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 24),
          decoration: BoxDecoration(
            color: theme.scaffoldBackgroundColor,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
          ),
          child: Column(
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
                'احفظ كقالب',
                style: TextStyle(
                  fontFamily: 'Cairo',
                  fontSize: 17,
                  fontWeight: FontWeight.w700,
                  color: theme.colorScheme.onSurface,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'القالب بياخد القيم اللي في الفورم دلوقتي، وبعد كده دوسة واحدة بترجّعها.',
                style: TextStyle(
                  fontFamily: 'Cairo',
                  fontSize: 12,
                  height: 1.5,
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 12),
              CupertinoTextField(
                controller: ctrl,
                autofocus: true,
                placeholder: hint,
                padding: const EdgeInsets.all(14),
                style: TextStyle(
                  fontFamily: 'Cairo',
                  color: theme.colorScheme.onSurface,
                ),
                decoration: BoxDecoration(
                  color: theme.colorScheme.surface,
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  Expanded(
                    child: CupertinoButton(
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      color: theme.colorScheme.surfaceContainerHighest,
                      borderRadius: BorderRadius.circular(14),
                      onPressed: () => Navigator.pop(ctx),
                      child: Text(
                        'إلغاء',
                        style: TextStyle(
                          fontFamily: 'Cairo',
                          fontWeight: FontWeight.w600,
                          fontSize: 15,
                          color: theme.colorScheme.onSurface,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: CupertinoButton(
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      color: const Color(0xFF007AFF),
                      borderRadius: BorderRadius.circular(14),
                      onPressed: () => Navigator.pop(ctx, ctrl.text),
                      child: const Text(
                        'احفظ',
                        style: TextStyle(
                          fontFamily: 'Cairo',
                          fontWeight: FontWeight.w600,
                          fontSize: 15,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    ),
  );

  final trimmed = name?.trim() ?? '';
  return trimmed.isEmpty ? null : trimmed;
}
