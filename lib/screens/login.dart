import '../features/ai_companion/companion_nav.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../providers/fekra_provider.dart';
import '../services/auth_service.dart';

class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({Key? key}) : super(key: key);

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  final _authService = FekraAuthService();
  final _phoneCtrl = TextEditingController(text: '1012345678');
  final _otpCtrl = TextEditingController();
  bool _isLoading = false;
  bool _otpSent = false;
  String? _errorMsg;

  @override
  void dispose() {
    _phoneCtrl.dispose();
    _otpCtrl.dispose();
    super.dispose();
  }

  Future<void> _handleAuthAction(Future<AuthResult> Function() action) async {
    setState(() {
      _isLoading = true;
      _errorMsg = null;
    });
    try {
      final result = await action();
      ref.read(fekraProvider.notifier).completeAuth(result);
      if (!mounted) return;
      // Smart Auth Gate: returning users go straight to Dashboard, new users to Onboarding
      if (result.isNewUser) {
        context.go('/onboarding');
      } else {
        context.go(kHomeRoute);
      }
    } catch (e) {
      setState(() {
        _errorMsg = FekraAuthService.localizeAuthError(e);
      });
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _sendOtp() async {
    setState(() {
      _isLoading = true;
      _errorMsg = null;
    });
    try {
      await _authService.sendPhoneOtp('+20${_phoneCtrl.text.trim()}');
      setState(() => _otpSent = true);
    } catch (e) {
      setState(() => _errorMsg = FekraAuthService.localizeAuthError(e));
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _verifyOtp() async {
    await _handleAuthAction(
      () => _authService.verifyPhoneOtp(
        phoneNumber: '+20${_phoneCtrl.text.trim()}',
        otpCode: _otpCtrl.text.trim(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 460),
            child: ListView(
              physics: const BouncingScrollPhysics(),
              padding: const EdgeInsets.all(20),
              children: [
                // Hero Brand Card
                Container(
                  padding: const EdgeInsets.all(24),
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      colors: [Color(0xFF1C1C1E), Color(0xFF2C2C2E)],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    borderRadius: BorderRadius.circular(26),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.14),
                        blurRadius: 20,
                        offset: const Offset(0, 10),
                      ),
                    ],
                  ),
                  child: const Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          CircleAvatar(
                            radius: 20,
                            backgroundColor: Color(0xFF007AFF),
                            child: Icon(CupertinoIcons.sparkles, color: Colors.white, size: 20),
                          ),
                          SizedBox(width: 12),
                          Text(
                            'فكرة • Fekra',
                            style: TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.w800),
                          ),
                        ],
                      ),
                      SizedBox(height: 12),
                      Text(
                        '«قولها في ريكورد، وفكرة هترتبلك حياتك»',
                        style: TextStyle(color: Color(0xFF64D2FF), fontSize: 14.5, fontWeight: FontWeight.w600),
                      ),
                      SizedBox(height: 6),
                      Text(
                        'سجّل دخولك لحفظ ومزامنة بياناتك المالية ومواعيدك بأمان تام.',
                        style: TextStyle(color: Colors.white70, fontSize: 12.5),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 18),

                if (_errorMsg != null)
                  Container(
                    margin: const EdgeInsets.only(bottom: 14),
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: const Color(0xFFFFECEB),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Row(
                      children: [
                        const Icon(CupertinoIcons.exclamationmark_circle_fill, color: Color(0xFFFF3B30), size: 18),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            _errorMsg!,
                            style: const TextStyle(color: Color(0xFFD70015), fontSize: 12.5, fontWeight: FontWeight.w600),
                          ),
                        ),
                      ],
                    ),
                  ),

                // Phone OTP Card
                Container(
                  padding: const EdgeInsets.all(18),
                  decoration: BoxDecoration(
                    color: theme.colorScheme.surface,
                    borderRadius: BorderRadius.circular(22),
                    border: Border.all(color: theme.colorScheme.outlineVariant),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        'تسجيل الدخول برقم الموبايل (OTP)',
                        style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: theme.colorScheme.onSurface),
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                            decoration: BoxDecoration(
                              color: theme.colorScheme.surfaceContainerHighest,
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Text(
                              '+20',
                              style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14, color: theme.colorScheme.onSurface),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: CupertinoTextField(
                              controller: _phoneCtrl,
                              keyboardType: TextInputType.phone,
                              placeholder: '10XXXXXXXX',
                              placeholderStyle: TextStyle(color: theme.colorScheme.onSurfaceVariant),
                              style: TextStyle(color: theme.colorScheme.onSurface, fontFamily: 'Cairo'),
                              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                              decoration: BoxDecoration(
                                color: theme.colorScheme.surfaceContainerHighest,
                                borderRadius: BorderRadius.circular(12),
                              ),
                            ),
                          ),
                        ],
                      ),
                      if (_otpSent) ...[
                        const SizedBox(height: 12),
                        CupertinoTextField(
                          controller: _otpCtrl,
                          keyboardType: TextInputType.number,
                          maxLength: 6,
                          textAlign: TextAlign.center,
                          placeholder: 'أدخل كود التحقق (6 أرقام)',
                          placeholderStyle: TextStyle(color: theme.colorScheme.onSurfaceVariant),
                          style: TextStyle(letterSpacing: 6, fontWeight: FontWeight.w700, fontSize: 18, color: theme.colorScheme.onSurface),
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          decoration: BoxDecoration(
                            color: theme.colorScheme.surfaceContainerHighest,
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        const SizedBox(height: 6),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            CupertinoButton(
                              padding: EdgeInsets.zero,
                              minSize: 0,
                              onPressed: () => _otpCtrl.text = '123456',
                              child: const Text(
                                'تعبئة تلقائية تجريبية (123456)',
                                style: TextStyle(fontSize: 11.5, fontFamily: 'Cairo'),
                              ),
                            ),
                            CupertinoButton(
                              padding: EdgeInsets.zero,
                              minSize: 0,
                              onPressed: () => setState(() => _otpSent = false),
                              child: Text(
                                'تغيير الرقم',
                                style: TextStyle(fontSize: 11.5, color: theme.colorScheme.onSurfaceVariant, fontFamily: 'Cairo'),
                              ),
                            ),
                          ],
                        ),
                      ],
                      const SizedBox(height: 12),
                      CupertinoButton(
                        color: const Color(0xFF007AFF),
                        borderRadius: BorderRadius.circular(14),
                        padding: const EdgeInsets.symmetric(vertical: 13),
                        onPressed: _isLoading ? null : (_otpSent ? _verifyOtp : _sendOtp),
                        child: _isLoading
                            ? const CupertinoActivityIndicator(color: Colors.white)
                            : Text(
                                _otpSent ? 'تحقق والدخول الآن' : 'إرسال كود التحقق (SMS)',
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.w700,
                                  fontFamily: 'Cairo',
                                ),
                              ),
                      ),
                    ],
                  ),
                ),

                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  child: Row(
                    children: [
                      Expanded(child: Divider(color: theme.colorScheme.outlineVariant)),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                        child: Text('أو الدخول السريع عبر', style: TextStyle(fontSize: 12, color: theme.colorScheme.onSurfaceVariant)),
                      ),
                      Expanded(child: Divider(color: theme.colorScheme.outlineVariant)),
                    ],
                  ),
                ),

                // Equal-prominence Social Auth Buttons (App Store compliant)
                CupertinoButton(
                  color: const Color(0xFF1C1C1E),
                  borderRadius: BorderRadius.circular(14),
                  padding: const EdgeInsets.symmetric(vertical: 13),
                  onPressed: _isLoading ? null : () => _handleAuthAction(_authService.signInWithApple),
                  child: const Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.apple, color: Colors.white, size: 22),
                      SizedBox(width: 8),
                      Text(
                        'تسجيل الدخول عبر Apple',
                        style: TextStyle(color: Colors.white, fontWeight: FontWeight.w600, fontFamily: 'Cairo'),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 10),
                CupertinoButton(
                  color: isDark ? theme.colorScheme.surfaceContainerHighest : Colors.white,
                  borderRadius: BorderRadius.circular(14),
                  padding: const EdgeInsets.symmetric(vertical: 13),
                  onPressed: _isLoading ? null : () => _handleAuthAction(_authService.signInWithGoogle),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Icon(CupertinoIcons.globe, color: Color(0xFFEA4335), size: 20),
                      const SizedBox(width: 8),
                      Text(
                        'المتابعة عبر Google',
                        style: TextStyle(color: isDark ? Colors.white : Colors.black, fontWeight: FontWeight.w600, fontFamily: 'Cairo'),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 10),
                CupertinoButton(
                  color: const Color(0xFF1877F2),
                  borderRadius: BorderRadius.circular(14),
                  padding: const EdgeInsets.symmetric(vertical: 13),
                  onPressed: _isLoading ? null : () => _handleAuthAction(_authService.signInWithFacebook),
                  child: const Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.facebook, color: Colors.white, size: 20),
                      SizedBox(width: 8),
                      Text(
                        'المتابعة عبر Facebook',
                        style: TextStyle(color: Colors.white, fontWeight: FontWeight.w600, fontFamily: 'Cairo'),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),

                // Guest Mode
                CupertinoButton(
                  onPressed: _isLoading ? null : () => _handleAuthAction(_authService.signInAsGuest),
                  child: Text(
                    'الدخول كضيف (تجربة محلية فورية بدون حساب)',
                    style: TextStyle(color: theme.colorScheme.primary, fontSize: 13.5, fontWeight: FontWeight.w600, fontFamily: 'Cairo'),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
