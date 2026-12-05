import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../models/fekra_models.dart';

/// Keeps the server-side vault_watch row in sync with the app's vault
/// settings. Every sync while the vault is enabled also counts as activity:
/// it refreshes last_activity_at and clears any pending warning/delivery,
/// which is the "open the app to cancel" path.
class VaultWatchService {
  VaultWatchService._();

  static Future<void> sync(EmergencyVaultConfig v) async {
    if (kIsWeb) return;
    try {
      final client = Supabase.instance.client;
      final uid = client.auth.currentUser?.id;
      if (uid == null) return; // local-only session: nothing to watch server-side
      if (!v.enabled) {
        await client.from('vault_watch').delete().eq('user_id', uid);
        return;
      }
      final now = DateTime.now().toUtc().toIso8601String();
      await client.from('vault_watch').upsert({
        'user_id': uid,
        'enabled': true,
        'trusted_name': v.trustedName,
        'trusted_email': v.trustedEmail,
        'trusted_phone': v.trustedPhone,
        'inactivity_days': v.inactivityDays,
        'last_activity_at': now,
        'warn_sent_at': null,
        'delivered_at': null,
        'updated_at': now,
      });
    } catch (e) {
      debugPrint('VaultWatchService.sync failed (will retry on next open): $e');
    }
  }
}
