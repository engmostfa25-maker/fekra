import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('Auth & Onboarding Flow Unit Tests', () {
    setUp(() {
      SharedPreferences.setMockInitialValues({});
    });

    test('First launch: hasCompletedOnboarding defaults to false', () async {
      final prefs = await SharedPreferences.getInstance();
      final hasCompletedOnboarding = prefs.getBool('hasCompletedOnboarding') ?? false;
      final hasCompletedProfileSetup = prefs.getBool('hasCompletedProfileSetup') ?? false;

      expect(hasCompletedOnboarding, isFalse);
      expect(hasCompletedProfileSetup, isFalse);
    });

    test('Completing onboarding sets flag to true', () async {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool('hasCompletedOnboarding', true);

      expect(prefs.getBool('hasCompletedOnboarding'), isTrue);
      expect(prefs.getBool('hasCompletedProfileSetup') ?? false, isFalse);
    });

    test('Completing quick setup sets profile setup flag to true', () async {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool('hasCompletedOnboarding', true);
      await prefs.setBool('hasCompletedProfileSetup', true);

      expect(prefs.getBool('hasCompletedOnboarding'), isTrue);
      expect(prefs.getBool('hasCompletedProfileSetup'), isTrue);
    });
  });
}
