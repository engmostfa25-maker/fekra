import 'dart:async';

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../providers/fekra_provider.dart';
import '../../../services/auth_service.dart';
import '../services/phone_activation.dart';
import '../services/profile_restore.dart';

class AuthScreen extends ConsumerStatefulWidget {
  const AuthScreen({Key? key}) : super(key: key);

  @override
  ConsumerState<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends ConsumerState<AuthScreen> {
  final TextEditingController _emailCtrl = TextEditingController();
  final TextEditingController _passwordCtrl = TextEditingController();
  final TextEditingController _phoneCtrl = TextEditingController();

  bool _isSignUpMode = false;
  bool _obscurePassword = true;
  bool _isLoading = false;
  String? _errorMsg;
  String? _infoMsg;
  StreamSubscription<AuthState>? _authSub;

  @override
  void initState() {
    super.initState();
    // Google sign-in returns through a deep link; the session arrives here.
    // The OAuth return can land in a fresh process/activity (the OS may kill
    // the app while the browser is open), so do not depend on in-memory flags:
    // any sign-in seen while this screen is up completes the login.
    try {
      final auth = Supabase.instance.client.auth;
      _authSub = auth.onAuthStateChange.listen((data) {
        if (data.event != AuthChangeEvent.signedIn || data.session == null) return;
        _onGoogleSession(data.session!);
      });
      final existing = auth.currentSession;
      if (existing != null) {
        WidgetsBinding.instance.addPostFrameCallback((_) => _onGoogleSession(existing));
      }
    } catch (_) {}
  }

  bool _sessionHandled = false;

  void _onGoogleSession(Session session) {
    if (_sessionHandled) return;
    // Only OAuth returns are handled here; email/phone flows navigate themselves.
    if (session.user.appMetadata['provider'] != 'google') return;
    _sessionHandled = true;
    final user = session.user;
    ref.read(fekraProvider.notifier).completeAuth(
          AuthResult(
            userId: user.id,
            provider: (user.appMetadata['provider'] as String?) ?? 'google',
            email: user.email,
            displayName: (user.userMetadata?['full_name'] ?? user.userMetadata?['name']) as String?,
            isNewUser: false,
          ),
        );
    if (!mounted) return;
    if (PhoneActivation.needed(session)) {
      context.go('/activate-phone');
    } else {
      unawaited(_handlePostAuthNavigation());
    }
  }

  @override
  void dispose() {
    _authSub?.cancel();
    _emailCtrl.dispose();
    _passwordCtrl.dispose();
    _phoneCtrl.dispose();
    super.dispose();
  }

  String _formatEgyptianPhone(String raw) {
    var digits = raw.replaceAll(RegExp(r'\D'), '');
    if (digits.startsWith('20')) {
      digits = digits.substring(2);
    }
    if (digits.startsWith('0')) {
      digits = digits.substring(1);
    }
    return '+20$digits';
  }

  Future<void> _handlePostAuthNavigation() async {
    // Local flag first, then the cloud copy, so a returning user (fresh
    // install, cleared data, other device) skips setup.
    final hasCompletedProfileSetup = await ProfileRestore.alreadySetUp();
    if (hasCompletedProfileSetup) {
      try {
        await ref.read(fekraProvider.notifier).syncFromCloud().timeout(const Duration(seconds: 8));
      } catch (_) {}
    }

    if (!mounted) return;
    if (!hasCompletedProfileSetup) {
      context.go('/quick-setup');
    } else {
      context.go('/dashboard');
    }
  }

  // 1. Real Email & Password Auth (Supabase)
  Future<void> _submitEmailAuth() async {
    final email = _emailCtrl.text.trim();
    final password = _passwordCtrl.text.trim();

    if (email.isEmpty || !email.contains('@')) {
      setState(() {
        _errorMsg = 'يرجى إدخال بريد إلكتروني صحيح';
        _infoMsg = null;
      });
      return;
    }
    if (password.length < 6) {
      setState(() {
        _errorMsg = 'كلمة المرور يجب أن تكون 6 أحرف على الأقل';
        _infoMsg = null;
      });
      return;
    }

    setState(() {
      _isLoading = true;
      _errorMsg = null;
      _infoMsg = null;
    });

    try {
      final auth = Supabase.instance.client.auth;
      if (_isSignUpMode) {
        final res = await auth.signUp(email: email, password: password);
        if (res.session == null) {
          if (mounted) {
            setState(() {
              _isLoading = false;
              _infoMsg = 'تم إنشاء الحساب بنجاح! تفقد بريدك الإلكتروني لتأكيد الحساب ثم سجل الدخول، أو اضغط "تجربة التطبيق كضيف" للمتابعة فوراً.';
              _isSignUpMode = false;
            });
          }
          return;
        }
        ref.read(fekraProvider.notifier).completeAuth(
              AuthResult(
                userId: res.user?.id ?? email,
                provider: 'email',
                email: email,
                isNewUser: true,
              ),
            );
      } else {
        final res = await auth.signInWithPassword(email: email, password: password);
        ref.read(fekraProvider.notifier).completeAuth(
              AuthResult(
                userId: res.user?.id ?? email,
                provider: 'email',
                email: email,
                isNewUser: false,
              ),
            );
      }
      await _handlePostAuthNavigation();
    } on AuthException catch (e) {
      String msg = e.message;
      if (e.message.toLowerCase().contains('invalid login credentials')) {
        msg = 'البريد الإلكتروني أو كلمة المرور غير صحيحة';
      } else if (e.message.toLowerCase().contains('email not confirmed')) {
        msg = 'يرجى تأكيد بريدك الإلكتروني أولاً من الرسالة المرسلة إليك';
      } else if (e.message.toLowerCase().contains('already registered')) {
        msg = 'هذا البريد مسجل بالفعل — جرّب تسجيل الدخول';
      }
      if (mounted) setState(() => _errorMsg = msg);
    } catch (e) {
      if (mounted) {
        setState(() => _errorMsg = 'تعذر الاتصال بخادم المصادقة. تأكد من اتصالك بالإنترنت.');
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  // 2. Real Google OAuth (no fake login fallback)
  Future<void> _signInWithGoogle() async {
    setState(() {
      _isLoading = true;
      _errorMsg = null;
      _infoMsg = null;
    });
    try {
      final launched = await Supabase.instance.client.auth.signInWithOAuth(
        OAuthProvider.google,
        redirectTo: 'io.supabase.fekra://login-callback/',
      );
      if (!launched && mounted) {
        setState(() => _errorMsg = 'تعذر فتح تسجيل الدخول عبر Google.');
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _errorMsg = 'تسجيل الدخول عبر Google غير مفعّل في إعدادات الخادم حالياً. استخدم البريد الإلكتروني أو المتابعة كضيف.';
        });
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  // 3. Real Phone OTP (no fake fallback)
  Future<void> _sendOtp() async {
    final rawPhone = _phoneCtrl.text.trim();
    if (rawPhone.isEmpty) {
      setState(() => _errorMsg = 'يرجى إدخال رقم الهاتف');
      return;
    }
    final formatted = _formatEgyptianPhone(rawPhone);
    if (formatted.length < 12) {
      setState(() => _errorMsg = 'يرجى إدخال رقم هاتف مصري صحيح (مثال: 01012345678)');
      return;
    }

    setState(() {
      _isLoading = true;
      _errorMsg = null;
      _infoMsg = null;
    });

    try {
      await Supabase.instance.client.auth.signInWithOtp(phone: formatted);
      if (!mounted) return;
      _showOtpVerificationSheet(formatted);
    } catch (e) {
      if (mounted) {
        setState(() {
          _errorMsg = 'خدمة رسائل SMS OTP غير مفعّلة حالياً على الخادم. يرجى التسجيل بالبريد الإلكتروني أو الدخول كضيف.';
        });
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  void _showOtpVerificationSheet(String formattedPhone) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => _OtpVerificationBottomSheet(
        phoneNumber: formattedPhone,
        onSuccess: () async {
          Navigator.pop(ctx);
          await _handlePostAuthNavigation();
        },
      ),
    );
  }

  // 4. Guest Mode (Local-First)
  Future<void> _signInAsGuest() async {
    setState(() {
      _isLoading = true;
      _errorMsg = null;
      _infoMsg = null;
    });
    try {
      ref.read(fekraProvider.notifier).completeAuth(
            const AuthResult(
              userId: 'usr_guest_local',
              provider: 'guest',
              isNewUser: true,
            ),
          );

      await _handlePostAuthNavigation();
    } catch (e) {
      if (mounted) setState(() => _errorMsg = 'حدث خطأ أثناء الدخول كضيف.');
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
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
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
              children: [
                const SizedBox(height: 8),
                // App Brand Hero Header
                Container(
                  padding: const EdgeInsets.all(22),
                  decoration: BoxDecoration(
                    color: theme.colorScheme.surface,
                    borderRadius: BorderRadius.circular(28),
                    border: Border.all(color: theme.colorScheme.outlineVariant),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: isDark ? 0.25 : 0.04),
                        blurRadius: 18,
                        offset: const Offset(0, 6),
                      ),
                    ],
                  ),
                  child: Column(
                    children: [
                      Container(
                        width: 56,
                        height: 56,
                        decoration: BoxDecoration(
                          gradient: const LinearGradient(
                            colors: [Color(0xFF007AFF), Color(0xFF5856D6)],
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                          ),
                          borderRadius: BorderRadius.circular(16),
                          boxShadow: [
                            BoxShadow(
                              color: const Color(0xFF007AFF).withValues(alpha: 0.3),
                              blurRadius: 12,
                              offset: const Offset(0, 4),
                            ),
                          ],
                        ),
                        child: const Icon(CupertinoIcons.sparkles, color: Colors.white, size: 28),
                      ),
                      const SizedBox(height: 14),
                      Text(
                        'مرحباً بك في فكرة',
                        style: TextStyle(
                          fontSize: 22,
                          fontWeight: FontWeight.w800,
                          color: theme.colorScheme.onSurface,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'سجّل دخولك لحفظ ومزامنة محفظتك، ديونك، ومواعيدك بأمان.',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 13,
                          color: theme.colorScheme.onSurfaceVariant,
                          height: 1.4,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 18),

                // Error Message Banner
                if (_errorMsg != null)
                  Container(
                    margin: const EdgeInsets.only(bottom: 14),
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: const Color(0xFFFFECEB),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: const Color(0xFFFF3B30).withValues(alpha: 0.3)),
                    ),
                    child: Row(
                      children: [
                        const Icon(CupertinoIcons.exclamationmark_circle_fill,
                            color: Color(0xFFFF3B30), size: 18),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            _errorMsg!,
                            style: const TextStyle(
                              color: Color(0xFFD70015),
                              fontSize: 12.5,
                              fontWeight: FontWeight.w600,
                              fontFamily: 'Cairo',
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),

                // Info Message Banner
                if (_infoMsg != null)
                  Container(
                    margin: const EdgeInsets.only(bottom: 14),
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: const Color(0xFFECFDF5),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: const Color(0xFF10B981).withValues(alpha: 0.35)),
                    ),
                    child: Row(
                      children: [
                        const Icon(CupertinoIcons.checkmark_circle_fill,
                            color: Color(0xFF10B981), size: 18),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            _infoMsg!,
                            style: const TextStyle(
                              color: Color(0xFF065F46),
                              fontSize: 12.5,
                              fontWeight: FontWeight.w600,
                              fontFamily: 'Cairo',
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),

                // Email & Password Card (Active on Supabase)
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
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Flexible(
                            child: Text(
                              _isSignUpMode ? 'إنشاء حساب جديد' : 'تسجيل الدخول بالبريد',
                              style: TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w800,
                                color: theme.colorScheme.onSurface,
                              ),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          CupertinoButton(
                            padding: EdgeInsets.zero,
                            minimumSize: Size.zero,
                            onPressed: () => setState(() {
                              _isSignUpMode = !_isSignUpMode;
                              _errorMsg = null;
                              _infoMsg = null;
                            }),
                            child: Text(
                              _isSignUpMode ? 'لديك حساب؟ دخول' : 'حساب جديد؟',
                              style: const TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w700,
                                fontFamily: 'Cairo',
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      CupertinoTextField(
                        controller: _emailCtrl,
                        keyboardType: TextInputType.emailAddress,
                        placeholder: 'البريد الإلكتروني (example@mail.com)',
                        placeholderStyle: TextStyle(fontSize: 13, color: theme.colorScheme.onSurfaceVariant),
                        style: TextStyle(color: theme.colorScheme.onSurface, fontFamily: 'Cairo', fontSize: 13.5),
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
                        decoration: BoxDecoration(
                          color: theme.colorScheme.surfaceContainerHighest,
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                      const SizedBox(height: 10),
                      CupertinoTextField(
                        controller: _passwordCtrl,
                        obscureText: _obscurePassword,
                        placeholder: 'كلمة المرور (6 أحرف فأكثر)',
                        placeholderStyle: TextStyle(fontSize: 13, color: theme.colorScheme.onSurfaceVariant),
                        style: TextStyle(color: theme.colorScheme.onSurface, fontFamily: 'Cairo', fontSize: 13.5),
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
                        suffix: CupertinoButton(
                          padding: const EdgeInsets.symmetric(horizontal: 10),
                          minimumSize: Size.zero,
                          onPressed: () => setState(() => _obscurePassword = !_obscurePassword),
                          child: Icon(
                            _obscurePassword ? CupertinoIcons.eye : CupertinoIcons.eye_slash,
                            size: 18,
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                        decoration: BoxDecoration(
                          color: theme.colorScheme.surfaceContainerHighest,
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                      const SizedBox(height: 14),
                      CupertinoButton(
                        color: const Color(0xFF007AFF),
                        borderRadius: BorderRadius.circular(14),
                        padding: const EdgeInsets.symmetric(vertical: 13),
                        onPressed: _isLoading ? null : _submitEmailAuth,
                        child: _isLoading
                            ? const CupertinoActivityIndicator(color: Colors.white)
                            : Text(
                                _isSignUpMode ? 'إنشاء الحساب' : 'تسجيل الدخول',
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.w700,
                                  fontFamily: 'Cairo',
                                  fontSize: 14.5,
                                ),
                              ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),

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
                        'تسجيل برقم الموبايل (SMS OTP)',
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          color: theme.colorScheme.onSurface,
                        ),
                      ),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                            decoration: BoxDecoration(
                              color: theme.colorScheme.surfaceContainerHighest,
                              borderRadius: BorderRadius.circular(14),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Text('🇪🇬', style: TextStyle(fontSize: 15)),
                                const SizedBox(width: 5),
                                Text(
                                  '+20',
                                  style: TextStyle(
                                    fontWeight: FontWeight.w700,
                                    fontSize: 13.5,
                                    color: theme.colorScheme.onSurface,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: CupertinoTextField(
                              controller: _phoneCtrl,
                              keyboardType: TextInputType.phone,
                              placeholder: '010XXXXXXXX',
                              placeholderStyle:
                                  TextStyle(color: theme.colorScheme.onSurfaceVariant),
                              style: TextStyle(
                                color: theme.colorScheme.onSurface,
                                fontFamily: 'Cairo',
                                fontWeight: FontWeight.w600,
                              ),
                              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
                              decoration: BoxDecoration(
                                color: theme.colorScheme.surfaceContainerHighest,
                                borderRadius: BorderRadius.circular(14),
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      CupertinoButton(
                        color: theme.colorScheme.surfaceContainerHighest,
                        borderRadius: BorderRadius.circular(14),
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        onPressed: _isLoading ? null : _sendOtp,
                        child: Text(
                          'إرسال كود التحقق (OTP)',
                          style: TextStyle(
                            color: theme.colorScheme.onSurface,
                            fontWeight: FontWeight.w700,
                            fontFamily: 'Cairo',
                            fontSize: 13.5,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),

                // Divider
                Row(
                  children: [
                    Expanded(child: Divider(color: theme.colorScheme.outlineVariant)),
                    Flexible(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 10),
                        child: Text(
                          'أو الدخول السريع',
                          style: TextStyle(fontSize: 12, color: theme.colorScheme.onSurfaceVariant),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ),
                    Expanded(child: Divider(color: theme.colorScheme.outlineVariant)),
                  ],
                ),
                const SizedBox(height: 14),

                // Google Sign-In
                CupertinoButton(
                  color: isDark ? theme.colorScheme.surfaceContainerHighest : Colors.white,
                  borderRadius: BorderRadius.circular(14),
                  padding: const EdgeInsets.symmetric(vertical: 13, horizontal: 12),
                  onPressed: _isLoading ? null : _signInWithGoogle,
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Icon(CupertinoIcons.globe, color: Color(0xFFEA4335), size: 20),
                      const SizedBox(width: 8),
                      Flexible(
                        child: Text(
                          'المتابعة عبر Google',
                          style: TextStyle(
                            color: isDark ? Colors.white : Colors.black87,
                            fontWeight: FontWeight.w600,
                            fontFamily: 'Cairo',
                            fontSize: 14,
                          ),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),

                // Anonymous Guest Mode Button (Local-First)
                Container(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: const Color(0xFF007AFF).withValues(alpha: 0.3),
                    ),
                  ),
                  child: CupertinoButton(
                    padding: const EdgeInsets.symmetric(vertical: 13, horizontal: 12),
                    onPressed: _isLoading ? null : _signInAsGuest,
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const Icon(CupertinoIcons.bolt_fill, color: Color(0xFF007AFF), size: 18),
                        const SizedBox(width: 6),
                        Flexible(
                          child: Text(
                            'تجربة التطبيق كضيف (حفظ محلي)',
                            style: TextStyle(
                              color: theme.colorScheme.primary,
                              fontSize: 13.5,
                              fontWeight: FontWeight.w700,
                              fontFamily: 'Cairo',
                            ),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 24),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _OtpVerificationBottomSheet extends ConsumerStatefulWidget {
  final String phoneNumber;
  final VoidCallback onSuccess;

  const _OtpVerificationBottomSheet({
    Key? key,
    required this.phoneNumber,
    required this.onSuccess,
  }) : super(key: key);

  @override
  ConsumerState<_OtpVerificationBottomSheet> createState() =>
      _OtpVerificationBottomSheetState();
}

class _OtpVerificationBottomSheetState extends ConsumerState<_OtpVerificationBottomSheet> {
  final TextEditingController _otpCtrl = TextEditingController();
  bool _isVerifying = false;
  String? _error;

  @override
  void dispose() {
    _otpCtrl.dispose();
    super.dispose();
  }

  Future<void> _verifyOtp() async {
    final code = _otpCtrl.text.trim();
    if (code.length != 6) {
      setState(() => _error = 'يرجى إدخال كود التحقق المكون من 6 أرقام');
      return;
    }

    setState(() {
      _isVerifying = true;
      _error = null;
    });

    try {
      final res = await Supabase.instance.client.auth.verifyOTP(
        type: OtpType.sms,
        token: code,
        phone: widget.phoneNumber,
      );

      ref.read(fekraProvider.notifier).completeAuth(
            AuthResult(
              userId: res.user?.id ?? widget.phoneNumber,
              provider: 'phone',
              phone: widget.phoneNumber,
              isNewUser: false,
            ),
          );

      widget.onSuccess();
    } catch (e) {
      if (mounted) setState(() => _error = 'كود التحقق غير صحيح أو منتهي الصلاحية.');
    } finally {
      if (mounted) setState(() => _isVerifying = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;

    return Container(
      padding: EdgeInsets.fromLTRB(24, 24, 24, 24 + bottomInset),
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Center(
            child: Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: theme.colorScheme.outlineVariant,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),
          const SizedBox(height: 18),
          Text(
            'أدخل كود التحقق (OTP)',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w800,
              color: theme.colorScheme.onSurface,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            'تم إرسال كود التحقق في رسالة SMS إلى ${widget.phoneNumber}',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 12.5,
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 18),

          if (_error != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Text(
                _error!,
                textAlign: TextAlign.center,
                style: const TextStyle(color: Color(0xFFFF3B30), fontSize: 12.5),
              ),
            ),

          CupertinoTextField(
            controller: _otpCtrl,
            keyboardType: TextInputType.number,
            maxLength: 6,
            textAlign: TextAlign.center,
            autofocus: true,
            placeholder: '••••••',
            placeholderStyle: TextStyle(color: theme.colorScheme.onSurfaceVariant),
            style: TextStyle(
              letterSpacing: 10,
              fontSize: 22,
              fontWeight: FontWeight.w800,
              color: theme.colorScheme.onSurface,
            ),
            padding: const EdgeInsets.symmetric(vertical: 14),
            decoration: BoxDecoration(
              color: theme.colorScheme.surfaceContainerHighest,
              borderRadius: BorderRadius.circular(16),
            ),
          ),
          const SizedBox(height: 18),

          CupertinoButton(
            color: const Color(0xFF007AFF),
            borderRadius: BorderRadius.circular(14),
            padding: const EdgeInsets.symmetric(vertical: 14),
            onPressed: _isVerifying ? null : _verifyOtp,
            child: _isVerifying
                ? const CupertinoActivityIndicator(color: Colors.white)
                : const Text(
                    'تأكيد والدخول',
                    style: TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w700,
                      fontFamily: 'Cairo',
                      fontSize: 15,
                    ),
                  ),
          ),
        ],
      ),
    );
  }
}
