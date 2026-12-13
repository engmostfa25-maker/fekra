import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';


/// حالة بوابة البداية.
enum StartupPhase {
  /// بنقرا نسخة الحساب من السيرفر. مفيش أي شاشة تانية وراها.
  loading,

  /// المزامنة فشلت أو النت مش واصل: بنشرح ونعرض "جرب تاني"، مش بنفتح حساب فاضي.
  failed,
}

/// الشاشة الوحيدة اللي العميل بيشوفها قبل ما التطبيق يفتح.
///
/// السبب: أي شاشة بتتفتح قبل ما نسخة الحساب توصل بتعرض بيانات ناقصة أو أصفار،
/// والعميل يفتكر إن بياناته ضاعت. فالبوابة دي بتقفل المدخل لحد ما أول مزامنة
/// تخلص، ولو فشلت بتقول له السبب وتديله زرار يحاول تاني.
class StartupGateView extends StatelessWidget {
  final StartupPhase phase;
  final VoidCallback? onRetry;
  final bool retrying;


  const StartupGateView({
    super.key,
    required this.phase,
    this.onRetry,
    this.retrying = false,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 24),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Container(
                  width: 80,
                  height: 80,
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      colors: [Color(0xFF007AFF), Color(0xFF5856D6)],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    borderRadius: BorderRadius.circular(24),
                    boxShadow: [
                      BoxShadow(
                        color: const Color(0xFF007AFF).withValues(alpha: isDark ? 0.35 : 0.2),
                        blurRadius: 24,
                        offset: const Offset(0, 8),
                      ),
                    ],
                  ),
                  child: const Icon(CupertinoIcons.sparkles, color: Colors.white, size: 40),
                ),
                const SizedBox(height: 20),
                Text(
                  'فكرة • Fekra',
                  style: TextStyle(
                    fontSize: 26,
                    fontWeight: FontWeight.w800,
                    color: theme.colorScheme.onSurface,
                  ),
                ),
                const SizedBox(height: 10),
                if (phase == StartupPhase.loading) ..._loading(theme) else ..._failed(theme),
              ],
            ),
          ),
        ),
      ),
    );
  }

  List<Widget> _loading(ThemeData theme) => [
        Text(
          'بنجهز حسابك…',
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w700,
            color: theme.colorScheme.onSurface,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          'بنجيب بياناتك من حسابك قبل ما نفتح، عشان تشوف كل حاجة كاملة من أول لحظة.',
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 13,
            height: 1.5,
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: 28),
        const CupertinoActivityIndicator(radius: 12),
      ];

  List<Widget> _failed(ThemeData theme) => [
        Icon(Icons.cloud_off_rounded, size: 34, color: theme.colorScheme.onSurfaceVariant),
        const SizedBox(height: 12),
        Text(
          'مش قادرين نفتح حسابك دلوقتي',
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 17,
            fontWeight: FontWeight.w800,
            color: theme.colorScheme.onSurface,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          'الإنترنت مش واصل، أو السيرفر مش بيرد. بياناتك على حسابك زي ما هي ومش هتتأثر — وصّل النت وجرب تاني.',
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 13,
            height: 1.55,
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: 24),
        SizedBox(
          width: double.infinity,
          child: FilledButton(
            onPressed: retrying ? null : onRetry,
            style: FilledButton.styleFrom(
              padding: const EdgeInsets.symmetric(vertical: 14),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            ),
            child: retrying
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                  )
                : const Text('جرب تاني', style: TextStyle(fontWeight: FontWeight.w800)),
          ),
        ),
        const SizedBox(height: 10),
        Text(
          'مش بنفتح التطبيق ببيانات ناقصة، فمستنيين لحد ما حسابك يوصل.',
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 11.5, color: theme.colorScheme.onSurfaceVariant),
        ),
      ];
}
