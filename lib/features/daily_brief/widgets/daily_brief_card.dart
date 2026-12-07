import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/content/stage_vocabulary.dart';
import '../../../providers/fekra_provider.dart';
import '../../muslim/providers/muslim_provider.dart';
import '../../voice_call/services/voice_call_reminder_service.dart';
import '../services/daily_brief_service.dart';

/// كارت موجز فكرة. النص كله متحسوب محلياً، وزرار واحد بيقراه بصوت.
class DailyBriefCard extends StatelessWidget {
  final DailyBrief brief;

  const DailyBriefCard({Key? key, required this.brief}) : super(key: key);

  static const _sectionIcons = <String, IconData>{
    'مواعيدك النهاردة': Icons.event_available_outlined,
    'تعارض في المواعيد': Icons.warning_amber_rounded,
    'فلوسك': Icons.account_balance_wallet_outlined,
    'مذاكرتك': Icons.menu_book_outlined,
    'حصصك ومذاكرتك': Icons.menu_book_outlined,
    'صلواتك': Icons.mosque_outlined,
  };

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: theme.colorScheme.outlineVariant),
      ),
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              const Icon(Icons.wb_sunny_outlined, size: 18, color: Color(0xFFF59E0B)),
              const SizedBox(width: 6),
              const Text(
                'موجز فكرة',
                style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, fontFamily: 'Cairo'),
              ),
              const Spacer(),
              Text(
                '${brief.forDate.day}/${brief.forDate.month}',
                style: TextStyle(fontSize: 11.5, color: theme.colorScheme.onSurfaceVariant),
              ),
            ],
          ),
          const SizedBox(height: 8),
          ...brief.sections.where((s) => !s.isEmpty).map((s) => _section(theme, s)),
          if (brief.priority.isNotEmpty) ...[
            const SizedBox(height: 6),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: const Color(0xFF007AFF).withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: const Color(0xFF007AFF).withValues(alpha: 0.35)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'أهم حاجة النهاردة',
                    style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: Color(0xFF007AFF), fontFamily: 'Cairo'),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    brief.priority,
                    style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700, fontFamily: 'Cairo'),
                  ),
                  if (brief.priorityReason.isNotEmpty)
                    Text(
                      brief.priorityReason,
                      style: TextStyle(fontSize: 10.5, color: theme.colorScheme.onSurfaceVariant),
                    ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: FilledButton.icon(
                  onPressed: () => VoiceCallReminderService.speakAssistantReply(brief.spokenText),
                  icon: const Icon(Icons.play_arrow_rounded, size: 18),
                  label: const Text(
                    'اسمعني',
                    style: TextStyle(fontFamily: 'Cairo', fontWeight: FontWeight.w700),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _section(ThemeData theme, BriefSection section) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                _sectionIcons[section.title] ?? Icons.circle_outlined,
                size: 14,
                color: section.title.contains('تعارض') ? const Color(0xFFEF4444) : theme.colorScheme.onSurfaceVariant,
              ),
              const SizedBox(width: 5),
              Text(
                section.title,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w800,
                  fontFamily: 'Cairo',
                  color: section.title.contains('تعارض') ? const Color(0xFFEF4444) : theme.colorScheme.onSurface,
                ),
              ),
            ],
          ),
          const SizedBox(height: 2),
          ...section.lines.map(
            (line) => Padding(
              padding: const EdgeInsets.only(right: 19, bottom: 1),
              child: Text(
                line,
                style: TextStyle(fontSize: 12, color: theme.colorScheme.onSurface.withValues(alpha: 0.85)),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// فتح الموجز في شيت من أي مكان (الإشعار أو زر في الشاشة).
class DailyBriefSheet {
  static Future<void> show(BuildContext context, WidgetRef ref) async {
    final state = ref.read(fekraProvider);
    final muslim = ref.read(muslimSettingsProvider);
    final brief = DailyBrief.build(
      state: state,
      now: DateTime.now(),
      muslimSettings: muslim,
      stage: educationStageFrom(state.profile.educationStage),
    );
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Directionality(
        textDirection: TextDirection.rtl,
        child: Padding(
          padding: EdgeInsets.only(
            left: 12,
            right: 12,
            bottom: MediaQuery.of(ctx).viewInsets.bottom + 16,
          ),
          child: SafeArea(child: DailyBriefCard(brief: brief)),
        ),
      ),
    );
  }
}
