import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart' hide TextDirection;
import 'package:drift/drift.dart' show Value;
import '../database/app_database.dart';
import '../features/study_planner/study_planner_sheet.dart';
import '../features/ai_router/models/parsed_command_models.dart';
import '../features/ai_router/services/smart_reminder_service.dart';
import '../features/ai_router/widgets/voice_text_capture_sheet.dart';
import '../models/fekra_models.dart';
import '../widgets/time_picker_12h.dart';
import '../core/content/stage_vocabulary.dart';
import '../core/theme/app_theme.dart';
import '../providers/fekra_provider.dart';
import '../features/muslim/providers/muslim_provider.dart';
import '../features/muslim/services/prayer_time_service.dart';

class StudentHubScreen extends ConsumerStatefulWidget {
  const StudentHubScreen({Key? key}) : super(key: key);

  @override
  ConsumerState<StudentHubScreen> createState() => _StudentHubScreenState();
}

class _StudentHubScreenState extends ConsumerState<StudentHubScreen> {
  String _selectedFilter = 'all'; // 'all', 'class_lesson', 'study_session', 'career_skill'

  @override
  Widget build(BuildContext context) {
    final db = ref.watch(appDatabaseProvider);
    final appState = ref.watch(fekraProvider);
    final theme = Theme.of(context);
    final vocab = StageVocabulary.of(appState.profile);

    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: theme.scaffoldBackgroundColor,
        appBar: AppBar(
          title: const FittedBox(
            fit: BoxFit.scaleDown,
            alignment: AlignmentDirectional.center,
            child: Text('منظم الطلاب والمذاكرة', maxLines: 1),
          ),
          actions: [
            IconButton(
              icon: const Icon(CupertinoIcons.calendar_badge_plus, color: Color(0xFF7C3AED)),
              tooltip: 'مخطط المذاكرة',
              onPressed: () => StudyPlannerSheet.show(context),
            ),
            IconButton(
              icon: const Icon(CupertinoIcons.waveform_path_badge_plus, color: Color(0xFF4F46E5)),
              tooltip: 'إملاء صوتي ل${vocab.sessions} والمذاكرة',
              onPressed: () => VoiceTextCaptureSheet.show(context),
            ),
          ],
        ),
        body: StreamBuilder<List<FekraEventData>>(
          stream: db.watchAllEvents(),
          builder: (context, snapshot) {
            final driftEvents = snapshot.data ?? [];

            // Combine Drift events with in-memory events if drift is empty initially
            final allItems = driftEvents.isNotEmpty
                ? driftEvents
                : appState.events.map((e) {
                    return FekraEventData(
                      id: e.id,
                      title: e.title,
                      category: e.type == EventType.skill ? 'career_skill' : 'class_lesson',
                      startTime: e.startTime,
                      endTime: e.endTime,
                      isRecurring: false,
                      reminderMinutesBefore: 30,
                      reminderType: 'voice_call',
                      isCompleted: e.isCompleted,
                      updatedAt: DateTime.now(),
                    );
                  }).toList();

            final studentItems = allItems.where((item) {
              if (_selectedFilter == 'all') {
                return ['class_lesson', 'study_session', 'career_skill'].contains(item.category);
              }
              return item.category == _selectedFilter;
            }).toList();

            return ListView(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 90),
              physics: const BouncingScrollPhysics(),
              children: [
                // Top Hero / Stats Banner
                _buildHeroStatsCard(studentItems),
                const SizedBox(height: 18),

                // Filter Tabs
                _buildFilterChips(),
                const SizedBox(height: 16),

                if (educationStageFrom(appState.profile.educationStage) ==
                    EducationStage.unknown) ...[
                  const _StageAskCard(),
                  const SizedBox(height: 10),
                ],

                // Quick Action Bar
                Row(
                  children: [
                    Expanded(
                      child: CupertinoButton(
                        padding: const EdgeInsets.symmetric(vertical: 11, horizontal: 6),
                        color: const Color(0xFF4F46E5),
                        foregroundColor: AppTheme.labelOnFill(const Color(0xFF4F46E5)),
                        borderRadius: BorderRadius.circular(14),
                        onPressed: () => _showAddClassModal(context, isClass: true),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            const Icon(CupertinoIcons.add_circled_solid, size: 17, color: Colors.white),
                            const SizedBox(width: 6),
                            Flexible(
                              child: Text(
                                vocab.bookSession,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(fontFamily: 'Cairo', fontSize: 13, fontWeight: FontWeight.w700),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: CupertinoButton(
                        padding: const EdgeInsets.symmetric(vertical: 11, horizontal: 6),
                        color: const Color(0xFF7C3AED),
                        foregroundColor: AppTheme.labelOnFill(const Color(0xFF7C3AED)),
                        borderRadius: BorderRadius.circular(14),
                        onPressed: () => _showAddClassModal(context, isClass: false),
                        child: const Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(CupertinoIcons.book_fill, size: 17, color: Colors.white),
                            SizedBox(width: 6),
                            Flexible(
                              child: Text(
                                'جلسة مذاكرة',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(fontFamily: 'Cairo', fontSize: 13, fontWeight: FontWeight.w700),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),

                // AI Skill & Career Roadmap Banner
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: theme.colorScheme.surface,
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: const Color(0xFF6366F1).withValues(alpha: 0.3)),
                  ),
                  child: Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(10),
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
                              'مسارات المهارات الذكية',
                              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13, fontFamily: 'Cairo'),
                            ),
                            Text(
                              'خطط دراسية بالذكاء الاصطناعي مع مشاريع أسبوعية ومصادر موثوقة',
                              style: TextStyle(fontSize: 11, color: theme.colorScheme.onSurfaceVariant, fontFamily: 'Cairo'),
                            ),
                          ],
                        ),
                      ),
                      CupertinoButton(
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                        color: const Color(0xFF4F46E5),
                        foregroundColor: AppTheme.labelOnFill(const Color(0xFF4F46E5)),
                        borderRadius: BorderRadius.circular(10),
                        onPressed: () => context.push('/skills'),
                        child: const Text('عرض', style: TextStyle(fontSize: 12, fontFamily: 'Cairo', fontWeight: FontWeight.bold)),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 20),

                // Section Title
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Flexible(
                      child: Text(
                        'الجدول الدراسي (${studentItems.length})',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontFamily: 'Cairo',
                          fontWeight: FontWeight.w800,
                          fontSize: 16,
                          color: theme.colorScheme.onSurface,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    GestureDetector(
                      onTap: () => VoiceTextCaptureSheet.show(context),
                      child: const Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(CupertinoIcons.mic_fill, size: 14, color: Color(0xFF4F46E5)),
                          SizedBox(width: 4),
                          Text('إضافة صوتية سريعة', style: TextStyle(color: Color(0xFF4F46E5), fontSize: 12, fontWeight: FontWeight.w700, fontFamily: 'Cairo')),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),

                // Event List
                if (studentItems.isEmpty)
                  _buildEmptyState()
                else
                  ...studentItems.map((item) => _buildEventItemCard(context, item, db)),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _buildHeroStatsCard(List<FekraEventData> items) {
    final vocab = StageVocabulary.of(ref.read(fekraProvider).profile);
    final classesCount = items.where((i) => i.category == 'class_lesson').length;
    final studyCount = items.where((i) => i.category == 'study_session').length;

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFF312E81), Color(0xFF4338CA), Color(0xFF6366F1)],
          begin: Alignment.topRight,
          end: Alignment.bottomLeft,
        ),
        borderRadius: BorderRadius.circular(24),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF4F46E5).withOpacity(0.3),
            blurRadius: 18,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: Colors.white.withOpacity(0.15),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Icon(CupertinoIcons.book_circle_fill, color: Colors.white, size: 24),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'مسار التفوق الدراسي',
                      style: TextStyle(color: Colors.white, fontFamily: 'Cairo', fontWeight: FontWeight.w800, fontSize: 16),
                    ),
                    Text(
                      vocab.beforeSession,
                      style: TextStyle(color: Color(0xFFC7D2FE), fontFamily: 'Cairo', fontSize: 11.5),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),
          Row(
            children: [
              Expanded(
                child: Container(
                  padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 12),
                  decoration: BoxDecoration(
                    color: Colors.white.withOpacity(0.12),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Column(
                    children: [
                      Text('${vocab.sessions} والدروس', style: const TextStyle(color: Color(0xFFE0E7FF), fontSize: 11.5, fontFamily: 'Cairo')),
                      const SizedBox(height: 2),
                      Text('$classesCount', style: const TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.w900)),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Container(
                  padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 12),
                  decoration: BoxDecoration(
                    color: Colors.white.withOpacity(0.12),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Column(
                    children: [
                      const Text('جلسات المذاكرة', style: TextStyle(color: Color(0xFFE0E7FF), fontSize: 11.5, fontFamily: 'Cairo')),
                      const SizedBox(height: 2),
                      Text('$studyCount', style: const TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.w900)),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildFilterChips() {
    final theme = Theme.of(context);
    final filters = [
      {'key': 'all', 'label': 'الكل'},
      {'key': 'class_lesson', 'label': '📚 حصص ودروس'},
      {'key': 'study_session', 'label': '✍️ جلسات مذاكرة'},
      {'key': 'career_skill', 'label': '🎯 مهارات وكورسات'},
    ];

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      physics: const BouncingScrollPhysics(),
      child: Row(
        children: filters.map((f) {
          final isSelected = _selectedFilter == f['key'];
          return Padding(
            padding: const EdgeInsets.only(left: 8),
            child: ChoiceChip(
              label: Text(
                f['label']!,
                style: TextStyle(
                  fontFamily: 'Cairo',
                  fontSize: 12,
                  fontWeight: isSelected ? FontWeight.w800 : FontWeight.w600,
                  color: isSelected ? Colors.white : theme.colorScheme.onSurfaceVariant,
                ),
              ),
              selected: isSelected,
              selectedColor: const Color(0xFF4F46E5),
              backgroundColor: theme.colorScheme.surface,
              onSelected: (_) => setState(() => _selectedFilter = f['key']!),
            ),
          );
        }).toList(),
      ),
    );
  }

  Widget _buildEventItemCard(BuildContext context, FekraEventData item, AppDatabase db) {
    final theme = Theme.of(context);
    final dateFormat = DateFormat('EEEE d MMMM • h:mm a', 'ar');
    final timeStr = dateFormat.format(item.startTime);

    final isLesson = item.category == 'class_lesson';
    final isStudy = item.category == 'study_session';
    final tagColor = isLesson ? const Color(0xFF2563EB) : (isStudy ? const Color(0xFF7C3AED) : const Color(0xFF0284C7));
    final tagLabel = isLesson ? 'حصة مدرسية / سنتر' : (isStudy ? 'جلسة مذاكرة' : 'كورس مهارة');

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: theme.colorScheme.outlineVariant),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(theme.brightness == Brightness.dark ? 0.2 : 0.02),
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          CupertinoButton(
            padding: EdgeInsets.zero,
            minSize: 0,
            onPressed: () async {
              await (db.update(db.eventsTable)..where((t) => t.id.equals(item.id))).write(
                EventsTableCompanion(isCompleted: Value(!item.isCompleted)),
              );
            },
            child: Icon(
              item.isCompleted ? CupertinoIcons.checkmark_circle_fill : CupertinoIcons.circle,
              color: item.isCompleted ? const Color(0xFF10B981) : const Color(0xFF9CA3AF),
              size: 26,
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        item.title,
                        style: TextStyle(
                          fontFamily: 'Cairo',
                          fontWeight: FontWeight.w700,
                          fontSize: 14.5,
                          decoration: item.isCompleted ? TextDecoration.lineThrough : null,
                          color: item.isCompleted ? theme.colorScheme.onSurfaceVariant : theme.colorScheme.onSurface,
                        ),
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(
                        color: tagColor.withOpacity(0.1),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        tagLabel,
                        style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w700, color: tagColor, fontFamily: 'Cairo'),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Row(
                  children: [
                    Icon(CupertinoIcons.time, size: 13, color: theme.colorScheme.onSurfaceVariant),
                    const SizedBox(width: 4),
                    Text(timeStr, style: TextStyle(fontSize: 12, color: theme.colorScheme.onSurfaceVariant, fontFamily: 'Cairo')),
                  ],
                ),
                if (item.subjectName != null || item.instructorOrPlace != null) ...[
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      if (item.subjectName != null) ...[
                        const Icon(CupertinoIcons.bookmark_fill, size: 12, color: Color(0xFF4F46E5)),
                        const SizedBox(width: 4),
                        Text('المادة: ${item.subjectName!}', style: const TextStyle(fontSize: 11.5, color: Color(0xFF4F46E5), fontFamily: 'Cairo')),
                        const SizedBox(width: 10),
                      ],
                      if (item.instructorOrPlace != null) ...[
                        const Icon(CupertinoIcons.location_solid, size: 12, color: Color(0xFFD97706)),
                        const SizedBox(width: 4),
                        Text(item.instructorOrPlace!, style: const TextStyle(fontSize: 11.5, color: Color(0xFFD97706), fontFamily: 'Cairo')),
                      ],
                    ],
                  ),
                ],
              ],
            ),
          ),
          IconButton(
            icon: const Icon(CupertinoIcons.trash, size: 16, color: Color(0xFF9CA3AF)),
            onPressed: () async {
              await (db.delete(db.eventsTable)..where((t) => t.id.equals(item.id))).go();
            },
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyState() {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 40, horizontal: 20),
      alignment: Alignment.center,
      child: Column(
        children: [
          Icon(CupertinoIcons.book_circle, size: 56, color: theme.colorScheme.onSurfaceVariant.withOpacity(0.4)),
          const SizedBox(height: 12),
          Text(
            'مفيش حصص أو جلسات مذاكرة متسجلة في التصنيف ده',
            textAlign: TextAlign.center,
            style: TextStyle(fontFamily: 'Cairo', fontWeight: FontWeight.w700, fontSize: 14, color: theme.colorScheme.onSurface),
          ),
          const SizedBox(height: 6),
          Text(
            'دوس على "احجز حصة جديدة" أو استخدم الزرار الصوتي السريع وسجّل بالعامية',
            textAlign: TextAlign.center,
            style: TextStyle(fontFamily: 'Cairo', fontSize: 12, color: theme.colorScheme.onSurfaceVariant),
          ),
          const SizedBox(height: 16),
          CupertinoButton(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
            color: theme.colorScheme.surfaceContainerHighest,
            borderRadius: BorderRadius.circular(12),
            onPressed: () => VoiceTextCaptureSheet.show(context),
            child: const Text('تسجيل صوتي ذكي الآن', style: TextStyle(fontFamily: 'Cairo', fontSize: 13, color: Color(0xFF4F46E5), fontWeight: FontWeight.w700)),
          ),
        ],
      ),
    );
  }

  void _showAddClassModal(BuildContext context, {required bool isClass}) {
    final titleCtrl = TextEditingController();
    final subjectCtrl = TextEditingController();
    final placeCtrl = TextEditingController();
    int selectedHour = 17;
    int selectedMinute = 0;
    int selectedDayOffset = 0; // 0 = today, 1 = tomorrow

    showCupertinoModalPopup(
      context: context,
      builder: (ctx) {
        final theme = Theme.of(ctx);
        return Directionality(
          textDirection: TextDirection.rtl,
          child: StatefulBuilder(
            builder: (ctx, setMState) => Container(
              color: theme.colorScheme.surface,
              padding: EdgeInsets.only(
                bottom: MediaQuery.of(ctx).viewInsets.bottom + 20,
                left: 20,
                right: 20,
                top: 18,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    isClass ? 'حجز حصة دراسية جديدة' : 'تحديد جلسة مذاكرة وتركيز',
                    style: TextStyle(fontFamily: 'Cairo', fontWeight: FontWeight.w800, fontSize: 16, color: theme.colorScheme.onSurface),
                  ),
                  const SizedBox(height: 14),
                  CupertinoTextField(
                    controller: titleCtrl,
                    placeholder: isClass ? 'عنوان الحصة (مثال: حصة فيزياء سنتر الأوائل)' : 'عنوان المذاكرة (مثال: حل شيت التفاضل)',
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(color: theme.colorScheme.surfaceContainerHighest, borderRadius: BorderRadius.circular(12)),
                  ),
                  const SizedBox(height: 10),
                  CupertinoTextField(
                    controller: subjectCtrl,
                    placeholder: 'اسم المادة (اختياري، مثل: فيزياء، كيمياء)',
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(color: theme.colorScheme.surfaceContainerHighest, borderRadius: BorderRadius.circular(12)),
                  ),
                  if (isClass) ...[
                    const SizedBox(height: 10),
                    CupertinoTextField(
                      controller: placeCtrl,
                      placeholder: 'اسم المدرس أو المكان (مثال: مستر خالد / سنتر الأوائل)',
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(color: theme.colorScheme.surfaceContainerHighest, borderRadius: BorderRadius.circular(12)),
                    ),
                  ],
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      Text('اليوم:', style: TextStyle(fontFamily: 'Cairo', fontSize: 13, color: theme.colorScheme.onSurface)),
                      const SizedBox(width: 10),
                      CupertinoSlidingSegmentedControl<int>(
                        groupValue: selectedDayOffset,
                        children: const {
                          0: Text('النهاردة', style: TextStyle(fontFamily: 'Cairo', fontSize: 12)),
                          1: Text('بكرة', style: TextStyle(fontFamily: 'Cairo', fontSize: 12)),
                        },
                        onValueChanged: (v) => setMState(() => selectedDayOffset = v ?? 0),
                      ),
                      const Spacer(),
                      Text('الساعة:', style: TextStyle(fontFamily: 'Cairo', fontSize: 13, color: theme.colorScheme.onSurface)),
                      const SizedBox(width: 8),
                      Time12Field(
                        hour24: selectedHour,
                        minute: selectedMinute,
                        onChanged: (h, m) => setMState(() {
                          selectedHour = h;
                          selectedMinute = m;
                        }),
                      ),
                    ],
                ),
                Builder(
                  builder: (_) {
                    final now = DateTime.now();
                    final start = DateTime(now.year, now.month, now.day + selectedDayOffset, selectedHour, selectedMinute);
                    final end = start.add(Duration(minutes: isClass ? 90 : 60));
                    final muslimSettings = ref.read(muslimSettingsProvider);
                    final prayerConflict = PrayerTimeService.checkPrayerConflict(
                      startTime: start,
                      endTime: end,
                      settings: muslimSettings,
                    );
                    if (prayerConflict != null) {
                      return Container(
                        margin: const EdgeInsets.only(top: 10),
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: theme.brightness == Brightness.dark ? const Color(0xFF14301B) : const Color(0xFFE8F5E9),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: theme.brightness == Brightness.dark ? const Color(0xFF2E7D32) : const Color(0xFFA5D6A7)),
                        ),
                        child: Row(
                          children: [
                            Icon(CupertinoIcons.moon_fill, color: theme.brightness == Brightness.dark ? const Color(0xFFA5D6A7) : const Color(0xFF2E7D32), size: 16),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                prayerConflict.message,
                                style: TextStyle(
                                  fontFamily: 'Cairo',
                                  fontSize: 11.5,
                                  color: theme.brightness == Brightness.dark ? const Color(0xFFA5D6A7) : const Color(0xFF1B5E20),
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                          ],
                        ),
                      );
                    }
                    return const SizedBox.shrink();
                  },
                ),
                const SizedBox(height: 16),
                CupertinoButton(
                  color: const Color(0xFF4F46E5),
                  foregroundColor: AppTheme.labelOnFill(const Color(0xFF4F46E5)),
                  borderRadius: BorderRadius.circular(14),
                  onPressed: () async {
                    if (titleCtrl.text.trim().isEmpty) return;
                    final now = DateTime.now();
                    final start = DateTime(now.year, now.month, now.day + selectedDayOffset, selectedHour, selectedMinute);

                    final item = ParsedEventItem(
                      title: titleCtrl.text.trim(),
                      category: isClass ? 'class_lesson' : 'study_session',
                      subjectName: subjectCtrl.text.trim().isNotEmpty ? subjectCtrl.text.trim() : null,
                      instructorOrPlace: placeCtrl.text.trim().isNotEmpty ? placeCtrl.text.trim() : null,
                      startTime: start,
                      durationMinutes: isClass ? 90 : 60,
                    );

                    final db = ref.read(appDatabaseProvider);
                    await db.into(db.eventsTable).insert(item.toCompanion());
                    SmartReminderService.scheduleEventNotifications(item);

                    // Sync to memory provider as well
                    ref.read(fekraProvider.notifier).addEvent(
                          title: item.title,
                          startTime: item.startTime,
                          endTime: item.endTime,
                        );

                    if (ctx.mounted) Navigator.pop(ctx);
                  },
                  child: const Text('حفظ في الجدول والتنبيهات', style: TextStyle(fontFamily: 'Cairo', fontWeight: FontWeight.w700)),
                ),
              ],
            ),
          ),
        ),
      );
    },
  );
}
}

