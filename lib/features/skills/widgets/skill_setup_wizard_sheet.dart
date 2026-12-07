import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../providers/fekra_provider.dart';
import '../../../database/app_database.dart';
import '../../muslim/providers/muslim_provider.dart';
import '../models/skill_roadmap_models.dart';
import '../services/skill_roadmap_service.dart';

class SkillSetupWizardSheet extends ConsumerStatefulWidget {
  final String? initialSkillTitle;
  final int? initialDailyMinutes;
  final String? initialLevel;
  final String? initialAnchor;

  const SkillSetupWizardSheet({
    Key? key,
    this.initialSkillTitle,
    this.initialDailyMinutes,
    this.initialLevel,
    this.initialAnchor,
  }) : super(key: key);

  static Future<SkillRoadmapItem?> show(
    BuildContext context, {
    String? initialSkillTitle,
    int? initialDailyMinutes,
    String? initialLevel,
    String? initialAnchor,
  }) {
    return showModalBottomSheet<SkillRoadmapItem>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => SkillSetupWizardSheet(
        initialSkillTitle: initialSkillTitle,
        initialDailyMinutes: initialDailyMinutes,
        initialLevel: initialLevel,
        initialAnchor: initialAnchor,
      ),
    );
  }

  @override
  ConsumerState<SkillSetupWizardSheet> createState() => _SkillSetupWizardSheetState();
}

class _SkillSetupWizardSheetState extends ConsumerState<SkillSetupWizardSheet> {
  int _currentStep = 1; // 1, 2, 3
  late TextEditingController _skillCtrl;
  late TextEditingController _urlCtrl;

  late String _selectedLevel;
  late int _selectedDailyMinutes;
  int _selectedTargetWeeks = 4;
  late String _selectedAnchor;

  bool _isGenerating = false;
  String? _errorMessage;

