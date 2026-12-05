import '../widgets/roadmap_tree.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../database/app_database.dart';
import '../models/skill_roadmap_models.dart';
import '../services/skill_roadmap_service.dart';

class SkillRoadmapDetailScreen extends ConsumerStatefulWidget {
  final SkillRoadmapItem roadmap;

  const SkillRoadmapDetailScreen({Key? key, required this.roadmap}) : super(key: key);

  @override
  ConsumerState<SkillRoadmapDetailScreen> createState() => _SkillRoadmapDetailScreenState();
}

class _SkillRoadmapDetailScreenState extends ConsumerState<SkillRoadmapDetailScreen> {
  late SkillRoadmapItem _roadmap;
  late List<SkillStepItem> _steps;
  bool _treeView = true;

  @override
  void initState() {
    super.initState();
    _roadmap = widget.roadmap;
    _steps = List.from(widget.roadmap.steps);
    _reloadStepsFromDb();
  }

  Future<void> _reloadStepsFromDb() async {
    final db = ref.read(appDatabaseProvider);
    final rawSteps = await db.getStepsForRoadmap(_roadmap.id);
    if (rawSteps.isNotEmpty && mounted) {
      setState(() {
        _steps = rawSteps.map((d) => SkillStepItem.fromDrift(d)).toList();
        _roadmap = _roadmap.copyWith(steps: _steps);
      });
    }
  }

  Future<void> _toggleStep(SkillStepItem step) async {
    final newStatus = !step.isCompleted;
    HapticFeedback.selectionClick();

    setState(() {
      final idx = _steps.indexWhere((s) => s.id == step.id);
      if (idx != -1) {
        _steps[idx] = step.copyWith(isCompleted: newStatus);
        _roadmap = _roadmap.copyWith(steps: _steps);
      }
    });

    final db = ref.read(appDatabaseProvider);
    final service = SkillRoadmapService(supabase: Supabase.instance.client, db: db);
    await service.toggleStepCompletion(
      roadmapId: _roadmap.id,
      stepId: step.id,
      isCompleted: newStatus,
      scheduledEventId: step.scheduledEventId,
    );
  }

