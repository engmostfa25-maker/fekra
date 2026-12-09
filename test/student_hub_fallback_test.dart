import 'package:fekra/models/fekra_models.dart';
import 'package:fekra/screens/student_hub.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('only skill events become student items; work/medical/personal do not', () {
    const studentCats = ['class_lesson', 'study_session', 'career_skill'];
    expect(studentCats.contains(studentFallbackCategory(EventType.skill)), isTrue);
    for (final t in [EventType.work, EventType.personal, EventType.medical, EventType.finance, EventType.leisure]) {
      expect(studentCats.contains(studentFallbackCategory(t)), isFalse, reason: '$t');
    }
  });
}
