import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';

class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({Key? key}) : super(key: key);

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  final PageController _pageController = PageController();
  int _currentPage = 0;

  final List<_OnboardingSlideData> _slides = const [
    _OnboardingSlideData(
      title: 'ميرا.. صاحبتك اللي بتفتكر معاك',
      subtitle:
          'احكيلها يومك، فضفضلها، وراجعوا أهدافك وتقدمك سوا. ميرا بتسمعك بالمصري، بتفتكر المهم، وبتقترح عليك خطوة عملية تناسبك.',
      icon: CupertinoIcons.mic_fill,
      accentColor: Color(0xFF007AFF),
      gradient: [Color(0xFF007AFF), Color(0xFF5856D6)],
      badgeText: '«كان يوم طويل، بس خلصت أول خطوة من هدفي»',
      featureTag: 'يوميات ومتابعة شخصية بالصوت',
    ),
    _OnboardingSlideData(
      title: 'محفظتك وديونك بدقة تامة',
      subtitle:
          'احسب الفائض الحقيقي لمصروفك أو راتبك لتتجنب الإفلاس قبل نهاية الشهر، واعرف بدقة ليك كام وعليك كام في دفتر الأشخاص بنقرة واحدة.',
      icon: CupertinoIcons.creditcard_fill,
      accentColor: Color(0xFF34C759),
      gradient: [Color(0xFF34C759), Color(0xFF30B0C7)],
      badgeText: 'الفائض الحقيقي • تذكير مجمع للمستحقات',
      featureTag: 'إدارة مالية شخصية بلا تعقيد',
    ),
    _OnboardingSlideData(
      title: 'مواعيدك وجلساتك عمرها ما هتروح عليك',
      subtitle:
          'تنبيهات بمكالمات صوتية تنطق اسم ميعادك حتى والموبايل مقفول، مع تثبيت فلكي أوفلاين لمواقيت الصلاة كفواصل إيمانية في جدولك اليومي.',
      icon: CupertinoIcons.phone_fill,
      accentColor: Color(0xFFFF9500),
      gradient: [Color(0xFFFF9500), Color(0xFFFF2D55)],
      badgeText: 'مكالمة تذكير حقيقية 📞 + فواصل الصلاة 🕌',
      featureTag: 'مكالمات Native + مواقيت الصلاة أوفلاين',
    ),
  ];

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  Future<void> _completeOnboarding() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool('hasCompletedOnboarding', true);
      // Also sync backwards compatibility flag
      await prefs.setBool('fekra_has_completed_onboarding', true);
    } catch (e) {
      debugPrint('Error saving hasCompletedOnboarding: $e');
    }
    if (mounted) {
      context.go('/auth');
    }
  }

  void _nextPage() {
    if (_currentPage < _slides.length - 1) {
      _pageController.animateToPage(
        _currentPage + 1,
        duration: const Duration(milliseconds: 350),
        curve: Curves.easeInOutCubic,
      );
    } else {
      _completeOnboarding();
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final isLastPage = _currentPage == _slides.length - 1;

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      body: SafeArea(
        child: Column(
          children: [
            // Top Bar with Skip Button
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Row(
                    children: [
                      Container(
                        width: 34,
                        height: 34,
                        decoration: BoxDecoration(
                          gradient: const LinearGradient(
                            colors: [Color(0xFF007AFF), Color(0xFF5856D6)],
                          ),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: const Icon(CupertinoIcons.sparkles, color: Colors.white, size: 18),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        'فكرة • Fekra',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                          color: theme.colorScheme.onSurface,
                        ),
                      ),
                    ],
                  ),
                  CupertinoButton(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                    color: theme.colorScheme.surfaceContainerHighest,
                    borderRadius: BorderRadius.circular(16),
                    minSize: 0,
                    onPressed: _completeOnboarding,
                    child: Text(
                      'تخطي',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: theme.colorScheme.onSurfaceVariant,
                        fontFamily: 'Cairo',
                      ),
                    ),
                  ),
                ],
              ),
            ),

            // Swipeable PageView Slides
            Expanded(
              child: PageView.builder(
                controller: _pageController,
                itemCount: _slides.length,
                onPageChanged: (index) => setState(() => _currentPage = index),
                itemBuilder: (context, index) {
                  final slide = _slides[index];
                  return Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 8),
                    child: Center(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 480),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            // Soft UI Hero Visual Card
                            Container(
                              width: double.infinity,
                              padding: const EdgeInsets.all(28),
                              decoration: BoxDecoration(
                                color: theme.colorScheme.surface,
                                borderRadius: BorderRadius.circular(32),
                                border: Border.all(color: theme.colorScheme.outlineVariant),
                                boxShadow: [
                                  BoxShadow(
                                    color: slide.accentColor.withValues(alpha: isDark ? 0.2 : 0.08),
                                    blurRadius: 28,
                                    offset: const Offset(0, 12),
                                  ),
                                ],
                              ),
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  // Floating Icon Circle
                                  Container(
                                    width: 80,
                                    height: 80,
                                    decoration: BoxDecoration(
                                      gradient: LinearGradient(
                                        colors: slide.gradient,
                                        begin: Alignment.topLeft,
                                        end: Alignment.bottomRight,
                                      ),
                                      shape: BoxShape.circle,
                                      boxShadow: [
                                        BoxShadow(
                                          color: slide.accentColor.withValues(alpha: 0.35),
                                          blurRadius: 18,
                                          offset: const Offset(0, 6),
                                        ),
                                      ],
                                    ),
                                    child: Icon(slide.icon, color: Colors.white, size: 36),
                                  ),
                                  const SizedBox(height: 20),
                                  // Feature Tag Pill
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                                    decoration: BoxDecoration(
                                      color: slide.accentColor.withValues(alpha: 0.12),
                                      borderRadius: BorderRadius.circular(20),
                                    ),
                                    child: Text(
                                      slide.featureTag,
                                      style: TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w700,
                                        color: slide.accentColor,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(height: 16),
                                  // Sample Badge Bubble
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                                    decoration: BoxDecoration(
                                      color: theme.colorScheme.surfaceContainerHighest,
                                      borderRadius: BorderRadius.circular(16),
                                      border: Border.all(color: theme.colorScheme.outlineVariant),
                                    ),
                                    child: Text(
                                      slide.badgeText,
                                      textAlign: TextAlign.center,
                                      style: TextStyle(
                                        fontSize: 13,
                                        fontWeight: FontWeight.w600,
                                        color: theme.colorScheme.onSurface,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 32),

                            // Text Content
                            Text(
                              slide.title,
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontSize: 24,
                                fontWeight: FontWeight.w800,
                                color: theme.colorScheme.onSurface,
                                height: 1.3,
                              ),
                            ),
                            const SizedBox(height: 12),
                            Text(
                              slide.subtitle,
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontSize: 14,
                                color: theme.colorScheme.onSurfaceVariant,
                                height: 1.5,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),

            // Bottom Navigation & Animated Dot Indicators
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 8, 24, 24),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 480),
                child: Column(
                  children: [
                    // Smooth Dot Indicators
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: List.generate(_slides.length, (index) {
                        final isActive = index == _currentPage;
                        return AnimatedContainer(
                          duration: const Duration(milliseconds: 300),
                          margin: const EdgeInsets.symmetric(horizontal: 4),
                          width: isActive ? 24 : 8,
                          height: 8,
                          decoration: BoxDecoration(
                            color: isActive
                                ? const Color(0xFF007AFF)
                                : theme.colorScheme.outlineVariant,
                            borderRadius: BorderRadius.circular(4),
                          ),
                        );
                      }),
                    ),
                    const SizedBox(height: 20),

                    // Primary Action Button
                    SizedBox(
                      width: double.infinity,
                      child: CupertinoButton(
                        color: const Color(0xFF007AFF),
                        borderRadius: BorderRadius.circular(16),
                        padding: const EdgeInsets.symmetric(vertical: 15),
                        onPressed: _nextPage,
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Text(
                              isLastPage ? 'ابدأ الآن' : 'التالي',
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 16,
                                fontWeight: FontWeight.w700,
                                fontFamily: 'Cairo',
                              ),
                            ),
                            const SizedBox(width: 8),
                            Icon(
                              isLastPage
                                  ? CupertinoIcons.arrow_left
                                  : CupertinoIcons.chevron_back,
                              color: Colors.white,
                              size: 18,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _OnboardingSlideData {
  final String title;
  final String subtitle;
  final IconData icon;
  final Color accentColor;
  final List<Color> gradient;
  final String badgeText;
  final String featureTag;

  const _OnboardingSlideData({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.accentColor,
    required this.gradient,
    required this.badgeText,
    required this.featureTag,
  });
}
