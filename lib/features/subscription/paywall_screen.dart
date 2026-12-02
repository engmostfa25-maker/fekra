import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/config/app_config.dart';
import '../../providers/fekra_provider.dart';

class PaywallScreen extends ConsumerStatefulWidget {
  const PaywallScreen({Key? key}) : super(key: key);

  static Future<void> show(BuildContext context) {
    return Navigator.of(context).push(
      CupertinoPageRoute(builder: (_) => const PaywallScreen()),
    );
  }

  @override
  ConsumerState<PaywallScreen> createState() => _PaywallScreenState();
}

class _PaywallScreenState extends ConsumerState<PaywallScreen> {
  // 'annual' or 'monthly'
  String _selectedPlan = 'annual';
  final TextEditingController _codeCtrl = TextEditingController();
  bool _isRedeeming = false;
  String? _redeemError;

  @override
  void dispose() {
    _codeCtrl.dispose();
    super.dispose();
  }

  void _copyToClipboard(String text, String message) {
    Clipboard.setData(ClipboardData(text: text));
    HapticFeedback.lightImpact();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message, style: const TextStyle(fontFamily: 'Cairo')),
        backgroundColor: const Color(0xFF10B981),
        duration: const Duration(seconds: 2),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  Future<void> _openWhatsAppReceipt() async {
    final state = ref.read(fekraProvider);
    final user = Supabase.instance.client.auth.currentUser;
    final userName = state.profile.fullName.isNotEmpty ? state.profile.fullName : 'مستخدم فكرة';
    final userEmailOrPhone = user?.email ?? user?.phone ?? 'غير مسجل';
    final userId = user?.id ?? 'مستخدم محلي';

    final planLabel = _selectedPlan == 'annual'
        ? 'السنوية (399 ج.م / سنة - الأكثر توفيراً)'
        : 'الشهرية (49 ج.م / شهر)';

    final message = '''
أهلاً فريق فكرة! 👋
قمت بالتحويل للاشتراك في باقة فكرة Pro:
• الخطة: $planLabel
• الاسم: $userName
• الحساب: $userEmailOrPhone
• معرّف الحساب (ID): $userId

مرفق صورة إيصال التحويل لتأكيد التفعيل واستلام كود التفعيل 🚀
''';

    final whatsappUrl = Uri.parse(
      'https://wa.me/${AppConfig.supportWhatsAppNumber}?text=${Uri.encodeComponent(message)}',
    );

    try {
      if (await canLaunchUrl(whatsappUrl)) {
        await launchUrl(whatsappUrl, mode: LaunchMode.externalApplication);
      } else {
        await launchUrl(whatsappUrl, mode: LaunchMode.platformDefault);
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('تعذر فتح واتساب تلقائياً: $e', style: const TextStyle(fontFamily: 'Cairo')),
            backgroundColor: const Color(0xFFEF4444),
          ),
        );
      }
    }
  }

  Future<void> _redeemCode() async {
    final code = _codeCtrl.text.trim().toUpperCase();
    if (code.isEmpty) {
      setState(() => _redeemError = 'برجاء إدخال كود التفعيل');
      return;
    }

    setState(() {
      _isRedeeming = true;
      _redeemError = null;
    });

    try {
      final res = await Supabase.instance.client.rpc(
        'redeem_promo_code',
        params: {'input_code': code},
      );

      final success = res is Map && res['success'] == true;

      if (success) {
        // Unlock Pro in local Riverpod settings
        final s = ref.read(fekraProvider).settings;
        ref.read(fekraProvider.notifier).updateSettings(s.copyWith(isPro: true));

        if (!mounted) return;

        final durationDays = res['duration_days'] ?? 30;
        final expiresAtStr = res['expires_at'] != null ? res['expires_at'].toString().split('T').first : '';

        showCupertinoDialog(
          context: context,
          builder: (ctx) => CupertinoAlertDialog(
            title: const Text('🎉 مبروك! تم تفعيل فكرة Pro'),
            content: Text(
              'تم شحن اشتراكك بنجاح لمدة $durationDays يوم'
              '${expiresAtStr.isNotEmpty ? " (حتى $expiresAtStr)" : ""}.\n\nاستمتع الآن بكافة مزايا الذكاء الاصطناعي والمكالمات الصوتية والمزامنة السحابية غير المحدودة!',
              style: const TextStyle(fontFamily: 'Cairo'),
            ),
            actions: [
              CupertinoDialogAction(
                isDefaultAction: true,
                onPressed: () {
                  Navigator.pop(ctx); // Close dialog
                  if (Navigator.canPop(context)) {
                    Navigator.pop(context); // Close Paywall
                  } else {
                    context.go('/dashboard');
                  }
                },
                child: const Text('ابدأ التجربة الآن'),
              ),
            ],
          ),
        );
      } else {
        setState(() {
          _redeemError = 'الكود غير صالح أو تم استخدامه مسبقاً، يرجى التأكد وإعادة المحاولة';
        });
      }
    } catch (e) {
      setState(() {
        _redeemError = 'تعذر التحقق من الكود مع الخادم. تأكد من اتصالك بالإنترنت أو تفعيل دالة الكود في Supabase.';
      });
    } finally {
      if (mounted) setState(() => _isRedeeming = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: theme.scaffoldBackgroundColor,
        appBar: AppBar(
          backgroundColor: Colors.transparent,
          elevation: 0,
          leading: CupertinoButton(
            padding: EdgeInsets.zero,
            onPressed: () => Navigator.pop(context),
            child: Icon(CupertinoIcons.xmark_circle_fill, color: theme.colorScheme.onSurfaceVariant, size: 28),
          ),
          centerTitle: true,
          title: Text(
            'باقة فكرة Pro',
            style: TextStyle(
              fontWeight: FontWeight.w800,
              fontSize: 18,
              color: theme.colorScheme.onSurface,
            ),
          ),
        ),
        body: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 580),
            child: ListView(
              physics: const BouncingScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 40),
              children: [
                // Header Badge & Hero
                Center(
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        colors: [Color(0xFF007AFF), Color(0xFF7C3AED)],
                      ),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: const Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(CupertinoIcons.sparkles, color: Colors.white, size: 16),
                        SizedBox(width: 6),
                        Flexible(
                          child: Text(
                            'ذكاء اصطناعي بلا حدود • إنتاجية كاملة',
                            style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 12),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                Center(
                  child: Text(
                    'اختر باقتك وانطلق بقوة 🚀',
                    style: TextStyle(
                      fontSize: 24,
                      fontWeight: FontWeight.w900,
                      color: theme.colorScheme.onSurface,
                    ),
                  ),
                ),
                const SizedBox(height: 6),
                Center(
                  child: Text(
                    'تنظيم مصاريفك، جدولك، وحصصك مع مكالمات التذكير التلقائية',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 13,
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ),
                const SizedBox(height: 20),

                // Features List Container
                Container(
                  padding: const EdgeInsets.all(18),
                  decoration: BoxDecoration(
                    color: theme.colorScheme.surface,
                    borderRadius: BorderRadius.circular(24),
                    border: Border.all(
                      color: isDark ? const Color(0xFF2E333D) : const Color(0xFFE5E7EB),
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: isDark ? 0.2 : 0.03),
                        blurRadius: 14,
                        offset: const Offset(0, 4),
                      ),
                    ],
                  ),
                  child: Column(
                    children: const [
                      _FeatureRow(
                        icon: CupertinoIcons.waveform,
                        color: Color(0xFF007AFF),
                        title: 'ذكاء اصطناعي غير محدود (Gemini 2.5 Flash)',
                        subtitle: 'تسجيل صوتي وتحليل متقدم للمصاريف والمواعيد بدون حد يومي',
                      ),
                      Divider(height: 20, thickness: 0.7),
                      _FeatureRow(
                        icon: CupertinoIcons.phone_fill,
                        color: Color(0xFF34C759),
                        title: 'مكالمات تذكير حقيقية (CallKit + Arabic TTS)',
                        subtitle: 'شاشة رنين كاملة ونطق اسم الموعد والحصة صوتياً حتى لو الهاتف مقفول',
                      ),
                      Divider(height: 20, thickness: 0.7),
                      _FeatureRow(
                        icon: CupertinoIcons.moon_stars_fill,
                        color: Color(0xFF00897B),
                        title: 'وضع المسلم الفلكي المتقدم Offline',
                        subtitle: 'مواقيت صلاة مصرية دقيقة وتوجيه المواعيد التلقائي حسب الصلاة',
                      ),
                      Divider(height: 20, thickness: 0.7),
                      _FeatureRow(
                        icon: CupertinoIcons.person_2_fill,
                        color: Color(0xFF8B5CF6),
                        title: 'دفتر حسابات الأشخاص وتقارير PDF',
                        subtitle: 'إدارة السلف، الديون، ومشاركة كشوفات الحساب الأنيقة عبر واتساب',
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 20),

                // Plan Selector Cards (Monthly vs Annual)
                Row(
                  children: [
                    // Annual Plan (Most Popular)
                    Expanded(
                      child: GestureDetector(
                        onTap: () => setState(() => _selectedPlan = 'annual'),
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 200),
                          padding: const EdgeInsets.all(16),
                          decoration: BoxDecoration(
                            color: _selectedPlan == 'annual'
                                ? const Color(0xFF007AFF).withValues(alpha: isDark ? 0.15 : 0.08)
                                : theme.colorScheme.surface,
                            borderRadius: BorderRadius.circular(20),
                            border: Border.all(
                              color: _selectedPlan == 'annual'
                                  ? const Color(0xFF007AFF)
                                  : (isDark ? const Color(0xFF2E333D) : const Color(0xFFE5E7EB)),
                              width: _selectedPlan == 'annual' ? 2 : 1,
                            ),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                decoration: BoxDecoration(
                                  color: const Color(0xFF10B981),
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: const Text(
                                  'توفير 32%',
                                  style: TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.bold),
                                ),
                              ),
                              const SizedBox(height: 8),
                              const Text('اشتراك سنوي', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
                              const SizedBox(height: 4),
                              Row(
                                crossAxisAlignment: CrossAxisAlignment.baseline,
                                textBaseline: TextBaseline.alphabetic,
                                children: [
                                  Text(
                                    '${AppConfig.annualPriceEgp}',
                                    style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 24, color: Color(0xFF007AFF)),
                                  ),
                                  const SizedBox(width: 4),
                                  const Text('ج.م / سنة', style: TextStyle(fontSize: 12, color: Colors.grey)),
                                ],
                              ),
                              const SizedBox(height: 4),
                              const Text('ما يعادل 33 ج.م / شهر فقط', style: TextStyle(fontSize: 11, color: Color(0xFF10B981))),
                            ],
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    // Monthly Plan
                    Expanded(
                      child: GestureDetector(
                        onTap: () => setState(() => _selectedPlan = 'monthly'),
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 200),
                          padding: const EdgeInsets.all(16),
                          decoration: BoxDecoration(
                            color: _selectedPlan == 'monthly'
                                ? const Color(0xFF007AFF).withValues(alpha: isDark ? 0.15 : 0.08)
                                : theme.colorScheme.surface,
                            borderRadius: BorderRadius.circular(20),
                            border: Border.all(
                              color: _selectedPlan == 'monthly'
                                  ? const Color(0xFF007AFF)
                                  : (isDark ? const Color(0xFF2E333D) : const Color(0xFFE5E7EB)),
                              width: _selectedPlan == 'monthly' ? 2 : 1,
                            ),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                decoration: BoxDecoration(
                                  color: Colors.grey.withValues(alpha: 0.2),
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: const Text(
                                  'مرن شهرياً',
                                  style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold),
                                ),
                              ),
                              const SizedBox(height: 8),
                              const Text('اشتراك شهري', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
                              const SizedBox(height: 4),
                              Row(
                                crossAxisAlignment: CrossAxisAlignment.baseline,
                                textBaseline: TextBaseline.alphabetic,
                                children: [
                                  Text(
                                    '${AppConfig.monthlyPriceEgp}',
                                    style: TextStyle(
                                      fontWeight: FontWeight.w900,
                                      fontSize: 24,
                                      color: theme.colorScheme.onSurface,
                                    ),
                                  ),
                                  const SizedBox(width: 4),
                                  const Text('ج.م / شهر', style: TextStyle(fontSize: 12, color: Colors.grey)),
                                ],
                              ),
                              const SizedBox(height: 4),
                              const Text('تجديد اختياري كل شهر', style: TextStyle(fontSize: 11, color: Colors.grey)),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 24),

                // Egyptian Payment Methods Section
                Text(
                  'طرق الدفع المتاحة داخل مصر 🇪🇬',
                  style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15, color: theme.colorScheme.onSurface),
                ),
                const SizedBox(height: 10),

                // Vodafone Cash Card
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: theme.colorScheme.surface,
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: const Color(0xFFE60000).withValues(alpha: 0.2)),
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 42,
                        height: 42,
                        decoration: BoxDecoration(
                          color: const Color(0xFFE60000).withValues(alpha: 0.12),
                          shape: BoxShape.circle,
                        ),
                        child: const Center(
                          child: Text('VC', style: TextStyle(color: Color(0xFFE60000), fontWeight: FontWeight.w900, fontSize: 14)),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text('فودافون كاش (Vodafone Cash)', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13.5)),
                            const SizedBox(height: 2),
                            Text(
                              AppConfig.vodafoneCashNumber,
                              style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14, letterSpacing: 1),
                            ),
                          ],
                        ),
                      ),
                      CupertinoButton(
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
                        color: const Color(0xFFE60000).withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(12),
                        onPressed: () => _copyToClipboard(AppConfig.vodafoneCashNumber, 'تم نسخ رقم فودافون كاش'),
                        child: const Text('نسخ', style: TextStyle(color: Color(0xFFE60000), fontWeight: FontWeight.bold, fontSize: 12)),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 10),

                // InstaPay Card
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: theme.colorScheme.surface,
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: const Color(0xFF6B21A8).withValues(alpha: 0.2)),
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 42,
                        height: 42,
                        decoration: BoxDecoration(
                          color: const Color(0xFF6B21A8).withValues(alpha: 0.12),
                          shape: BoxShape.circle,
                        ),
                        child: const Center(
                          child: Icon(CupertinoIcons.bolt_fill, color: Color(0xFF6B21A8), size: 20),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text('إنستاباي (InstaPay)', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13.5)),
                            const SizedBox(height: 2),
                            Text(
                              AppConfig.instaPayAddress,
                              style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
                            ),
                          ],
                        ),
                      ),
                      CupertinoButton(
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
                        color: const Color(0xFF6B21A8).withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(12),
                        onPressed: () => _copyToClipboard(AppConfig.instaPayAddress, 'تم نسخ عنوان إنستاباي'),
                        child: const Text('نسخ', style: TextStyle(color: Color(0xFF6B21A8), fontWeight: FontWeight.bold, fontSize: 12)),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),

                // Send Receipt via WhatsApp Button
                CupertinoButton(
                  color: const Color(0xFF25D366),
                  borderRadius: BorderRadius.circular(18),
                  padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 12),
                  onPressed: _openWhatsAppReceipt,
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: const [
                      Icon(CupertinoIcons.chat_bubble_2_fill, color: Colors.white, size: 20),
                      SizedBox(width: 8),
                      Flexible(
                        child: Text(
                          'إرسال إيصال الدفع عبر واتساب لتأكيد التفعيل',
                          style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 13.5, fontFamily: 'Cairo'),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 24),

                // Promo / Activation Code Section
                Container(
                  padding: const EdgeInsets.all(18),
                  decoration: BoxDecoration(
                    color: theme.colorScheme.surface,
                    borderRadius: BorderRadius.circular(22),
                    border: Border.all(
                      color: isDark ? const Color(0xFF2E333D) : const Color(0xFFE5E7EB),
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          const Icon(CupertinoIcons.ticket_fill, color: Color(0xFF007AFF), size: 20),
                          const SizedBox(width: 8),
                          Flexible(
                            child: Text(
                              'لديك كود تفعيل؟ (Activation Code)',
                              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14, color: theme.colorScheme.onSurface),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'إذا وصلك كود التفعيل بعد التحويل، أدخله هنا لتفعيل حسابك فوراً:',
                        style: TextStyle(fontSize: 12, color: theme.colorScheme.onSurfaceVariant),
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Expanded(
                            child: TextField(
                              controller: _codeCtrl,
                              textCapitalization: TextCapitalization.characters,
                              decoration: InputDecoration(
                                hintText: 'مثال: FEKRA-8492',
                                hintStyle: TextStyle(fontSize: 13, color: Colors.grey.shade400),
                                filled: true,
                                fillColor: theme.colorScheme.surfaceContainerHighest,
                                contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                                border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(14),
                                  borderSide: BorderSide.none,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          CupertinoButton(
                            color: const Color(0xFF007AFF),
                            borderRadius: BorderRadius.circular(14),
                            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
                            onPressed: _isRedeeming ? null : _redeemCode,
                            child: _isRedeeming
                                ? const CupertinoActivityIndicator(color: Colors.white)
                                : const Text('تفعيل الآن', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 13, fontFamily: 'Cairo')),
                          ),
                        ],
                      ),
                      if (_redeemError != null) ...[
                        const SizedBox(height: 8),
                        Text(
                          _redeemError!,
                          style: const TextStyle(color: Color(0xFFEF4444), fontSize: 12, fontWeight: FontWeight.w600),
                        ),
                      ],
                    ],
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

class _FeatureRow extends StatelessWidget {
  final IconData icon;
  final Color color;
  final String title;
  final String subtitle;

  const _FeatureRow({
    required this.icon,
    required this.color,
    required this.title,
    required this.subtitle,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 36,
          height: 36,
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.12),
            shape: BoxShape.circle,
          ),
          child: Icon(icon, color: color, size: 18),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13.5, color: theme.colorScheme.onSurface),
              ),
              const SizedBox(height: 2),
              Text(
                subtitle,
                style: TextStyle(fontSize: 11.5, color: theme.colorScheme.onSurfaceVariant),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
