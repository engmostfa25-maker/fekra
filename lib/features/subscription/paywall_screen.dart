import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/config/app_config.dart';
import 'billing_service.dart';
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
    _billing.dispose();
    _codeCtrl.dispose();
    super.dispose();
  }

  final BillingService _billing = BillingService();
  bool _buying = false;

  @override
  void initState() {
    super.initState();
    _billing.onPending = (p) {
      if (mounted) setState(() => _buying = p);
    };
    _billing.onError = (m) {
      if (!mounted) return;
      setState(() => _buying = false);
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(m, style: const TextStyle(fontFamily: 'Cairo'))));
    };
    _billing.onProUnlocked = () {
      if (!mounted) return;
      // The server verified the purchase; re-read the plan from it.
      ref.read(fekraProvider.notifier).refreshEntitlement();
      setState(() => _buying = false);
      if (Navigator.canPop(context)) Navigator.pop(context);
    };
    _billing.init();
  }

  Future<void> _subscribe() async {
    setState(() => _buying = true);
    await _billing.buy(_selectedPlan == 'annual'
        ? BillingService.annualId
        : BillingService.monthlyId);
    if (mounted) setState(() => _buying = false);
  }

  Future<void> _redeemCode() async {
    final code = _codeCtrl.text.trim().toUpperCase();
    if (code.isEmpty) {
      setState(() => _redeemError = 'اكتب كود التفعيل');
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
        // The redemption granted the plan on the server; re-read it from there.
        ref.read(fekraProvider.notifier).refreshEntitlement();

        if (!mounted) return;

        final durationDays = res['duration_days'] ?? 30;
        final expiresAtStr = res['expires_at'] != null
            ? res['expires_at'].toString().split('T').first
            : '';

        showCupertinoDialog(
          context: context,
          builder: (ctx) => CupertinoAlertDialog(
            title: const Text('🎉 مبروك! فكرة Pro اتفعّلت'),
            content: Text(
              'اشتراكك اتفعّل لمدة $durationDays يوم'
              '${expiresAtStr.isNotEmpty ? " (حتى $expiresAtStr)" : ""}.\n\nاستمتع بـ200 رسالة مساعد في الشهر، والردود الصوتية، ومكالمات التذكير، وخارطة المهارات.',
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
                child: const Text('ابدأ التجربة'),
              ),
            ],
          ),
        );
      } else {
        final err = res is Map ? res['error'] as String? : null;
        setState(() {
          _redeemError = switch (err) {
            'already_redeemed' => 'استخدمت الكود ده قبل كده',
            'expired_code' => 'الكود ده منتهي الصلاحية',
            'code_fully_used' => 'الكود ده استُخدم لأقصى عدد ممكن',
            'not_authenticated' => 'سجّل دخولك الأول وبعدين جرّب الكود',
            _ => 'الكود غير صالح، تأكد منه وحاول تاني',
          };
        });
      }
    } catch (e) {
      setState(() {
        _redeemError =
            'مش قادر أتأكد من الكود مع السيرفر. اتأكد من النت أو إن دالة الكود متفعّلة في Supabase.';
      });
    } finally {
      if (mounted) setState(() => _isRedeeming = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    // باقة Pro مش بتشوف الخطط خالص: مفيش حاجة تشتريها.
    final isPro = ref.watch(fekraProvider.select((st) => st.settings.isPro));
    if (isPro) return _ProActiveScreen();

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
            child: Icon(CupertinoIcons.xmark_circle_fill,
                color: theme.colorScheme.onSurfaceVariant, size: 28),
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
                    padding:
                        const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        colors: [Color(0xFF007AFF), Color(0xFF7C3AED)],
                      ),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: const Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(CupertinoIcons.sparkles,
                            color: Colors.white, size: 16),
                        SizedBox(width: 6),
                        Flexible(
                          child: Text(
                            'مساعد أذكى • صوت ومكالمات',
                            style: TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.bold,
                                fontSize: 12),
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
                    'اختار باقتك وابدأ 🚀',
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
                    'رتّب مصاريفك ومواعيدك وجلساتك، مع مكالمات تذكير تلقائية',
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
                      color: isDark
                          ? const Color(0xFF2E333D)
                          : const Color(0xFFE5E7EB),
                    ),
                    boxShadow: [
                      BoxShadow(
                        color:
                            Colors.black.withValues(alpha: isDark ? 0.2 : 0.03),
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
                        title: 'المساعد الذكي: 200 رسالة في الشهر',
                        subtitle:
                            'الباقة المجانية فيها 30 رسالة في الشهر، وPro بتوصلها لـ200',
                      ),
                      Divider(height: 20, thickness: 0.7),
                      _FeatureRow(
                        icon: CupertinoIcons.speaker_2_fill,
                        color: Color(0xFF5856D6),
                        title: 'ردود صوتية',
                        subtitle:
                            'المساعد بيرد عليك بصوته، مش بنص على الشاشة بس',
                      ),
                      Divider(height: 20, thickness: 0.7),
                      _FeatureRow(
                        icon: CupertinoIcons.phone_fill,
                        color: Color(0xFF34C759),
                        title: 'مكالمات تذكير',
                        subtitle:
                            'شاشة رنين كاملة بتنطق اسم الميعاد والجلسة حتى لو الموبايل مقفول',
                      ),
                      Divider(height: 20, thickness: 0.7),
                      _FeatureRow(
                        icon: CupertinoIcons.map_fill,
                        color: Color(0xFF8B5CF6),
                        title: 'خارطة المهارات بالذكاء الاصطناعي',
                        subtitle:
                            'خطة مذاكرة مفصّلة لكل مهارة، بدل الخطة الجاهزة',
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
                                ? const Color(0xFF007AFF)
                                    .withValues(alpha: isDark ? 0.15 : 0.08)
                                : theme.colorScheme.surface,
                            borderRadius: BorderRadius.circular(20),
                            border: Border.all(
                              color: _selectedPlan == 'annual'
                                  ? const Color(0xFF007AFF)
                                  : (isDark
                                      ? const Color(0xFF2E333D)
                                      : const Color(0xFFE5E7EB)),
                              width: _selectedPlan == 'annual' ? 2 : 1,
                            ),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 8, vertical: 3),
                                decoration: BoxDecoration(
                                  color: const Color(0xFF10B981),
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: const Text(
                                  'توفير 32%',
                                  style: TextStyle(
                                      color: Colors.white,
                                      fontSize: 10,
                                      fontWeight: FontWeight.bold),
                                ),
                              ),
                              const SizedBox(height: 8),
                              const Text('اشتراك سنوي',
                                  style: TextStyle(
                                      fontWeight: FontWeight.bold,
                                      fontSize: 15)),
                              const SizedBox(height: 4),
                              // سعر + وحدة في سطر واحد بيكسر على الشاشات
                              // الضيقة (كان بيعمل شرايط حمرا وصفرا)، فبنستخدم
                              // Wrap: ينزل سطر تاني بدل ما يطلع بره الكارت.
                              Wrap(
                                crossAxisAlignment: WrapCrossAlignment.end,
                                spacing: 4,
                                children: [
                                  Text(
                                    '${AppConfig.annualPriceEgp}',
                                    style: const TextStyle(
                                        fontWeight: FontWeight.w900,
                                        fontSize: 24,
                                        color: Color(0xFF007AFF)),
                                  ),
                                  const Text('ج.م / سنة',
                                      style: TextStyle(
                                          fontSize: 12, color: Colors.grey)),
                                ],
                              ),
                              const SizedBox(height: 4),
                              const Text('ما يعادل 33 ج.م / شهر فقط',
                                  style: TextStyle(
                                      fontSize: 11, color: Color(0xFF10B981))),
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
                                ? const Color(0xFF007AFF)
                                    .withValues(alpha: isDark ? 0.15 : 0.08)
                                : theme.colorScheme.surface,
                            borderRadius: BorderRadius.circular(20),
                            border: Border.all(
                              color: _selectedPlan == 'monthly'
                                  ? const Color(0xFF007AFF)
                                  : (isDark
                                      ? const Color(0xFF2E333D)
                                      : const Color(0xFFE5E7EB)),
                              width: _selectedPlan == 'monthly' ? 2 : 1,
                            ),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 8, vertical: 3),
                                decoration: BoxDecoration(
                                  color: Colors.grey.withValues(alpha: 0.2),
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: const Text(
                                  'مرن شهرياً',
                                  style: TextStyle(
                                      fontSize: 10,
                                      fontWeight: FontWeight.bold),
                                ),
                              ),
                              const SizedBox(height: 8),
                              const Text('اشتراك شهري',
                                  style: TextStyle(
                                      fontWeight: FontWeight.bold,
                                      fontSize: 15)),
                              const SizedBox(height: 4),
                              Wrap(
                                crossAxisAlignment: WrapCrossAlignment.end,
                                spacing: 4,
                                children: [
                                  Text(
                                    '${AppConfig.monthlyPriceEgp}',
                                    style: TextStyle(
                                      fontWeight: FontWeight.w900,
                                      fontSize: 24,
                                      color: theme.colorScheme.onSurface,
                                    ),
                                  ),
                                  const Text('ج.م / شهر',
                                      style: TextStyle(
                                          fontSize: 12, color: Colors.grey)),
                                ],
                              ),
                              const SizedBox(height: 4),
                              const Text('تجديد اختياري كل شهر',
                                  style: TextStyle(
                                      fontSize: 11, color: Colors.grey)),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 24),

                // Google Play Billing
                if (BillingService.supported) ...[
                  CupertinoButton(
                    color: const Color(0xFF007AFF),
                    borderRadius: BorderRadius.circular(18),
                    padding: const EdgeInsets.symmetric(
                        vertical: 14, horizontal: 12),
                    onPressed: _buying ? null : _subscribe,
                    child: _buying
                        ? const CupertinoActivityIndicator(color: Colors.white)
                        : Text(
                            _selectedPlan == 'annual'
                                ? 'اشترك سنوياً عبر Google Play'
                                : 'اشترك شهرياً عبر Google Play',
                            style: const TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.bold,
                                fontSize: 15,
                                fontFamily: 'Cairo'),
                          ),
                  ),
                  CupertinoButton(
                    padding: const EdgeInsets.only(top: 8),
                    onPressed: _billing.restore,
                    child: const Text('استعادة المشتريات',
                        style: TextStyle(fontSize: 13, fontFamily: 'Cairo')),
                  ),
                ] else
                  Text(
                    'الاشتراك متاح من تطبيق الأندرويد عبر Google Play.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                        fontSize: 13,
                        color: theme.colorScheme.onSurfaceVariant),
                  ),
                const SizedBox(height: 24),

                // Promo / Activation Code Section
                Container(
                  padding: const EdgeInsets.all(18),
                  decoration: BoxDecoration(
                    color: theme.colorScheme.surface,
                    borderRadius: BorderRadius.circular(22),
                    border: Border.all(
                      color: isDark
                          ? const Color(0xFF2E333D)
                          : const Color(0xFFE5E7EB),
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          const Icon(CupertinoIcons.ticket_fill,
                              color: Color(0xFF007AFF), size: 20),
                          const SizedBox(width: 8),
                          Flexible(
                            child: Text(
                              'لديك كود تفعيل؟ (Activation Code)',
                              style: TextStyle(
                                  fontWeight: FontWeight.bold,
                                  fontSize: 14,
                                  color: theme.colorScheme.onSurface),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'إذا وصلك كود التفعيل بعد التحويل، أدخله هنا لتفعيل حسابك فوراً:',
                        style: TextStyle(
                            fontSize: 12,
                            color: theme.colorScheme.onSurfaceVariant),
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
                                hintStyle: TextStyle(
                                    fontSize: 13, color: Colors.grey.shade400),
                                filled: true,
                                fillColor:
                                    theme.colorScheme.surfaceContainerHighest,
                                contentPadding: const EdgeInsets.symmetric(
                                    horizontal: 14, vertical: 12),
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
                            padding: const EdgeInsets.symmetric(
                                horizontal: 18, vertical: 12),
                            onPressed: _isRedeeming ? null : _redeemCode,
                            child: _isRedeeming
                                ? const CupertinoActivityIndicator(
                                    color: Colors.white)
                                : const Text('تفعيل الآن',
                                    style: TextStyle(
                                        color: Colors.white,
                                        fontWeight: FontWeight.bold,
                                        fontSize: 13,
                                        fontFamily: 'Cairo')),
                          ),
                        ],
                      ),
                      if (_redeemError != null) ...[
                        const SizedBox(height: 8),
                        Text(
                          _redeemError!,
                          style: const TextStyle(
                              color: Color(0xFFEF4444),
                              fontSize: 12,
                              fontWeight: FontWeight.w600),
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
                style: TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 13.5,
                    color: theme.colorScheme.onSurface),
              ),
              const SizedBox(height: 2),
              Text(
                subtitle,
                style: TextStyle(
                    fontSize: 11.5, color: theme.colorScheme.onSurfaceVariant),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// اللي بيشوفه حساب Pro لو فتح شاشة الخطط بأي طريق.
class _ProActiveScreen extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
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
            child: Icon(CupertinoIcons.xmark_circle_fill,
                color: theme.colorScheme.onSurfaceVariant, size: 28),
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
          child: Padding(
            padding: const EdgeInsets.all(28),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(CupertinoIcons.checkmark_seal_fill,
                    size: 56, color: const Color(0xFF34C759)),
                const SizedBox(height: 14),
                Text(
                  'اشتراكك في فكرة Pro شغال',
                  style: TextStyle(
                      fontFamily: 'Cairo',
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                      color: theme.colorScheme.onSurface),
                ),
                const SizedBox(height: 8),
                Text(
                  '200 رسالة مساعد في الشهر، ومكالمات تذكير. كل حاجة تانية (المصاريف والمواعيد والموجز والخزنة والمزامنة) متاحة لكل الحسابات.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                      fontFamily: 'Cairo',
                      fontSize: 13,
                      height: 1.6,
                      color: theme.colorScheme.onSurfaceVariant),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
