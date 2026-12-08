import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Returning users must not be asked for their profile again.
///
/// The "setup done" flags live only in local SharedPreferences, so a fresh
/// install, cleared data or a second device would re-run onboarding even
/// though the profile is already in the user's cloud state (`user_state`).
/// This checks the cloud copy and, when a named profile exists, sets the local
/// flags so the router skips onboarding and quick setup.
class ProfileRestore {
  ProfileRestore._();

  /// True when the signed-in user already finished setup (locally or in the
  /// cloud). Never throws; on any error it returns the local answer.
  static Future<bool> alreadySetUp() async {
    final prefs = await SharedPreferences.getInstance();
    if (prefs.getBool('hasCompletedProfileSetup') ?? false) return true;
    try {
      final uid = Supabase.instance.client.auth.currentUser?.id;
      if (uid == null) return false;
      final row = await Supabase.instance.client
          .from('user_state')
          .select('state')
          .eq('user_id', uid)
          .maybeSingle()
          .timeout(const Duration(seconds: 8));
      if (row == null) return false;
      final state = row['state'];
      final profile = state is Map ? state['profile'] : null;
      final name = profile is Map ? (profile['fullName'] ?? '').toString().trim() : '';
      if (name.isEmpty) return false;
      // A fresh Google sign-in fills the name only, so the name alone is not
      // proof of setup. Any one filled profile field is: quick setup always
      // writes a profession, and a user who filled his specialization or
      // uploaded a CV has clearly been here before. Requiring the profession
      // specifically sent those users through onboarding again.
      final marks = [
        profile is Map ? (profile['profession'] ?? '').toString().trim() : '',
        profile is Map ? (profile['specialization'] ?? '').toString().trim() : '',
        profile is Map ? (profile['cvPath'] ?? '').toString().trim() : '',
        profile is Map ? (profile['targetSkill'] ?? '').toString().trim() : '',
        profile is Map ? (profile['educationStage'] ?? '').toString().trim() : '',
      ];
      final hasAnyMark = marks.any((m) => m.isNotEmpty);
      if (!hasAnyMark) return false;
      await prefs.setBool('hasCompletedOnboarding', true);
      await prefs.setBool('fekra_has_completed_onboarding', true);
      await prefs.setBool('hasCompletedProfileSetup', true);
      return true;
    } catch (e) {
      debugPrint('ProfileRestore check failed: $e');
      return false;
    }
  }
}
