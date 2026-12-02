import 'dart:convert';
import 'dart:math';

class AuthResult {
  final String userId;
  final String provider; // 'google' | 'apple' | 'facebook' | 'phone' | 'email' | 'guest'
  final String? displayName;
  final String? phone;
  final String? email;
  final bool isNewUser;

  const AuthResult({
    required this.userId,
    required this.provider,
    this.displayName,
    this.phone,
    this.email,
    this.isNewUser = true,
  });
}

class FekraAuthService {
  // Configuration placeholders for production Supabase + Native SDKs
  static const String supabaseUrl = 'https://YOUR_PROJECT.supabase.co';
  static const String supabaseAnonKey = 'YOUR_SUPABASE_ANON_KEY';
  static const String googleWebClientId = 'YOUR_GOOGLE_WEB_CLIENT_ID.apps.googleusercontent.com';
  static const String googleIosClientId = 'YOUR_GOOGLE_IOS_CLIENT_ID.apps.googleusercontent.com';

  bool get isSupabaseConfigured => !supabaseUrl.contains('YOUR_PROJECT');

  /// Generate cryptographically secure Raw Nonce for Apple & Google Sign-In
  String generateRawNonce([int length = 32]) {
    const charset = '0123456789ABCDEFGHIJKLMNOPQRSTUVXYZabcdefghijklmnopqrstuvwxyz-._';
    final random = Random.secure();
    return List.generate(length, (_) => charset[random.nextInt(charset.length)]).join();
  }

  /// Simple deterministic hash representation for local nonce verification
  String hashNonce(String input) {
    final bytes = utf8.encode(input);
    var hash = 0;
    for (final b in bytes) {
      hash = (hash * 31 + b) & 0x7fffffff;
    }
    return hash.toRadixString(16);
  }

  Future<AuthResult> signInWithGoogle([String? customName]) async {
    await Future.delayed(const Duration(milliseconds: 350));
    return AuthResult(
      userId: 'usr_google_001',
      provider: 'google',
      displayName: customName,
      isNewUser: false,
    );
  }

  Future<AuthResult> signInWithApple([String? customName]) async {
    final rawNonce = generateRawNonce();
    hashNonce(rawNonce);
    await Future.delayed(const Duration(milliseconds: 350));
    return AuthResult(
      userId: 'usr_apple_001',
      provider: 'apple',
      displayName: customName,
      isNewUser: true,
    );
  }

  Future<AuthResult> signInWithFacebook([String? customName]) async {
    await Future.delayed(const Duration(milliseconds: 350));
    return AuthResult(
      userId: 'usr_fb_001',
      provider: 'facebook',
      displayName: customName,
      isNewUser: false,
    );
  }

  Future<void> sendPhoneOtp(String phoneNumberWithCountryCode) async {
    if (phoneNumberWithCountryCode.trim().length < 8) {
      throw Exception('invalid_phone');
    }
    await Future.delayed(const Duration(milliseconds: 300));
  }

  Future<AuthResult> verifyPhoneOtp({
    required String phoneNumber,
    required String otpCode,
  }) async {
    await Future.delayed(const Duration(milliseconds: 300));
    if (otpCode.trim().length != 6) {
      throw Exception('invalid_otp');
    }
    return AuthResult(
      userId: 'usr_phone_${phoneNumber.hashCode.abs()}',
      provider: 'phone',
      phone: phoneNumber,
      isNewUser: true,
    );
  }

  Future<AuthResult> signInAsGuest() async {
    await Future.delayed(const Duration(milliseconds: 200));
    return const AuthResult(
      userId: 'usr_guest_local',
      provider: 'guest',
      isNewUser: true,
    );
  }

  /// Localized Arabic error messages
  static String localizeAuthError(Object error) {
    final msg = error.toString().toLowerCase();
    if (msg.contains('invalid_otp') || msg.contains('otp_expired') || msg.contains('token')) {
      return 'كود التحقق غير صحيح أو انتهت صلاحيته';
    }
    if (msg.contains('invalid_phone')) {
      return 'يرجى إدخال رقم موبايل صحيح';
    }
    if (msg.contains('network') || msg.contains('socket')) {
      return 'يرجى التحقق من اتصال الإنترنت';
    }
    if (msg.contains('already') || msg.contains('exists')) {
      return 'هذا البريد مسجل مسبقاً بطريقة دخول أخرى';
    }
    if (msg.contains('cancel')) {
      return 'تم إلغاء تسجيل الدخول';
    }
    return 'حدث خطأ أثناء تسجيل الدخول، يرجى المحاولة مرة أخرى';
  }
}
