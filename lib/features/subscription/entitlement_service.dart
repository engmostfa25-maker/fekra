import 'package:supabase_flutter/supabase_flutter.dart';

/// Who is on the paid plan is decided on the server (public.user_subscriptions).
/// Nothing stored on the device, and nothing inside the user's own synced app
/// state, can make an account Pro.
class EntitlementService {
  /// true / false from the server, or null when the server could not be asked
  /// (offline, or the call failed). null means: keep whatever we already had.
  static Future<bool?> fetchActive() async {
    try {
      final client = Supabase.instance.client;
      if (client.auth.currentUser == null) return false;
      final res = await client.rpc('get_my_entitlement');
      if (res is Map) return res['active'] == true;
      return null;
    } catch (_) {
      return null;
    }
  }
}
