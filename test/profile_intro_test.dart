import 'package:flutter_test/flutter_test.dart';

import 'package:fekra/features/profile/profile_intro.dart';

void main() {
  test('الأدمن مايفتحلوش الشيت حتى لو بروفايله فاضي', () {
    expect(
      shouldShowProfileIntro(isAdmin: true, seen: false, specialization: ''),
      isFalse,
    );
  });

  test('اللي الشيت اتفتح له قبل كده مايتفتحلوش تاني', () {
    expect(
      shouldShowProfileIntro(isAdmin: false, seen: true, specialization: ''),
      isFalse,
    );
  });

  test('التخصص لما يكون متسجل مفيش شيت', () {
    expect(
      shouldShowProfileIntro(isAdmin: false, seen: false, specialization: 'مبرمج'),
      isFalse,
    );
  });

  test('حساب جديد من غير تخصص: الشيت بيفتح', () {
    expect(
      shouldShowProfileIntro(isAdmin: false, seen: false, specialization: '   '),
      isTrue,
    );
  });
}
