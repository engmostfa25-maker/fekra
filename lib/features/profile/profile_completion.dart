import '../../models/fekra_models.dart';

/// نسبة اكتمال البروفايل، محسوبة من الحقول اللي موجودة فعلاً.
///
/// الأوزان: التخصص ٣٠ (لأن المساعد وخطة المهارات بيقروا منه)، الصورة ٢٥
/// (أول حاجة بتخلي ميرا تبان مألوفة)، الاسم ١٥، الـ CV ١٠، سنة التخرج ١٠،
/// سنين الخبرة ١٠. المجموع ١٠٠.
class ProfileCompletion {
  static const int specializationWeight = 30;
  static const int photoWeight = 25;
  static const int nameWeight = 15;
  static const int cvWeight = 10;
  static const int graduationWeight = 10;
  static const int experienceWeight = 10;

  final int percent;
  final List<String> missing;

  const ProfileCompletion({required this.percent, required this.missing});

  bool get isComplete => percent >= 100;

  /// الخطوة اللي ننصحه بيها دلوقتي: أهم حقل ناقص.
  String? get nextStep => missing.isEmpty ? null : missing.first;

  factory ProfileCompletion.of(UserProfile p) {
    var score = 0;
    final missing = <String>[];

    if (p.specialization.trim().isNotEmpty) {
      score += specializationWeight;
    } else {
      missing.add('التخصص');
    }
    if ((p.avatarUrl ?? '').trim().isNotEmpty) {
      score += photoWeight;
    } else {
      missing.add('الصورة');
    }
    if (p.fullName.trim().isNotEmpty) {
      score += nameWeight;
    } else {
      missing.add('الاسم');
    }
    if ((p.cvPath ?? '').trim().isNotEmpty) {
      score += cvWeight;
    } else {
      missing.add('الـ CV');
    }
    if (p.graduationYear != null) {
      score += graduationWeight;
    } else {
      missing.add('سنة التخرج');
    }
    if (p.yearsExperience != null) {
      score += experienceWeight;
    } else {
      missing.add('سنين الخبرة');
    }

    return ProfileCompletion(percent: score.clamp(0, 100), missing: missing);
  }
}