  Future<void> _openResourceUrl(String url) async {
    try {
      final uri = Uri.parse(url);
      if (await canLaunchUrl(uri)) {
        await launchUrl(uri, mode: LaunchMode.externalApplication);
      } else {
        await launchUrl(uri, mode: LaunchMode.platformDefault);
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('تعذر فتح الرابط تلقائياً: $e', style: const TextStyle(fontFamily: 'Cairo')),
            backgroundColor: const Color(0xFFEF4444),
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    final completedCount = _steps.where((s) => s.isCompleted).length;
    final totalCount = _steps.isNotEmpty ? _steps.length : 1;
    final progressVal = (completedCount / totalCount);

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      appBar: AppBar(
        title: Text(
          _roadmap.skillTitle,
          style: const TextStyle(fontFamily: 'Cairo', fontWeight: FontWeight.bold, fontSize: 16),
        ),
        centerTitle: true,
        leadingWidth: 104,
        leading: CupertinoButton(
          padding: const EdgeInsets.symmetric(horizontal: 10),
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
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(color: Color(0xFF6366F1), fontSize: 14, fontFamily: 'Cairo'),
                ),
              ),
            ],
          ),
        ),
        actions: [
          IconButton(
            icon: const Icon(CupertinoIcons.share),
            onPressed: () {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('تم نسخ ملخص الخطة لمشاركته مع زملائك')),
              );
            },
          ),
        ],
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 720),
          child: ListView(
            physics: const BouncingScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 40),
            children: [
              // Hero Progress Card
              _buildProgressHeroCard(theme, isDark, progressVal, completedCount, totalCount),
              const SizedBox(height: 16),

              // Overview Banner
              _buildMetaBanner(theme, isDark),
              const SizedBox(height: 20),

              // Section Title
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Flexible(
                    child: Text(
                      'المنهج العملي الأسبوعي 🗺️',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, fontFamily: 'Cairo'),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    '${_roadmap.targetWeeks} أسابيع',
                    style: TextStyle(fontSize: 12, color: theme.colorScheme.onSurfaceVariant, fontFamily: 'Cairo'),
                  ),
                ],
              ),
              const SizedBox(height: 12),

              Align(
                alignment: Alignment.centerRight,
                child: CupertinoSlidingSegmentedControl<bool>(
                  groupValue: _treeView,
                  children: const {
                    true: Padding(padding: EdgeInsets.symmetric(horizontal: 14), child: Text('خريطة', style: TextStyle(fontSize: 12.5))),
                    false: Padding(padding: EdgeInsets.symmetric(horizontal: 14), child: Text('قائمة', style: TextStyle(fontSize: 12.5))),
                  },
                  onValueChanged: (v) => setState(() => _treeView = v ?? true),
                ),
              ),
              const SizedBox(height: 14),
              if (_treeView)
                RoadmapTree(steps: _steps, weeks: _roadmap.targetWeeks, onToggle: _toggleStep)
              else ...[
                // Weekly Expandable Accordions
                for (int w = 1; w <= _roadmap.targetWeeks; w++)
                  _buildWeekCard(theme, isDark, w),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildProgressHeroCard(ThemeData theme, bool isDark, double progress, int completed, int total) {
    final pctString = (progress * 100).toStringAsFixed(0);

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: isDark
              ? [const Color(0xFF1E1B4B), const Color(0xFF312E81)]
              : [const Color(0xFF4F46E5), const Color(0xFF6366F1)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(24),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF6366F1).withValues(alpha: isDark ? 0.35 : 0.25),
            blurRadius: 20,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.18),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: const Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(CupertinoIcons.flame_fill, color: Color(0xFFFBBF24), size: 14),
                          SizedBox(width: 4),
                          Flexible(
                            child: Text(
                              'خطة نشطة • استمرارية 3 أيام',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.bold, fontFamily: 'Cairo'),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 10),
                    Text(
                      _roadmap.skillTitle,
                      style: const TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w800, fontFamily: 'Cairo'),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'أنجزت $completed من أصل $total خطوة تعليمية',
                      style: TextStyle(color: Colors.white.withValues(alpha: 0.85), fontSize: 12, fontFamily: 'Cairo'),
                    ),
                  ],
                ),
              ),
              // Percentage Ring / Badge
              Container(
                width: 72,
                height: 72,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: Colors.white.withValues(alpha: 0.15),
                  border: Border.all(color: Colors.white.withValues(alpha: 0.3), width: 3),
                ),
                child: Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        '$pctString%',
                        style: const TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w900),
                      ),
                      const Text(
                        'إنجاز',
                        style: TextStyle(color: Colors.white70, fontSize: 10, fontFamily: 'Cairo'),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          // Progress Bar
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: LinearProgressIndicator(
              value: progress,
              minHeight: 7,
              backgroundColor: Colors.white.withValues(alpha: 0.2),
              valueColor: const AlwaysStoppedAnimation<Color>(Color(0xFF34D399)),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMetaBanner(ThemeData theme, bool isDark) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: theme.colorScheme.outlineVariant),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceAround,
        children: [
          Flexible(
            child: _buildMetaItem(
              icon: CupertinoIcons.time,
              label: 'الوقت اليومي',
              value: '${_roadmap.dailyMinutes} دقيقة',
              color: const Color(0xFF6366F1),
            ),
          ),
          Container(width: 1, height: 28, color: theme.colorScheme.outlineVariant),
          Flexible(
            child: _buildMetaItem(
              icon: CupertinoIcons.chart_bar_alt_fill,
              label: 'المستوى',
              value: _roadmap.currentLevel == 'beginner' ? 'مبتدئ' : (_roadmap.currentLevel == 'intermediate' ? 'متوسط' : 'متقدم'),
              color: const Color(0xFF10B981),
            ),
          ),
          Container(width: 1, height: 28, color: theme.colorScheme.outlineVariant),
          Flexible(
            child: _buildMetaItem(
              icon: CupertinoIcons.bell_fill,
              label: 'التنبيه',
              value: 'مكالمة رنين 📞',
              color: const Color(0xFFF59E0B),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMetaItem({required IconData icon, required String label, required String value, required Color color}) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 16, color: color),
        const SizedBox(width: 4),
        Flexible(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 10, color: Color(0xFF9CA3AF), fontFamily: 'Cairo')),
              Text(value, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.bold, fontFamily: 'Cairo')),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildWeekCard(ThemeData theme, bool isDark, int weekNumber) {
    final weekSteps = _steps.where((s) => s.weekNumber == weekNumber).toList();
    final completedInWeek = weekSteps.where((s) => s.isCompleted).length;
    final isWeekDone = weekSteps.isNotEmpty && completedInWeek == weekSteps.length;

    // Find optional project and quiz for this week
    WeeklyProjectAndQuiz? extra;
    try {
      extra = _roadmap.weeklyExtras.firstWhere((w) => w.weekNumber == weekNumber);
    } catch (_) {}

    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      child: Material(
        color: theme.colorScheme.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: BorderSide(
            color: isWeekDone ? const Color(0xFF10B981) : theme.colorScheme.outlineVariant,
            width: isWeekDone ? 1.5 : 1,
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: Theme(
          data: theme.copyWith(dividerColor: Colors.transparent),
          child: ExpansionTile(
          initiallyExpanded: weekNumber == _roadmap.currentWeekNumber,
          tilePadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
          leading: Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: isWeekDone
                  ? const Color(0xFF10B981).withValues(alpha: 0.15)
                  : const Color(0xFF6366F1).withValues(alpha: 0.12),
              shape: BoxShape.circle,
            ),
            child: Center(
              child: isWeekDone
                  ? const Icon(CupertinoIcons.checkmark_alt, color: Color(0xFF10B981), size: 20)
                  : Text(
                      '$weekNumber',
                      style: const TextStyle(color: Color(0xFF6366F1), fontWeight: FontWeight.w900, fontSize: 14),
                    ),
            ),
          ),
          title: Text(
            'الأسبوع $weekNumber: ${extra?.weekGoal ?? "مفاهيم ومشاريع الأسبوع"}',
            style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700, fontFamily: 'Cairo'),
          ),
          subtitle: Text(
            'أُنجز $completedInWeek من ${weekSteps.length} خطوة',
            style: TextStyle(fontSize: 11, color: theme.colorScheme.onSurfaceVariant, fontFamily: 'Cairo'),
          ),
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Divider(height: 1),
                  const SizedBox(height: 12),

                  // Practical Mini-Project Banner
                  if (extra != null && extra.weeklyProject.isNotEmpty) ...[
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: const Color(0xFF10B981).withValues(alpha: isDark ? 0.15 : 0.08),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: const Color(0xFF10B981).withValues(alpha: 0.3)),
                      ),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Icon(CupertinoIcons.hammer_fill, color: Color(0xFF10B981), size: 18),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text(
                                  'مشروع وتطبيق الأسبوع العملي:',
                                  style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.bold, color: Color(0xFF10B981), fontFamily: 'Cairo'),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  extra.weeklyProject,
                                  style: TextStyle(fontSize: 12, color: theme.colorScheme.onSurface, fontFamily: 'Cairo'),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),
                  ],

                  // Steps List
                  for (final step in weekSteps) ...[
                    _buildStepRow(theme, isDark, step),
                    const SizedBox(height: 8),
                  ],

                  // Weekly Review Questions (Quiz)
                  if (extra != null && extra.reviewQuestions.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF59E0B).withValues(alpha: isDark ? 0.12 : 0.07),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: const Color(0xFFF59E0B).withValues(alpha: 0.3)),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Row(
                            children: [
                              Icon(CupertinoIcons.question_circle_fill, color: Color(0xFFF59E0B), size: 16),
                              SizedBox(width: 6),
                              Text(
                                '3 أسئلة مراجعة وتثبيت فهم:',
                                style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.bold, color: Color(0xFFF59E0B), fontFamily: 'Cairo'),
                              ),
                            ],
                          ),
                          const SizedBox(height: 6),
                          for (int i = 0; i < extra.reviewQuestions.length; i++)
                            Padding(
                              padding: const EdgeInsets.symmetric(vertical: 2),
                              child: Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text('${i + 1}. ', style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold)),
                                  Expanded(
                                    child: Text(
                                      extra.reviewQuestions[i],
                                      style: TextStyle(fontSize: 11.5, color: theme.colorScheme.onSurface, fontFamily: 'Cairo'),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                        ],
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
        ),
      ),
    );
  }

  Widget _buildStepRow(ThemeData theme, bool isDark, SkillStepItem step) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: step.isCompleted
            ? theme.colorScheme.surface.withValues(alpha: 0.5)
            : (isDark ? const Color(0xFF252932) : const Color(0xFFF9FAFB)),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: step.isCompleted ? const Color(0xFF10B981).withValues(alpha: 0.4) : theme.colorScheme.outlineVariant,
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Checkbox
          InkWell(
            onTap: () => _toggleStep(step),
            borderRadius: BorderRadius.circular(8),
            child: Padding(
              padding: const EdgeInsets.all(4),
              child: Icon(
                step.isCompleted ? CupertinoIcons.checkmark_square_fill : CupertinoIcons.square,
                color: step.isCompleted ? const Color(0xFF10B981) : theme.colorScheme.onSurfaceVariant,
                size: 22,
              ),
            ),
          ),
          const SizedBox(width: 10),
          // Title & Description
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        step.title,
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          decoration: step.isCompleted ? TextDecoration.lineThrough : null,
                          color: step.isCompleted ? theme.colorScheme.onSurfaceVariant : theme.colorScheme.onSurface,
                          fontFamily: 'Cairo',
                        ),
                      ),
                    ),
                    _buildPlatformChip(step.resourcePlatform),
                  ],
                ),
                if (step.description.isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Text(
                    step.description,
                    style: TextStyle(
                      fontSize: 11.5,
                      color: theme.colorScheme.onSurfaceVariant,
                      fontFamily: 'Cairo',
                    ),
                  ),
                ],
                const SizedBox(height: 8),
                // Open Resource Action Button
                InkWell(
                  onTap: () => _openResourceUrl(step.launchUrl),
                  borderRadius: BorderRadius.circular(8),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                    decoration: BoxDecoration(
                      color: const Color(0xFF6366F1).withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: const Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(CupertinoIcons.arrow_up_right_square, size: 14, color: Color(0xFF6366F1)),
                        SizedBox(width: 6),
                        Flexible(
                          child: Text(
                            'فتح مصدر التعلم الموصى به',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Color(0xFF6366F1), fontFamily: 'Cairo'),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPlatformChip(String platform) {
    Color bg = const Color(0xFFEF4444); // YouTube red
    String label = platform;

    if (platform.toLowerCase().contains('maharah')) {
      bg = const Color(0xFF0D9488);
      label = 'Maharah-Tech';
    } else if (platform.toLowerCase().contains('coursera')) {
      bg = const Color(0xFF2563EB);
      label = 'Coursera';
    } else if (platform.toLowerCase().contains('freecodecamp')) {
      bg = const Color(0xFF0A0A23);
      label = 'freeCodeCamp';
    } else if (platform.toLowerCase().contains('docs')) {
      bg = const Color(0xFF4B5563);
      label = 'Docs';
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
      decoration: BoxDecoration(color: bg.withValues(alpha: 0.15), borderRadius: BorderRadius.circular(6)),
      child: Text(
        label,
        style: TextStyle(color: bg, fontSize: 9.5, fontWeight: FontWeight.w800),
      ),
    );
  }
}
