import 'package:flutter/material.dart';

import '../core/content/stage_vocabulary.dart';

/// اختيار المرحلة: نفس الشكل في التسجيل وفي السؤال المتأخر، عشان المستخدم
/// يشوف نفس الخيارات في نفس المكان من دماغه.
class StageChoiceChips extends StatelessWidget {
  final EducationStage value;
  final ValueChanged<EducationStage> onChanged;

  /// في التسجيل بنشرح كل مرحلة بسطر، وفي الكارت الصغير بنكتفي بالاسم.
  final bool showHints;
  final bool allowClear;

  const StageChoiceChips({
    Key? key,
    required this.value,
    required this.onChanged,
    this.showHints = true,
    this.allowClear = true,
  }) : super(key: key);

  static const List<EducationStage> stages = [
    EducationStage.school,
    EducationStage.university,
    EducationStage.graduate,
  ];

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: stages.map((stage) {
        final isSelected = value == stage;
        return InkWell(
          borderRadius: BorderRadius.circular(showHints ? 12 : 20),
          onTap: () => onChanged(
            isSelected && allowClear ? EducationStage.unknown : stage,
          ),
          child: Container(
            padding: EdgeInsets.symmetric(
              horizontal: showHints ? 14 : 12,
              vertical: showHints ? 9 : 6,
            ),
            decoration: BoxDecoration(
              color: isSelected
                  ? const Color(0xFF007AFF).withValues(alpha: 0.12)
                  : theme.colorScheme.surfaceContainerHighest,
              borderRadius: BorderRadius.circular(showHints ? 12 : 20),
              border: Border.all(
                color: isSelected ? const Color(0xFF007AFF) : theme.colorScheme.outlineVariant,
                width: isSelected ? 1.5 : 1.0,
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  stage.label,
                  style: TextStyle(
                    fontSize: showHints ? 13 : 12,
                    fontWeight: FontWeight.w700,
                    fontFamily: 'Cairo',
                    color: isSelected ? const Color(0xFF007AFF) : theme.colorScheme.onSurface,
                  ),
                ),
                if (showHints)
                  Text(
                    stage.hint,
                    style: TextStyle(fontSize: 10, color: theme.colorScheme.onSurfaceVariant),
                  ),
              ],
            ),
          ),
        );
      }).toList(),
    );
  }
}