/// بيسأل المستخدم القديم مرحلته مرة واحدة. مش بيمنع أي حاجة: الشاشة شغالة
/// عادي بالكلام المحايد لحد ما يجاوب.
class _StageAskCard extends ConsumerStatefulWidget {
  const _StageAskCard({Key? key}) : super(key: key);

  @override
  ConsumerState<_StageAskCard> createState() => _StageAskCardState();
}

class _StageAskCardState extends ConsumerState<_StageAskCard> {
  bool _dismissed = false;

  @override
  Widget build(BuildContext context) {
    if (_dismissed) return const SizedBox.shrink();
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 10),
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerHighest.withValues(alpha: 0.5),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: theme.colorScheme.outlineVariant),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.school_outlined, size: 16, color: Color(0xFF4F46E5)),
              const SizedBox(width: 6),
              const Expanded(
                child: Text(
                  'إنت في مرحلة إيه؟',
                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800, fontFamily: 'Cairo'),
                ),
              ),
              GestureDetector(
                onTap: () => setState(() => _dismissed = true),
                child: Text(
                  'بعدين',
                  style: TextStyle(fontSize: 11.5, color: theme.colorScheme.onSurfaceVariant),
                ),
              ),
            ],
          ),
          const SizedBox(height: 2),
          Text(
            'عشان الكلام يبقى بتاعك: حصص للمدرسة، محاضرات وكورسات للجامعة والخريجين.',
            style: TextStyle(fontSize: 11.5, color: theme.colorScheme.onSurfaceVariant),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            children: [
              EducationStage.school,
              EducationStage.university,
              EducationStage.graduate,
            ].map((stage) {
              return CupertinoButton(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                minSize: 0,
                color: theme.colorScheme.surface,
                foregroundColor: const Color(0xFF4F46E5),
                onPressed: () {
                  ref.read(fekraProvider.notifier).updateProfile(
                        ref.read(fekraProvider).profile.copyWith(
                              educationStage: stage.storageValue,
                            ),
                      );
                },
                child: Text(
                  stage.label,
                  style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, fontFamily: 'Cairo'),
                ),
              );
            }).toList(),
          ),
        ],
      ),
    );
  }
}
