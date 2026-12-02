import 'package:uuid/uuid.dart';
import '../../../database/app_database.dart';

const _uuid = Uuid();

class SkillStepItem {
  final String id;
  final String roadmapId;
  final int weekNumber;
  final int stepOrder;
  final String title;
  final String description;
  final String resourcePlatform; // 'YouTube', 'Maharah-Tech', 'Coursera', 'FreeCodeCamp', 'Docs'
  final String resourceSearchQuery;
  final String? customUrl;
  final bool isCompleted;
  final String? scheduledEventId;

  SkillStepItem({
    String? id,
    required this.roadmapId,
    required this.weekNumber,
    required this.stepOrder,
    required this.title,
    required this.description,
    this.resourcePlatform = 'YouTube',
    required this.resourceSearchQuery,
    this.customUrl,
    this.isCompleted = false,
    this.scheduledEventId,
  }) : id = id ?? _uuid.v4();

  /// Constructs a validated search URL or opens custom course URL
  String get launchUrl {
    if (customUrl != null && customUrl!.trim().isNotEmpty && customUrl!.startsWith('http')) {
      return customUrl!.trim();
    }

    final query = resourceSearchQuery.trim();
    switch (resourcePlatform.toLowerCase()) {
      case 'youtube':
        return 'https://www.youtube.com/results?search_query=${Uri.encodeComponent(query)}';
      case 'maharah-tech':
        return 'https://maharahtech.gov.eg/course/index.php?search=${Uri.encodeComponent(query)}';
      case 'coursera':
        return 'https://www.coursera.org/search?query=${Uri.encodeComponent(query)}';
      case 'freecodecamp':
        return 'https://www.google.com/search?q=${Uri.encodeComponent("site:freecodecamp.org " + query)}';
      case 'docs':
      default:
        return 'https://www.google.com/search?q=${Uri.encodeComponent(query)}';
    }
  }

  factory SkillStepItem.fromDrift(SkillStepData d) {
    return SkillStepItem(
      id: d.id,
      roadmapId: d.roadmapId,
      weekNumber: d.weekNumber,
      stepOrder: d.stepOrder,
      title: d.title,
      description: d.description,
      resourcePlatform: d.resourcePlatform,
      resourceSearchQuery: d.resourceSearchQuery,
      customUrl: d.customUrl,
      isCompleted: d.isCompleted,
      scheduledEventId: d.scheduledEventId,
    );
  }

  factory SkillStepItem.fromJson(Map<String, dynamic> json, {required String roadmapId, required int weekNumber}) {
    return SkillStepItem(
      id: json['id']?.toString() ?? _uuid.v4(),
      roadmapId: roadmapId,
      weekNumber: json['week_number'] is num ? (json['week_number'] as num).toInt() : weekNumber,
      stepOrder: json['step_order'] is num ? (json['step_order'] as num).toInt() : 1,
      title: json['title']?.toString() ?? 'خطوة تعليمية',
      description: json['description']?.toString() ?? '',
      resourcePlatform: json['resource_platform']?.toString() ?? 'YouTube',
      resourceSearchQuery: json['resource_search_query']?.toString() ?? (json['title']?.toString() ?? ''),
      customUrl: json['custom_url']?.toString(),
      isCompleted: json['is_completed'] == true,
      scheduledEventId: json['scheduled_event_id']?.toString(),
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'roadmap_id': roadmapId,
        'week_number': weekNumber,
        'step_order': stepOrder,
        'title': title,
        'description': description,
        'resource_platform': resourcePlatform,
        'resource_search_query': resourceSearchQuery,
        'custom_url': customUrl,
        'is_completed': isCompleted,
        'scheduled_event_id': scheduledEventId,
      };

  SkillStepItem copyWith({
    bool? isCompleted,
    String? scheduledEventId,
    String? customUrl,
  }) {
    return SkillStepItem(
      id: id,
      roadmapId: roadmapId,
      weekNumber: weekNumber,
      stepOrder: stepOrder,
      title: title,
      description: description,
      resourcePlatform: resourcePlatform,
      resourceSearchQuery: resourceSearchQuery,
      customUrl: customUrl ?? this.customUrl,
      isCompleted: isCompleted ?? this.isCompleted,
      scheduledEventId: scheduledEventId ?? this.scheduledEventId,
    );
  }
}

class WeeklyProjectAndQuiz {
  final int weekNumber;
  final String weekGoal;
  final String weeklyProject;
  final List<String> reviewQuestions;