  /// طلب التخصص في مكانه: حقل واحد وحفظ، ومن غير ما نطلع المستخدم من
  /// المعالج أو نمنعه من المتابعة.
  Future<void> _askSpecialization() async {
    final ctrl = TextEditingController(
      text: ref.read(fekraProvider).profile.specialization,
    );
    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('تخصصك إيه؟',
            style: TextStyle(fontSize: 16, fontFamily: 'Cairo')),
        content: TextField(
          controller: ctrl,
          autofocus: true,
          textInputAction: TextInputAction.done,
          decoration: const InputDecoration(
            hintText: 'مثال: تطوير ويب',
            hintStyle: TextStyle(fontFamily: 'Cairo'),
          ),
          onSubmitted: (_) => Navigator.of(ctx).pop(true),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('مش دلوقتي', style: TextStyle(fontFamily: 'Cairo')),
          ),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('احفظ',
                style: TextStyle(fontFamily: 'Cairo', fontWeight: FontWeight.w700)),
          ),
        ],
      ),
    );
    final text = ctrl.text.trim();
    ctrl.dispose();
    if (saved == true && text.isNotEmpty) {
      ref.read(fekraProvider.notifier).patchProfile(specialization: text);
      if (mounted) setState(() {});
    }
  }

  final List<String> _popularSkills = [
    'تطوير تطبيقات Flutter',
    'الذكاء الاصطناعي وبايثون',
    'تصميم واجهات UI/UX',
    'تطوير الويب Full-Stack',
    'التسويق الرقمي وإعلانات السوشيال',
    'تحليل البيانات بـ Excel و SQL',
  ];

  @override
  void initState() {
    super.initState();
    _skillCtrl = TextEditingController(text: widget.initialSkillTitle ?? '');
    _urlCtrl = TextEditingController();
    _selectedLevel = widget.initialLevel ?? 'beginner';
    _selectedDailyMinutes = widget.initialDailyMinutes ?? 60;
    _selectedAnchor = widget.initialAnchor ?? 'after_isha';
  }

  @override
  void dispose() {
    _skillCtrl.dispose();
    _urlCtrl.dispose();
    super.dispose();
  }

  Future<void> _generateAndSave() async {
    final skill = _skillCtrl.text.trim();
    if (skill.isEmpty) {
      setState(() => _errorMessage = 'برجاء كتابة أو اختيار المهارة أولاً');
      return;
    }

    setState(() {
      _isGenerating = true;
      _errorMessage = null;
    });

    try {
      final db = ref.read(appDatabaseProvider);
      final service = SkillRoadmapService(
        supabase: Supabase.instance.client,
        db: db,
      );

      final muslimSettings = ref.read(muslimSettingsProvider);
      Map<String, String>? prayerTimes;
      if (muslimSettings.isEnabled) {
        final todayPrayers = ref.read(todayPrayersProvider);
        prayerTimes = todayPrayers.toContextMap();
      }

      final customUrl = _urlCtrl.text.trim();
      final currentProfile = ref.read(fekraProvider).profile;

      // 1. Generate via Edge Function / Gemini 2.5 Flash
      final roadmap = await service.generateRoadmap(
        skillTitle: skill,
        currentLevel: _selectedLevel,
        dailyMinutes: _selectedDailyMinutes,
        targetWeeks: _selectedTargetWeeks,
        preferredAnchor: _selectedAnchor,
        customCourseUrl: customUrl.isNotEmpty ? customUrl : null,
        specialization: currentProfile.specialization,
        goal: skill,
      );

      // 2. Save and Auto-Schedule into EventsTable (holiday days get the
      // profile's longer holiday-learning duration)
      final profile = ref.read(fekraProvider).profile;
      await service.saveRoadmapAndSchedule(
        roadmap: roadmap,
        prayerTimes: prayerTimes,
        workDays: profile.workDays,
        vacationMinutes: profile.vacationStudyMinutes,
      );

      await ref.read(fekraProvider.notifier).refreshFromDb(db);

      HapticFeedback.heavyImpact();

      if (!mounted) return;
      Navigator.of(context).pop(roadmap);

      // Navigate to detail screen
      context.push('/skills/detail', extra: roadmap);
    } catch (e) {
      setState(() {
        _isGenerating = false;
        _errorMessage = 'حدث خطأ أثناء إعداد الخطة: $e';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;
    // طلب سياقي مش إعدادات: التخصص بيفرق في الخطة، فنسأل عنه هنا مرة واحدة.
    final needsSpecialization =
        ref.watch(fekraProvider).profile.specialization.trim().isEmpty;

    return Container(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.of(context).size.height * 0.88,
      ),
      margin: EdgeInsets.only(bottom: bottomInset),
      decoration: BoxDecoration(
        color: theme.scaffoldBackgroundColor,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: isDark ? 0.5 : 0.15),
            blurRadius: 30,
            offset: const Offset(0, -6),
          ),
        ],
      ),
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Drag handle
            const SizedBox(height: 12),
            Container(
              width: 44,
              height: 4.5,
              decoration: BoxDecoration(
                color: theme.colorScheme.onSurfaceVariant.withValues(alpha: 0.3),
                borderRadius: BorderRadius.circular(10),
              ),
            ),
            const SizedBox(height: 14),

            // Header & Steps Indicator
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: const Color(0xFF6366F1).withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Icon(CupertinoIcons.sparkles, color: Color(0xFF6366F1), size: 22),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'مخطط المهارات الذكي (AI Roadmap)',
                          style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, fontFamily: 'Cairo'),
                        ),
                        Text(
                          'خطوة $_currentStep من 3 • ${_getStepTitle()}',
                          style: TextStyle(
                            fontSize: 12,
                            color: theme.colorScheme.onSurfaceVariant,
                            fontFamily: 'Cairo',
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    icon: const Icon(CupertinoIcons.xmark_circle_fill, size: 24),
                    color: theme.colorScheme.onSurfaceVariant,
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ],
              ),
            ),
            if (needsSpecialization)
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 10, 20, 0),
                child: Container(
                  padding: const EdgeInsets.fromLTRB(12, 10, 10, 10),
                  decoration: BoxDecoration(
                    color: const Color(0xFF6366F1).withValues(alpha: 0.08),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: const Color(0xFF6366F1).withValues(alpha: 0.25)),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Icon(CupertinoIcons.person_crop_circle,
                          size: 16, color: Color(0xFF6366F1)),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'كل ما بروفايلك يبقى أكمل، ميرا تفهمك أسرع وتقترح أحسن. تخصصك بيخلي الخطة أدق.',
                          style: TextStyle(
                            fontSize: 11.5,
                            height: 1.45,
                            fontFamily: 'Cairo',
                            color: theme.colorScheme.onSurface,
                          ),
                        ),
                      ),
                      const SizedBox(width: 6),
                      CupertinoButton(
                        padding: const EdgeInsets.symmetric(horizontal: 4),
                        minSize: 0,
                        onPressed: _askSpecialization,
                        child: const Text(
                          'اكتب تخصصك',
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                            fontFamily: 'Cairo',
                            color: Color(0xFF6366F1),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            const SizedBox(height: 12),

            // Step Progress bar
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: LinearProgressIndicator(
                  value: _currentStep / 3.0,
                  minHeight: 5,
                  backgroundColor: theme.colorScheme.outlineVariant,
                  valueColor: const AlwaysStoppedAnimation<Color>(Color(0xFF6366F1)),
                ),
              ),
            ),
            const SizedBox(height: 16),

            // Step Body
            Flexible(
              child: SingleChildScrollView(
                physics: const BouncingScrollPhysics(),
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: _isGenerating ? _buildGeneratingState(theme) : _buildCurrentStepView(theme, isDark),
              ),
            ),

            // Bottom Buttons: نفس الارتفاع للاتنين، والنص والأيقونة جوه
            // حدود الزرار على أي عرض شاشة.
            if (!_isGenerating)
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
                child: SizedBox(
                  height: 52,
                  child: Row(
                    children: [
                      if (_currentStep > 1) ...[
                        SizedBox(
                          width: 96,
                          child: OutlinedButton(
                            style: OutlinedButton.styleFrom(
                              padding: EdgeInsets.zero,
                              shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(16)),
                            ),
                            onPressed: () => setState(() => _currentStep--),
                            child: const Text(
                              'السابق',
                              style: TextStyle(
                                  fontFamily: 'Cairo',
                                  fontWeight: FontWeight.w700,
                                  fontSize: 14),
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                      ],
                      Expanded(
                        child: ElevatedButton(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFF6366F1),
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(horizontal: 16),
                            shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(16)),
                            elevation: 0,
                          ),
                          onPressed: _onPrimaryPressed,
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(
                                _currentStep == 3
                                    ? CupertinoIcons.sparkles
                                    : CupertinoIcons.chevron_left,
                                size: 18,
                              ),
                              const SizedBox(width: 8),
                              Flexible(
                                child: Text(
                                  _currentStep == 3 ? 'ولّد الخطة' : 'التالي',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                      fontFamily: 'Cairo',
                                      fontWeight: FontWeight.w800,
                                      fontSize: 14),
                                ),
                              ),
                            ],
                          ),
                        ),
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

  /// الزرار الأساسي في كل الخطوات: «التالي» بيتنقل، وفي الأخيرة بيولّد.
  void _onPrimaryPressed() {
    if (_currentStep < 3) {
      if (_currentStep == 1 && _skillCtrl.text.trim().isEmpty) {
        setState(() => _errorMessage = 'برجاء تحديد المهارة للمتابعة');
        return;
      }
      setState(() {
        _errorMessage = null;
        _currentStep++;
      });
    } else {
      _generateAndSave();
    }
  }

  String _getStepTitle() {
    switch (_currentStep) {
      case 1:
        return 'المهارة والمستوى الحالي';
      case 2:
        return 'الوقت والجدولة ومواقيت الصلاة';
      case 3:
        return 'المصادر والبدء الفوري';
      default:
        return '';
    }
  }

  Widget _buildCurrentStepView(ThemeData theme, bool isDark) {
    if (_errorMessage != null) {
      return Column(
        children: [
          Container(
            padding: const EdgeInsets.all(12),
            margin: const EdgeInsets.only(bottom: 12),
            decoration: BoxDecoration(
              color: const Color(0xFFEF4444).withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Row(
              children: [
                const Icon(CupertinoIcons.exclamationmark_circle, color: Color(0xFFEF4444), size: 18),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(_errorMessage!, style: const TextStyle(color: Color(0xFFEF4444), fontSize: 12, fontFamily: 'Cairo')),
                ),
              ],
            ),
          ),
          if (_currentStep == 1) _buildStep1(theme, isDark),
          if (_currentStep == 2) _buildStep2(theme, isDark),
          if (_currentStep == 3) _buildStep3(theme, isDark),
        ],
      );
    }

    switch (_currentStep) {
      case 1:
        return _buildStep1(theme, isDark);
      case 2:
        return _buildStep2(theme, isDark);
      case 3:
      default:
        return _buildStep3(theme, isDark);
    }
  }

  // ---- STEP 1: Skill Name & Level ----
  Widget _buildStep1(ThemeData theme, bool isDark) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'ما هي المهارة أو الكورس الذي تريد إتقانه؟ 🎯',
          style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
        ),
        const SizedBox(height: 10),
        CupertinoTextField(
          controller: _skillCtrl,
          placeholder: 'مثال: تطوير تطبيقات Flutter أو لغة بايثون',
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
          decoration: BoxDecoration(
            color: theme.colorScheme.surface,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: theme.colorScheme.outlineVariant),
          ),
          style: TextStyle(color: theme.colorScheme.onSurface, fontFamily: 'Cairo', fontSize: 14),
          prefix: const Padding(
            padding: EdgeInsets.only(right: 12),
            child: Icon(CupertinoIcons.search, size: 20, color: Color(0xFF6366F1)),
          ),
        ),
        const SizedBox(height: 14),

        // Quick Suggestions
        const Text('اقتراحات شائعة:', style: TextStyle(fontSize: 12, color: Color(0xFF6B7280))),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: _popularSkills.map((s) {
            final isSelected = _skillCtrl.text.trim() == s;
            return ChoiceChip(
              label: Text(s, style: const TextStyle(fontSize: 12, fontFamily: 'Cairo')),
              selected: isSelected,
              selectedColor: const Color(0xFF6366F1),
              labelStyle: TextStyle(color: isSelected ? Colors.white : theme.colorScheme.onSurface),
              backgroundColor: theme.colorScheme.surface,
              onSelected: (_) {
                setState(() {
                  _skillCtrl.text = s;
                  _errorMessage = null;
                });
              },
            );
          }).toList(),
        ),
        const SizedBox(height: 20),

        // Level Selection
        const Text(
          'مستواك الحالي في هذه المهارة:',
          style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            _buildLevelCard(
              theme,
              title: 'مبتدئ',
              sub: 'من الصفر تماماً',
              value: 'beginner',
              icon: CupertinoIcons.leaf_arrow_circlepath,
            ),
            const SizedBox(width: 8),
            _buildLevelCard(
              theme,
              title: 'متوسط',
              sub: 'لدي الأساسيات',
              value: 'intermediate',
              icon: CupertinoIcons.chart_bar_alt_fill,
            ),
            const SizedBox(width: 8),
            _buildLevelCard(
              theme,
              title: 'متقدم',
              sub: 'مشاريع واحتراف',
              value: 'advanced',
              icon: CupertinoIcons.rocket_fill,
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildLevelCard(ThemeData theme, {required String title, required String sub, required String value, required IconData icon}) {
    final isSelected = _selectedLevel == value;
    return Expanded(
      child: InkWell(
        onTap: () => setState(() => _selectedLevel = value),
        borderRadius: BorderRadius.circular(16),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 8),
          decoration: BoxDecoration(
            color: isSelected ? const Color(0xFF6366F1).withValues(alpha: 0.1) : theme.colorScheme.surface,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: isSelected ? const Color(0xFF6366F1) : theme.colorScheme.outlineVariant,
              width: isSelected ? 2 : 1,
            ),
          ),
          child: Column(
            children: [
              Icon(icon, color: isSelected ? const Color(0xFF6366F1) : theme.colorScheme.onSurfaceVariant, size: 22),
              const SizedBox(height: 6),
              Text(
                title,
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 13,
                  color: isSelected ? const Color(0xFF6366F1) : theme.colorScheme.onSurface,
                  fontFamily: 'Cairo',
                ),
              ),
              const SizedBox(height: 2),
              Text(
                sub,
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 10, color: theme.colorScheme.onSurfaceVariant, fontFamily: 'Cairo'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ---- STEP 2: Time & Schedule ----
  Widget _buildStep2(ThemeData theme, bool isDark) {
    final muslim = ref.watch(muslimSettingsProvider);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'كم دقيقة تستطيع تخصيصها يومياً؟ ⏱️',
          style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
        ),
        const SizedBox(height: 10),
        Row(
          children: [30, 60, 120].map((mins) {
            final isSelected = _selectedDailyMinutes == mins;
            final label = mins == 30 ? '30 دقيقة' : (mins == 60 ? 'ساعة (60 د)' : 'ساعتان (120 د)');
            return Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4),
                child: ChoiceChip(
                  label: Center(
                    child: Text(
                      label,
                      style: TextStyle(
                        fontFamily: 'Cairo',
                        fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
                        fontSize: 12,
                      ),
                    ),
                  ),
                  selected: isSelected,
                  selectedColor: const Color(0xFF6366F1),
                  labelStyle: TextStyle(color: isSelected ? Colors.white : theme.colorScheme.onSurface),
                  backgroundColor: theme.colorScheme.surface,
                  onSelected: (_) => setState(() => _selectedDailyMinutes = mins),
                ),
              ),
            );
          }).toList(),
        ),
        const SizedBox(height: 20),

        const Text(
          'مدة الخطة الزمنية المستهدفة:',
          style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
        ),
        const SizedBox(height: 10),
        Row(
          children: [2, 4, 8].map((weeks) {
            final isSelected = _selectedTargetWeeks == weeks;
            final label = weeks == 2 ? 'أسبوعان' : (weeks == 4 ? '4 أسابيع (شهر)' : '8 أسابيع (شهران)');
            return Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4),
                child: ChoiceChip(
                  label: Center(
                    child: Text(
                      label,
                      style: TextStyle(
                        fontFamily: 'Cairo',
                        fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
                        fontSize: 12,
                      ),
                    ),
                  ),
                  selected: isSelected,
                  selectedColor: const Color(0xFF6366F1),
                  labelStyle: TextStyle(color: isSelected ? Colors.white : theme.colorScheme.onSurface),
                  backgroundColor: theme.colorScheme.surface,
                  onSelected: (_) => setState(() => _selectedTargetWeeks = weeks),
                ),
              ),
            );
          }).toList(),
        ),
        const SizedBox(height: 20),

        // Preferred Anchor (Muslim Mode Integration)
        Row(
          children: [
            const Icon(CupertinoIcons.clock_fill, color: Color(0xFF6366F1), size: 18),
            const SizedBox(width: 6),
            Text(
              muslim.isEnabled ? 'الموعد المفضل (مرتبط بجدول صلواتك 🕌):' : 'الموعد اليومي المفضل للمذاكرة:',
              style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
            ),
          ],
        ),
        const SizedBox(height: 10),

        if (muslim.isEnabled) ...[
          _buildAnchorRadio(theme, title: 'بعد صلاة العشاء 🌙 (الأكثر تركيزاً وهدوءاً)', value: 'after_isha'),
          _buildAnchorRadio(theme, title: 'بعد صلاة الفجر 🌅 (بركة البكور)', value: 'morning'),
          _buildAnchorRadio(theme, title: 'بعد صلاة العصر ☀️ (قبل المغرب)', value: 'afternoon'),
        ] else ...[
          _buildAnchorRadio(theme, title: 'المساء (8:00 م - راحة بعد العمل/الدراسة)', value: 'evening'),
          _buildAnchorRadio(theme, title: 'الصباح الباكر (7:30 ص - طاقة ونشاط)', value: 'morning'),
          _buildAnchorRadio(theme, title: 'بعد الظهر (4:00 م)', value: 'afternoon'),
        ],
      ],
    );
  }

  Widget _buildAnchorRadio(ThemeData theme, {required String title, required String value}) {
    final isSelected = _selectedAnchor == value;
    return InkWell(
      onTap: () => setState(() => _selectedAnchor = value),
      borderRadius: BorderRadius.circular(12),
      child: Container(
        margin: const EdgeInsets.only(bottom: 8),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: isSelected ? const Color(0xFF6366F1).withValues(alpha: 0.08) : theme.colorScheme.surface,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: isSelected ? const Color(0xFF6366F1) : theme.colorScheme.outlineVariant,
          ),
        ),
        child: Row(
          children: [
            Icon(
              isSelected ? CupertinoIcons.checkmark_circle_fill : CupertinoIcons.circle,
              color: isSelected ? const Color(0xFF6366F1) : theme.colorScheme.onSurfaceVariant,
              size: 20,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                title,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
                  color: theme.colorScheme.onSurface,
                  fontFamily: 'Cairo',
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ---- STEP 3: Resources & Confirm ----
  Widget _buildStep3(ThemeData theme, bool isDark) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'رابط كورس أو دورة مسبقة (اختياري) 🔗',
          style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
        ),
        const SizedBox(height: 6),
        Text(
          'لو عندك قائمة تشغيل على يوتيوب، دورة مهارة-تك، أو كورس على كورسيرا تحب نوزعه على جدولك:',
          style: TextStyle(fontSize: 12, color: theme.colorScheme.onSurfaceVariant, fontFamily: 'Cairo'),
        ),
        const SizedBox(height: 10),
        CupertinoTextField(
          controller: _urlCtrl,
          placeholder: 'https://youtube.com/playlist?... أو maharahtech.gov.eg',
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
            color: theme.colorScheme.surface,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: theme.colorScheme.outlineVariant),
          ),
          style: TextStyle(color: theme.colorScheme.onSurface, fontFamily: 'Cairo', fontSize: 13),
          prefix: const Padding(
            padding: EdgeInsets.only(right: 12),
            child: Icon(CupertinoIcons.link, size: 18, color: Color(0xFF6366F1)),
          ),
        ),
        const SizedBox(height: 20),

        // Review Summary Card
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: theme.colorScheme.surface,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: theme.colorScheme.outlineVariant),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Row(
                children: [
                  Icon(CupertinoIcons.doc_checkmark_fill, color: Color(0xFF10B981), size: 18),
                  SizedBox(width: 8),
                  Text('ملخص خطتك التعليمية المخصصة:', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                ],
              ),
              const Divider(height: 18),
              _buildSummaryRow('المهارة:', _skillCtrl.text.trim()),
              _buildSummaryRow('المستوى:', _selectedLevel == 'beginner' ? 'مبتدئ' : (_selectedLevel == 'intermediate' ? 'متوسط' : 'متقدم')),
              _buildSummaryRow('المدة المقترحة:', '$_selectedTargetWeeks أسابيع (${_selectedDailyMinutes} دقيقة/يومياً)'),
              _buildSummaryRow('التنبيهات:', 'مكالمة تذكير صوتية (Voice Call) عند موعد الجلسة'),
              _buildSummaryRow('المنصات التلقائية:', 'YouTube, Maharah-Tech, FreeCodeCamp, Docs'),
            ],
          ),
        ),
        const SizedBox(height: 12),
        const Text(
          '💡 سيقوم الذكاء الاصطناعي ببناء منهج أسبوعي تدريجي يتضمن ميني بروجكت (تطبيق عملي) وأسئلة مراجعة في نهاية كل أسبوع.',
          style: TextStyle(fontSize: 11.5, color: Color(0xFF6B7280), fontFamily: 'Cairo'),
        ),
      ],
    );
  }

  Widget _buildSummaryRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 110,
            child: Text(label, style: const TextStyle(fontSize: 12, color: Color(0xFF9CA3AF), fontFamily: 'Cairo')),
          ),
          Expanded(
            child: Text(
              value,
              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, fontFamily: 'Cairo'),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildGeneratingState(ThemeData theme) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 40, horizontal: 16),
      child: Column(
        children: [
          const CupertinoActivityIndicator(radius: 20),
          const SizedBox(height: 24),
          const Text(
            'جاري صياغة خارطة الطريق بالذكاء الاصطناعي... 🚀',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, fontFamily: 'Cairo'),
          ),
          const SizedBox(height: 10),
          Text(
            'يقوم Gemini 2.5 Flash الآن بتقسيم "${_skillCtrl.text}" إلى خطوات يومية عملية، وتجهيز مشاريع أسبوعية وأسئلة اختبار ذاتي...',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 12.5, color: theme.colorScheme.onSurfaceVariant, fontFamily: 'Cairo'),
          ),
        ],
      ),
    );
  }
}
