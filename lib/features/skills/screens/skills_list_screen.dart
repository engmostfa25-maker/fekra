import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../database/app_database.dart';
import '../models/skill_roadmap_models.dart';
import '../services/skill_roadmap_service.dart';
import '../widgets/skill_setup_wizard_sheet.dart';

class SkillsListScreen extends ConsumerWidget {
  const SkillsListScreen({Key? key}) : super(key: key);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final db = ref.watch(appDatabaseProvider);

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      appBar: AppBar(
        title: const Text('المسارات المهنية والمهارات'),
        centerTitle: true,
        leadingWidth: 104,
        leading: CupertinoButton(
          padding: const EdgeInsets.symmetric(horizontal: 8),
          onPressed: () {
            if (context.canPop()) {
              context.pop();
            } else {
              context.go('/student-hub');
            }
          },
          child: const Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(CupertinoIcons.back, color: Color(0xFF6366F1), size: 22),
              Flexible(
                child: Text(
                  'رجوع',
                  style: TextStyle(color: Color(0xFF6366F1), fontSize: 14, fontFamily: 'Cairo'),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
        ),
        actions: [
          IconButton(
            icon: const Icon(CupertinoIcons.add_circled_solid, color: Color(0xFF6366F1), size: 26),
            tooltip: 'إضافة مهارة جديدة',
            onPressed: () => SkillSetupWizardSheet.show(context),
          ),
        ],
      ),
      body: StreamBuilder<List<SkillRoadmapData>>(
        stream: db.watchAllRoadmaps(),
        builder: (context, snapshot) {
          final roadmaps = snapshot.data ?? [];

          return Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 720),
              child: ListView(
                physics: const BouncingScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 40),
                children: [
                  // Create New Roadmap Banner
                  _buildNewRoadmapBanner(context, theme, isDark),
                  const SizedBox(height: 20),

                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Flexible(
                        child: Text(
                          'خططك التعليمية النشطة 📚',
                          style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, fontFamily: 'Cairo'),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        '${roadmaps.length} مسار',
                        style: TextStyle(fontSize: 12, color: theme.colorScheme.onSurfaceVariant, fontFamily: 'Cairo'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),

                  if (roadmaps.isEmpty)
                    _buildEmptyState(context, theme, isDark)
                  else
                    for (final r in roadmaps)
                      _buildRoadmapCard(context, ref, theme, isDark, r),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildNewRoadmapBanner(BuildContext context, ThemeData theme, bool isDark) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: isDark
              ? [const Color(0xFF1E1B4B), const Color(0xFF312E81)]
              : [const Color(0xFF4F46E5), const Color(0xFF6366F1)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(22),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF6366F1).withValues(alpha: isDark ? 0.35 : 0.2),
            blurRadius: 20,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Row(
                  children: [
                    Icon(CupertinoIcons.sparkles, color: Color(0xFFFBBF24), size: 18),
                    SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        'توليد خارطة مهارة جديدة بالذكاء الاصطناعي',
                        style: TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 14, fontFamily: 'Cairo'),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  'اختر أي مهارة ترغب في تعلمها وسيقوم Gemini 2.5 Flash ببناء منهج عملي وتطبيقات أسبوعية وجدولتها في يومك.',
                  style: TextStyle(color: Colors.white.withValues(alpha: 0.85), fontSize: 11.5, fontFamily: 'Cairo'),
                ),
                const SizedBox(height: 14),
                ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.white,
                    foregroundColor: const Color(0xFF4F46E5),
                    elevation: 0,
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                  onPressed: () => SkillSetupWizardSheet.show(context),
                  icon: const Icon(CupertinoIcons.add, size: 16),
                  label: const Text(
                    'ابدأ خطة جديدة الآن',
                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12, fontFamily: 'Cairo'),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildRoadmapCard(BuildContext context, WidgetRef ref, ThemeData theme, bool isDark, SkillRoadmapData r) {
    final progress = r.progressPercent;
    final isDone = progress >= 100.0;

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: isDone ? const Color(0xFF10B981) : theme.colorScheme.outlineVariant,
        ),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: () async {
          final db = ref.read(appDatabaseProvider);
          final stepsData = await db.getStepsForRoadmap(r.id);
          final steps = stepsData.map((s) => SkillStepItem.fromDrift(s)).toList();
          final roadmap = SkillRoadmapItem.fromDrift(r, steps: steps);
          if (context.mounted) {
            context.push('/skills/detail', extra: roadmap);
          }
        },
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: isDone
                          ? const Color(0xFF10B981).withValues(alpha: 0.15)
                          : const Color(0xFF6366F1).withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Icon(
                      isDone ? CupertinoIcons.checkmark_seal_fill : CupertinoIcons.flame_fill,
                      color: isDone ? const Color(0xFF10B981) : const Color(0xFF6366F1),
                      size: 22,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          r.skillTitle,
                          style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15, fontFamily: 'Cairo'),
                        ),
                        Text(
                          '${r.targetWeeks} أسابيع • ${r.dailyMinutes} دقيقة يومياً • ${r.currentLevel == 'beginner' ? 'مبتدئ' : 'متوسط'}',
                          style: TextStyle(fontSize: 11, color: theme.colorScheme.onSurfaceVariant, fontFamily: 'Cairo'),
                        ),
                      ],
                    ),
                  ),
                  PopupMenuButton<String>(
                    icon: Icon(CupertinoIcons.ellipsis_vertical, color: theme.colorScheme.onSurfaceVariant, size: 18),
                    onSelected: (val) async {
                      if (val == 'delete') {
                        final confirm = await showCupertinoDialog<bool>(
                          context: context,
                          builder: (ctx) => CupertinoAlertDialog(
                            title: const Text('حذف الخطة التعليمية'),
                            content: Text('هل تريد بالتأكيد حذف مسار "${r.skillTitle}" وجلساته المجدولة؟'),
                            actions: [
                              CupertinoDialogAction(onPressed: () => Navigator.pop(ctx, false), child: const Text('إلغاء')),
                              CupertinoDialogAction(
                                isDestructiveAction: true,
                                onPressed: () => Navigator.pop(ctx, true),
                                child: const Text('حذف'),
                              ),
                            ],
                          ),
                        );
                        if (confirm == true) {
                          final service = SkillRoadmapService(supabase: Supabase.instance.client, db: ref.read(appDatabaseProvider));
                          await service.deleteRoadmap(r.id);
                        }
                      }
                    },
                    itemBuilder: (_) => [
                      const PopupMenuItem(
                        value: 'delete',
                        child: Row(
                          children: [
                            Icon(CupertinoIcons.trash, color: Color(0xFFEF4444), size: 18),
                            SizedBox(width: 8),
                            Text('حذف الخطة', style: TextStyle(color: Color(0xFFEF4444), fontFamily: 'Cairo', fontSize: 13)),
                          ],
                        ),
                      ),
                    ],
                  ),
                ],
              ),
              const SizedBox(height: 14),
              // Progress Bar
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    isDone ? 'اكتمل المسار بنجاح! 🎉' : 'نسبة الإنجاز',
                    style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: theme.colorScheme.onSurfaceVariant, fontFamily: 'Cairo'),
                  ),
                  Text(
                    '${progress.toStringAsFixed(0)}%',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                      color: isDone ? const Color(0xFF10B981) : const Color(0xFF6366F1),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              ClipRRect(
                borderRadius: BorderRadius.circular(6),
                child: LinearProgressIndicator(
                  value: (progress / 100.0).clamp(0.0, 1.0),
                  minHeight: 6,
                  backgroundColor: theme.colorScheme.outlineVariant,
                  valueColor: AlwaysStoppedAnimation<Color>(
                    isDone ? const Color(0xFF10B981) : const Color(0xFF6366F1),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildEmptyState(BuildContext context, ThemeData theme, bool isDark) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 40, horizontal: 20),
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: theme.colorScheme.outlineVariant),
      ),
      child: Column(
        children: [
          const Icon(CupertinoIcons.square_stack_3d_up_slash, size: 48, color: Color(0xFF6366F1)),
          const SizedBox(height: 14),
          const Text(
            'لا توجد مسارات مهارات مضافة حتى الآن',
            style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15, fontFamily: 'Cairo'),
          ),
          const SizedBox(height: 6),
          Text(
            'اضغط على زر التوليد بالأعلى أو اطلب صوتياً بالضغط على زر المايك: "عايز أتعلم برمجة Flutter"',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 12, color: theme.colorScheme.onSurfaceVariant, fontFamily: 'Cairo'),
          ),
        ],
      ),
    );
  }
}
