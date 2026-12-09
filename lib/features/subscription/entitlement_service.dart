import 'package:supabase_flutter/supabase_flutter.dart';

/// Who is on the paid plan is decided on the server (public.user_subscriptions).
/// Nothing stored on the device, and nothing inside the user's own synced app
/// state, can make an account Pro.
class EntitlementService {
  /// What the server says about this account: active or not, and until when.
  /// Returns null when the server could not be asked (offline, or the call
  /// failed), which means: keep whatever we already had.
  static Future<EntitlementSnapshot?> fetch() async {
    try {
      final client = Supabase.instance.client;
      if (client.auth.currentUser == null) {
        return const EntitlementSnapshot(active: false);
      }
      final res = await client.rpc('get_my_entitlement');
      if (res is Map) {
        final expires = res['expires_at']?.toString();
        return EntitlementSnapshot(
          active: res['active'] == true,
          expiresAt: expires,
        );
      }
      return null;
    } catch (_) {
      return null;
    }
  }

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

/// جواب السيرفر عن الباقة: نشطة ولا لأ، وبتنتهي امتى.
class EntitlementSnapshot {
  final bool active;
  final String? expiresAt;
  const EntitlementSnapshot({required this.active, this.expiresAt});
}
