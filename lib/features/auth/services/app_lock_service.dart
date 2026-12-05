import 'package:flutter/foundation.dart';
import 'package:local_auth/local_auth.dart';

/// App lock backed by the phone's own screen lock: fingerprint or face when
/// the device has them, with the device PIN/pattern/password as the fallback
/// (Android's BiometricPrompt handles the choice). No app-specific PIN is
/// created or stored anywhere.
class AppLockService {
  AppLockService._();

  static final LocalAuthentication _auth = LocalAuthentication();

  /// How long the app can stay in the background before it locks again.
  static const Duration backgroundTimeout = Duration(seconds: 60);

  static bool _unlocked = false;
  static DateTime? _backgroundedAt;

  static bool get unlocked => _unlocked;

  static void markBackgrounded() {
    _backgroundedAt = DateTime.now();
  }

  /// Whether a fresh authentication is needed right now.
  static bool needsUnlock({required bool enabled}) {
    if (!enabled) return false;
    if (_unlocked) {
      final bg = _backgroundedAt;
      if (bg != null && DateTime.now().difference(bg) > backgroundTimeout) {
        _unlocked = false;
      }
    }
    return !_unlocked;
  }

  /// True when the phone has any screen lock at all (biometric or
  /// PIN/pattern/password). When false the app cannot be locked.
  static Future<bool> deviceCanLock() async {
    if (kIsWeb) return false;
    try {
      return await _auth.isDeviceSupported();
    } catch (e) {
      debugPrint('AppLock isDeviceSupported failed: $e');
      return false;
    }
  }

  /// Ask the phone to authenticate. Uses whatever the device offers:
  /// fingerprint, face, or the screen-lock PIN/pattern/password.
  /// Returns true on success. Never throws.
  static Future<bool> unlock() async {
    if (kIsWeb) return true;
    try {
      final ok = await _auth.authenticate(
        localizedReason: 'افتح فكرة للمتابعة',
        options: const AuthenticationOptions(
          biometricOnly: false,
          stickyAuth: true,
        ),
      );
      if (ok) {
        _unlocked = true;
        _backgroundedAt = null;
      }
      return ok;
    } catch (e) {
      debugPrint('AppLock unlock failed: $e');
      return false;
    }
  }
}
