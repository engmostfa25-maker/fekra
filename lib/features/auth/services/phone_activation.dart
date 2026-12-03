import 'package:supabase_flutter/supabase_flutter.dart';

/// Turn on once the WhatsApp code delivery is live on the server
/// (Supabase phone provider + send-sms hook + send-whatsapp-otp secrets).
/// While false, nobody is sent to the activation screen.
const bool kRequirePhoneActivation = false;

class PhoneActivation {
  /// True when the signed-in Supabase user still has to confirm a phone.
  static bool needed(Session? session) {
    if (!kRequirePhoneActivation || session == null) return false;
    final user = session.user;
    final confirmed = user.phoneConfirmedAt;
    return confirmed == null || confirmed.isEmpty;
  }

  /// Sends a 6-digit code to the number over WhatsApp (via the server hook).
  static Future<void> sendCode(String e164) async {
    await Supabase.instance.client.auth.updateUser(UserAttributes(phone: e164));
  }

  /// Confirms the code. Throws AuthException when wrong or expired.
  static Future<AuthResponse> verify(String e164, String code) {
    return Supabase.instance.client.auth.verifyOTP(
      type: OtpType.phoneChange,
      phone: e164,
      token: code,
    );
  }
}
