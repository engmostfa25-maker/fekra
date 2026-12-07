import '../../models/fekra_models.dart';

/// مرحلة المستخدم التعليمية. مشتقّة من المرحلة نفسها، مش من السن، عشان
/// التطبيق يستخدم الكلام اللي المستخدم بيقوله فعلاً.
enum EducationStage { unknown, school, university, graduate }

EducationStage educationStageFrom(String? raw) {
  switch ((raw ?? '').trim()) {
    case 'school':
      return EducationStage.school;
    case 'university':
      return EducationStage.university;
    case 'graduate':
      return EducationStage.graduate;
    default:
      return EducationStage.unknown;
  }
}

extension EducationStageLabel on EducationStage {
  /// القيمة اللي بتتخزن في البروفايل.
  String get storageValue => name;

  /// اللي بيتعرض في السؤال والإعدادات.
  String get label {
    switch (this) {
      case EducationStage.school:
        return 'مدرسة';
      case EducationStage.university:
        return 'جامعة';
      case EducationStage.graduate:
        return 'خريج';
      case EducationStage.unknown:
        return '';
    }
  }

  String get hint {
    switch (this) {
      case EducationStage.school:
        return 'ابتدائي، إعدادي، أو ثانوي';
      case EducationStage.university:
        return 'كلية أو معهد';
      case EducationStage.graduate:
        return 'خلصت دراسة وبتحضر كورسات أو تدريب';
      case EducationStage.unknown:
        return '';
    }
  }
}

/// كلمات المرحلة: مصدر واحد لكل شاشات التطبيق، عشان «حصة» متبقاش هي الكلمة
/// اللي بتتقال لطالب جامعة أو لخريج.
class StageVocabulary {
  /// الجلسة الواحدة: حصة / محاضرة / كورس / جلسة.
  final String session;
  /// الجمع: حصص / محاضرات / كورسات / جلسات.
  final String sessions;
  /// اللي بيدرّس: مدرس / دكتور / مدرب / المعلّم.
  final String teacher;
  /// الامتحان: امتحان / امتحان أو ميدترم / اختبار.
  final String exam;
  /// المادة الواحدة.
  final String subject;
  /// المواد.
  final String subjects;
  /// المكان اللي بيتدرّس فيه: سنتر / سكشن / تدريب.
  final String section;
  /// زر الحجز: «احجز حصة جديدة» / «سجّل محاضرة جديدة» ...
  String get bookSession => 'احجز $session جديدة';
  /// عنوان الحقل.
  String get sessionTitleHint => 'عنوان $session';
  /// تنبيه قبل الجلسة.
  String get beforeSession => 'تنبيهات تلقائية قبل كل $session بـ 30 دقيقة';

  const StageVocabulary({
    required this.session,
    required this.sessions,
    required this.teacher,
    required this.exam,
    required this.subject,
    required this.subjects,
    required this.section,
  });

  static const StageVocabulary neutral = StageVocabulary(
    session: 'جلسة',
    sessions: 'جلسات',
    teacher: 'المعلّم',
    exam: 'اختبار',
    subject: 'مادة',
    subjects: 'مواد',
    section: 'مكان الدراسة',
  );

  static const StageVocabulary school = StageVocabulary(
    session: 'حصة',
    sessions: 'حصص',
    teacher: 'مدرس',
    exam: 'امتحان',
    subject: 'مادة',
    subjects: 'مواد',
    section: 'سنتر',
  );

  static const StageVocabulary university = StageVocabulary(
    session: 'محاضرة',
    sessions: 'محاضرات',
    teacher: 'دكتور',
    exam: 'امتحان',
    subject: 'مادة',
    subjects: 'مواد',
    section: 'سكشن',
  );

  static const StageVocabulary graduate = StageVocabulary(
    session: 'كورس',
    sessions: 'كورسات',
    teacher: 'مدرب',
    exam: 'اختبار',
    subject: 'مسار',
    subjects: 'مسارات',
    section: 'تدريب',
  );

  static StageVocabulary forStage(EducationStage stage) {
    switch (stage) {
      case EducationStage.school:
        return school;
      case EducationStage.university:
        return university;
      case EducationStage.graduate:
        return graduate;
      case EducationStage.unknown:
        return neutral;
    }
  }

  static StageVocabulary of(UserProfile profile) =>
      forStage(educationStageFrom(profile.educationStage));
}
