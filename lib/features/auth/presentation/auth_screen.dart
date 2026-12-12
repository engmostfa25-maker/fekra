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
import '../../profile/services/profile_media_service.dart';
import '../services/post_auth_route.dart';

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
  bool _showPhone = false;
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
      // The account copy is read and merged before the app opens. Until then
      // the person waits here; opening an empty dashboard is what made a
      // customer think his data was gone.
      var synced = false;
      try {
        synced = await ref.read(fekraProvider.notifier).syncFromCloud();
      } catch (_) {
        synced = false;
      }
      if (!mounted) return;
      if (!synced) {
        setState(() {
          _isLoading = false;
          _errorMsg =
              'مش قادرين نجيب بيانات حسابك دلوقتي. اتأكد من الإنترنت وجرب تسجيل الدخول تاني — بياناتك على السيرفر زي ما هي ومش هتتأثر.';
        });
        return;
      }
      // الصورة: البروفايل بيتخزن فيه مسار، والرابط الموقّع بيتولد بدري هنا
      // عشان أول فتح على جهاز جديد مايشوفش صورة مكسورة.
      try {
        final uid = Supabase.instance.client.auth.currentUser?.id;
        if (uid != null) {
          unawaited(ProfileMediaService.prefetchAvatar(
            ref.read(fekraProvider).profile.avatarUrl,
            userId: uid,
          ));
        }
      } catch (_) {}
    }

    if (!mounted) return;
    // البروفايل الأول: اللي مسجل قبل كده وبروفايله كامل بيدخل على طول،
    // ومش بيتملى له الإعداد السريع تاني.
    final destination = await routeAfterAuth(ref);
    if (!mounted) return;
    context.go(destination);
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
      } else if (e.message.toLowerCase().contains('banned')) {
        // إيقاف مؤقت، مش حذف: البيانات لسه موجودة والحساب بيرجع لوحده.
        msg = 'حسابك متوقف مؤقتاً. ده مش حذف — بياناتك محفوظة، وترجع بنفس الإيميل بعد ما المدة تخلص.';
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

  static const _brandBlue = Color(0xFF007AFF);
  static const _brandIndigo = Color(0xFF5856D6);

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: theme.scaffoldBackgroundColor,
        body: Stack(
          children: [
            // Soft brand glow behind the header.
            Positioned(
              top: -120,
              left: -60,
              right: -60,
              child: IgnorePointer(
                child: Container(
                  height: 340,
                  decoration: BoxDecoration(
                    gradient: RadialGradient(
                      colors: [
                        _brandBlue.withValues(alpha: isDark ? 0.22 : 0.14),
                        _brandBlue.withValues(alpha: 0),
                      ],
                      radius: 0.75,
                    ),
                  ),
                ),
              ),
            ),
            SafeArea(
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 440),
                  child: ListView(
                    physics: const BouncingScrollPhysics(),
                    keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
                    padding: const EdgeInsets.fromLTRB(22, 28, 22, 24),
                    children: [
                      _brandHeader(theme),
                      const SizedBox(height: 28),
                      if (_errorMsg != null)
                        _banner(_errorMsg!, error: true),
                      if (_infoMsg != null)
                        _banner(_infoMsg!, error: false),
                      _googleButton(theme, isDark),
                      const SizedBox(height: 18),
                      _orDivider(theme),
                      const SizedBox(height: 18),
                      _emailCard(theme),
                      const SizedBox(height: 12),
                      _phoneSection(theme),
                      const SizedBox(height: 10),
                      _guestButton(theme),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _brandHeader(ThemeData theme) {
    return Column(
      children: [
        Container(
          width: 76,
          height: 76,
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              colors: [_brandBlue, _brandIndigo],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            borderRadius: BorderRadius.circular(24),
            boxShadow: [
              BoxShadow(
                color: _brandBlue.withValues(alpha: 0.35),
                blurRadius: 24,
                offset: const Offset(0, 8),
              ),
            ],
          ),
          child: const Icon(CupertinoIcons.sparkles, color: Colors.white, size: 38),
        ),
        const SizedBox(height: 18),
        Text(
          'فكرة • Fekra',
          style: TextStyle(
            fontSize: 28,
            fontWeight: FontWeight.w800,
            color: theme.colorScheme.onSurface,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          '"قولها في ريكورد، وفكرة هترتبلك حياتك"',
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 14,
            height: 1.5,
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          'سجّل دخولك عشان بياناتك تتحفظ وتتزامن على كل أجهزتك.',
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 12.5,
            height: 1.5,
            color: theme.colorScheme.onSurfaceVariant.withValues(alpha: 0.85),
          ),
        ),
      ],
    );
  }

  Widget _banner(String text, {required bool error}) {
    final color = error ? const Color(0xFFFF3B30) : const Color(0xFF10B981);
    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: color.withValues(alpha: 0.35)),
      ),
      child: Row(
        children: [
          Icon(
            error ? CupertinoIcons.exclamationmark_circle_fill : CupertinoIcons.checkmark_circle_fill,
            color: color,
            size: 19,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              text,
              style: TextStyle(
                color: color,
                fontSize: 12.5,
                height: 1.4,
                fontWeight: FontWeight.w700,
                fontFamily: 'Cairo',
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _googleButton(ThemeData theme, bool isDark) {
    final bg = isDark ? const Color(0xFF1F2937) : Colors.white;
    return Material(
      color: bg,
      elevation: isDark ? 0 : 1.5,
      shadowColor: Colors.black.withValues(alpha: 0.18),
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: _isLoading ? null : _signInWithGoogle,
        child: Container(
          height: 54,
          padding: const EdgeInsets.symmetric(horizontal: 16),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: theme.colorScheme.outlineVariant),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              if (_isLoading)
                const SizedBox(width: 22, height: 22, child: CupertinoActivityIndicator())
              else
                const SizedBox(width: 22, height: 22, child: CustomPaint(painter: _GoogleGPainter())),
              const SizedBox(width: 12),
              Flexible(
                child: Text(
                  'المتابعة بحساب Google',
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: isDark ? Colors.white : const Color(0xFF1F1F1F),
                    fontWeight: FontWeight.w700,
                    fontFamily: 'Cairo',
                    fontSize: 15,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _orDivider(ThemeData theme) {
    return Row(
      children: [
        Expanded(child: Divider(color: theme.colorScheme.outlineVariant)),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: Text(
            'أو بالبريد الإلكتروني',
            style: TextStyle(fontSize: 12, color: theme.colorScheme.onSurfaceVariant),
          ),
        ),
        Expanded(child: Divider(color: theme.colorScheme.outlineVariant)),
      ],
    );
  }

  InputDecoration _fieldDecoration(ThemeData theme, String hint, IconData icon, {Widget? suffix}) {
    return InputDecoration(
      hintText: hint,
      hintStyle: TextStyle(fontSize: 13.5, color: theme.colorScheme.onSurfaceVariant),
      prefixIcon: Icon(icon, size: 19, color: theme.colorScheme.onSurfaceVariant),
      suffixIcon: suffix,
      filled: true,
      fillColor: theme.colorScheme.surfaceContainerHighest.withValues(alpha: 0.6),
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 15),
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide.none),
      enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide.none),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: _brandBlue, width: 1.6),
      ),
    );
  }

  Widget _emailCard(ThemeData theme) {
    final scheme = theme.colorScheme;
    Widget tab(String label, bool selected, VoidCallback onTap) => Expanded(
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: onTap,
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 180),
              padding: const EdgeInsets.symmetric(vertical: 10),
              decoration: BoxDecoration(
                color: selected ? scheme.surface : Colors.transparent,
                borderRadius: BorderRadius.circular(11),
                boxShadow: selected
                    ? [BoxShadow(color: Colors.black.withValues(alpha: 0.08), blurRadius: 6, offset: const Offset(0, 2))]
                    : null,
              ),
              alignment: Alignment.center,
              child: Text(
                label,
                style: TextStyle(
                  fontSize: 13.5,
                  fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
                  fontFamily: 'Cairo',
                  color: selected ? scheme.onSurface : scheme.onSurfaceVariant,
                ),
              ),
            ),
          ),
        );
    void setMode(bool signUp) => setState(() {
          _isSignUpMode = signUp;
          _errorMsg = null;
          _infoMsg = null;
        });

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: scheme.surface,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: scheme.outlineVariant),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: const EdgeInsets.all(4),
            decoration: BoxDecoration(
              color: scheme.surfaceContainerHighest.withValues(alpha: 0.7),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Row(
              children: [
                tab('تسجيل الدخول', !_isSignUpMode, () => setMode(false)),
                tab('حساب جديد', _isSignUpMode, () => setMode(true)),
              ],
            ),
          ),
          const SizedBox(height: 14),
          TextField(
            controller: _emailCtrl,
            keyboardType: TextInputType.emailAddress,
            autofillHints: const [AutofillHints.email],
            textDirection: TextDirection.ltr,
            style: const TextStyle(fontSize: 14, fontFamily: 'Cairo'),
            decoration: _fieldDecoration(theme, 'البريد الإلكتروني', CupertinoIcons.mail),
          ),
          const SizedBox(height: 10),
          TextField(
            controller: _passwordCtrl,
            obscureText: _obscurePassword,
            textDirection: TextDirection.ltr,
            autofillHints: const [AutofillHints.password],
            style: const TextStyle(fontSize: 14, fontFamily: 'Cairo'),
            onSubmitted: (_) {
              if (!_isLoading) _submitEmailAuth();
            },
            decoration: _fieldDecoration(
              theme,
              'كلمة المرور (6 أحرف فأكثر)',
              CupertinoIcons.lock,
              suffix: IconButton(
                splashRadius: 18,
                onPressed: () => setState(() => _obscurePassword = !_obscurePassword),
                icon: Icon(
                  _obscurePassword ? CupertinoIcons.eye : CupertinoIcons.eye_slash,
                  size: 19,
                  color: scheme.onSurfaceVariant,
                ),
              ),
            ),
          ),
          const SizedBox(height: 16),
          _primaryButton(
            label: _isSignUpMode ? 'إنشاء الحساب' : 'تسجيل الدخول',
            onPressed: _isLoading ? null : _submitEmailAuth,
            loading: _isLoading,
          ),
        ],
      ),
    );
  }

  Widget _primaryButton({required String label, required VoidCallback? onPressed, bool loading = false}) {
    return Opacity(
      opacity: onPressed == null && !loading ? 0.6 : 1,
      child: Container(
        height: 52,
        decoration: BoxDecoration(
          gradient: const LinearGradient(colors: [_brandBlue, _brandIndigo]),
          borderRadius: BorderRadius.circular(15),
          boxShadow: [
            BoxShadow(color: _brandBlue.withValues(alpha: 0.28), blurRadius: 14, offset: const Offset(0, 5)),
          ],
        ),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            borderRadius: BorderRadius.circular(15),
            onTap: onPressed,
            child: Center(
              child: loading
                  ? const CupertinoActivityIndicator(color: Colors.white)
                  : Text(
                      label,
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w800,
                        fontFamily: 'Cairo',
                        fontSize: 15,
                      ),
                    ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _phoneSection(ThemeData theme) {
    final scheme = theme.colorScheme;
    return Container(
      decoration: BoxDecoration(
        color: scheme.surface,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: scheme.outlineVariant),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          InkWell(
            borderRadius: BorderRadius.circular(22),
            onTap: () => setState(() => _showPhone = !_showPhone),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
              child: Row(
                children: [
                  Icon(CupertinoIcons.phone, size: 19, color: scheme.onSurfaceVariant),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'الدخول برقم الموبايل',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        fontFamily: 'Cairo',
                        color: scheme.onSurface,
                      ),
                    ),
                  ),
                  Icon(
                    _showPhone ? CupertinoIcons.chevron_up : CupertinoIcons.chevron_down,
                    size: 16,
                    color: scheme.onSurfaceVariant,
                  ),
                ],
              ),
            ),
          ),
          if (_showPhone)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Directionality(
                    textDirection: TextDirection.ltr,
                    child: TextField(
                      controller: _phoneCtrl,
                      keyboardType: TextInputType.phone,
                      style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w600, fontFamily: 'Cairo'),
                      decoration: _fieldDecoration(theme, '010XXXXXXXX', CupertinoIcons.device_phone_portrait)
                          .copyWith(prefixText: '🇪🇬 +20  ', prefixStyle: TextStyle(fontWeight: FontWeight.w700, color: scheme.onSurface)),
                    ),
                  ),
                  const SizedBox(height: 12),
                  CupertinoButton(
                    color: scheme.surfaceContainerHighest,
                    borderRadius: BorderRadius.circular(14),
                    padding: const EdgeInsets.symmetric(vertical: 13),
                    onPressed: _isLoading ? null : _sendOtp,
                    child: Text(
                      'ابعت كود التحقق',
                      style: TextStyle(
                        color: scheme.onSurface,
                        fontWeight: FontWeight.w800,
                        fontFamily: 'Cairo',
                        fontSize: 14,
                      ),
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  Widget _guestButton(ThemeData theme) {
    return TextButton.icon(
      onPressed: _isLoading ? null : _signInAsGuest,
      icon: const Icon(CupertinoIcons.arrow_left_circle, size: 18),
      label: const Text(
        'جرّب التطبيق كضيف (الحفظ على جهازك بس)',
        style: TextStyle(fontWeight: FontWeight.w700, fontFamily: 'Cairo', fontSize: 13),
      ),
      style: TextButton.styleFrom(
        foregroundColor: theme.colorScheme.onSurfaceVariant,
        padding: const EdgeInsets.symmetric(vertical: 12),
      ),
    );
  }
}

/// Google "G" mark, drawn so the screen needs no image asset.
class _GoogleGPainter extends CustomPainter {
  const _GoogleGPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width;
    final stroke = s * 0.2;
    final rect = Rect.fromLTWH(stroke / 2, stroke / 2, s - stroke, s - stroke);
    Paint p(Color c) => Paint()
      ..color = c
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.butt;
    const pi = 3.1415926535;
    // Angles in radians, 0 = 3 o'clock, clockwise positive.
    canvas.drawArc(rect, -pi * 0.28, -pi * 0.72, false, p(const Color(0xFFEA4335))); // top, red
    canvas.drawArc(rect, pi * 1.0, pi * 0.5, false, p(const Color(0xFFFBBC05))); // left, yellow
    canvas.drawArc(rect, pi * 0.5, pi * 0.5, false, p(const Color(0xFF34A853))); // bottom, green
    canvas.drawArc(rect, pi * 0.0, pi * 0.5, false, p(const Color(0xFF4285F4))); // right-bottom, blue
    // Horizontal bar of the G.
    canvas.drawRect(
      Rect.fromLTWH(s * 0.5, s * 0.42, s * 0.46, stroke * 0.95),
      Paint()..color = const Color(0xFF4285F4),
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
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