  const WeeklyProjectAndQuiz({
    required this.weekNumber,
    required this.weekGoal,
    required this.weeklyProject,
    this.reviewQuestions = const [],
  });

  factory WeeklyProjectAndQuiz.fromJson(Map<String, dynamic> json) {
    final rawQuiz = json['review_questions'] as List? ?? [];
    return WeeklyProjectAndQuiz(
      weekNumber: json['week_number'] is num ? (json['week_number'] as num).toInt() : 1,
      weekGoal: json['week_goal']?.toString() ?? 'إتقان مفاهيم الأسبوع الأساسية',
      weeklyProject: json['weekly_project']?.toString() ?? 'تطبيق عملي لمفاهيم الأسبوع',
      reviewQuestions: rawQuiz.map((q) => q.toString()).toList(),
    );
  }

  Map<String, dynamic> toJson() => {
        'week_number': weekNumber,
        'week_goal': weekGoal,
        'weekly_project': weeklyProject,
        'review_questions': reviewQuestions,
      };
}

class SkillRoadmapItem {
  final String id;
  final String? userId;
  final String skillTitle;
  final String currentLevel; // 'beginner', 'intermediate', 'advanced'
  final int dailyMinutes;
  final int targetWeeks;
  final String preferredAnchor; // 'after_isha', 'morning', 'evening'
  final double progressPercent;
  final DateTime createdAt;
  final List<SkillStepItem> steps;
  final List<WeeklyProjectAndQuiz> weeklyExtras;

  SkillRoadmapItem({
    String? id,
    this.userId,
    required this.skillTitle,
    this.currentLevel = 'beginner',
    this.dailyMinutes = 60,
    this.targetWeeks = 4,
    this.preferredAnchor = 'evening',
    this.progressPercent = 0.0,
    DateTime? createdAt,
    this.steps = const [],
    this.weeklyExtras = const [],
  })  : id = id ?? _uuid.v4(),
        createdAt = createdAt ?? DateTime.now();

  int get totalStepsCount => steps.length;
  int get completedStepsCount => steps.where((s) => s.isCompleted).length;

  double get calculatedProgress {
    if (steps.isEmpty) return 0.0;
    return (completedStepsCount / steps.length) * 100.0;
  }

  int get currentWeekNumber {
    for (int w = 1; w <= targetWeeks; w++) {
      final weekSteps = steps.where((s) => s.weekNumber == w);
      if (weekSteps.any((s) => !s.isCompleted)) {
        return w;
      }
    }
    return targetWeeks;
  }

  factory SkillRoadmapItem.fromDrift(
    SkillRoadmapData d, {
    List<SkillStepItem> steps = const [],
    List<WeeklyProjectAndQuiz> weeklyExtras = const [],
  }) {
    return SkillRoadmapItem(
      id: d.id,
      userId: d.userId,
      skillTitle: d.skillTitle,
      currentLevel: d.currentLevel,
      dailyMinutes: d.dailyMinutes,
      targetWeeks: d.targetWeeks,
      preferredAnchor: d.preferredAnchor,
      progressPercent: d.progressPercent,
      createdAt: d.createdAt,
      steps: steps,
      weeklyExtras: weeklyExtras,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'user_id': userId,
        'skill_title': skillTitle,
        'current_level': currentLevel,
        'daily_minutes': dailyMinutes,
        'target_weeks': targetWeeks,
        'preferred_anchor': preferredAnchor,
        'progress_percent': progressPercent,
        'created_at': createdAt.toIso8601String(),
        'steps': steps.map((s) => s.toJson()).toList(),
        'weekly_extras': weeklyExtras.map((w) => w.toJson()).toList(),
      };

  SkillRoadmapItem copyWith({
    double? progressPercent,
    List<SkillStepItem>? steps,
    List<WeeklyProjectAndQuiz>? weeklyExtras,
  }) {
    return SkillRoadmapItem(
      id: id,
      userId: userId,
      skillTitle: skillTitle,
      currentLevel: currentLevel,
      dailyMinutes: dailyMinutes,
      targetWeeks: targetWeeks,
      preferredAnchor: preferredAnchor,
      progressPercent: progressPercent ?? this.progressPercent,
      createdAt: createdAt,
      steps: steps ?? this.steps,
      weeklyExtras: weeklyExtras ?? this.weeklyExtras,
    );
  }
}
