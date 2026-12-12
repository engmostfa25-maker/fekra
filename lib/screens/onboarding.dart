import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../core/theme/app_theme.dart';
import '../providers/fekra_provider.dart';

class OnboardingScreen extends ConsumerStatefulWidget {
  const OnboardingScreen({Key? key}) : super(key: key);

  @override
  ConsumerState<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends ConsumerState<OnboardingScreen> {
  final _nameCtrl = TextEditingController(text: 'ياسين أحمد');
  final _professionCtrl = TextEditingController(text: 'مهندس برمجيات');
  final _salaryCtrl = TextEditingController(text: '18000');
  final _skillCtrl = TextEditingController(text: 'تطوير التطبيقات والذكاء الاصطناعي');
  int _salaryDay = 28;
  bool _isFreelance = false;

  @override
  void dispose() {
    _nameCtrl.dispose();
    _professionCtrl.dispose();
    _salaryCtrl.dispose();
    _skillCtrl.dispose();
    super.dispose();
  }

  void _completeSetup() {
    final current = ref.read(fekraProvider).profile;
    final salary = double.tryParse(_salaryCtrl.text) ?? current.monthlySalary;
    ref.read(fekraProvider.notifier).updateProfile(
          current.copyWith(
            fullName: _nameCtrl.text.trim().isEmpty ? current.fullName : _nameCtrl.text.trim(),
            profession: _professionCtrl.text.trim().isEmpty
                ? current.profession
                : _professionCtrl.text.trim(),
            monthlySalary: salary,
            salaryDay: _salaryDay,
            isFreelance: _isFreelance,
            targetSkill: _skillCtrl.text.trim().isEmpty
                ? current.targetSkill
                : _skillCtrl.text.trim(),
          ),
        );
    context.go('/dashboard');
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
            constraints: const BoxConstraints(maxWidth: 500),
            child: ListView(
              physics: const BouncingScrollPhysics(),
              padding: const EdgeInsets.all(20),
              children: [
                // Apple-style Hero Card
                Container(
                  padding: const EdgeInsets.all(24),
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      colors: [Color(0xFF1C1C1E), Color(0xFF2C2C2E)],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    borderRadius: BorderRadius.circular(24),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.12),
                        blurRadius: 20,
                        offset: const Offset(0, 10),
                      ),
                    ],
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Container(
                            width: 44,
                            height: 44,
                            decoration: BoxDecoration(
                              gradient: const LinearGradient(
                                colors: [Color(0xFF007AFF), Color(0xFF5856D6)],
                              ),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: const Icon(CupertinoIcons.sparkles, color: Colors.white, size: 24),
                          ),
                          const SizedBox(width: 12),
                          const Text(
                            'فكرة • Fekra',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 24,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),
                      const Text(
                        '"قولها في ريكورد، وفكرة هترتبلك حياتك"',
                        style: TextStyle(color: Color(0xFF64D2FF), fontSize: 15, fontWeight: FontWeight.w600),
                      ),
                      const SizedBox(height: 6),
                      const Text(
                        'ميرا مساعدتك الشخصية في الوقت، المصاريف، الالتزامات، دفتر الناس، وأهدافك.',
                        style: TextStyle(color: Colors.white70, fontSize: 13),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 20),

                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  child: Text(
                    'البيانات الأساسية',
                    style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: theme.colorScheme.onSurfaceVariant),
                  ),
                ),

                // iOS Inset Grouped Form
                Container(
                  decoration: BoxDecoration(
                    color: theme.colorScheme.surface,
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: theme.colorScheme.outlineVariant),
                  ),
                  child: Column(
                    children: [
                      _IosFormRow(
                        icon: CupertinoIcons.person_fill,
                        iconColor: const Color(0xFF007AFF),
                        label: 'الاسم',
                        controller: _nameCtrl,
                      ),
                      Divider(height: 1, indent: 52, color: theme.colorScheme.outlineVariant),
                      _IosFormRow(
                        icon: CupertinoIcons.briefcase_fill,
                        iconColor: const Color(0xFF5856D6),
                        label: 'المهنة',
                        controller: _professionCtrl,
                      ),
                      Divider(height: 1, indent: 52, color: theme.colorScheme.outlineVariant),
                      _IosFormRow(
                        icon: CupertinoIcons.money_dollar_circle_fill,
                        iconColor: const Color(0xFF34C759),
                        label: 'الدخل الشهري',
                        controller: _salaryCtrl,
                        isNumber: true,
                      ),
                      Divider(height: 1, indent: 52, color: theme.colorScheme.outlineVariant),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                        child: Row(
                          children: [
                            Container(
                              width: 30,
                              height: 30,
                              decoration: BoxDecoration(
                                color: const Color(0xFFFF9500),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: const Icon(CupertinoIcons.calendar, color: Colors.white, size: 17),
                            ),
                            const SizedBox(width: 12),
                            Expanded(child: Text('يوم نزول الراتب', style: TextStyle(fontSize: 14, color: theme.colorScheme.onSurface))),
                            CupertinoButton(
                              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                              color: theme.colorScheme.surfaceContainerHighest,
                              minSize: 0,
                              onPressed: () {
                                showCupertinoModalPopup(
                                  context: context,
                                  builder: (ctx) => Container(
                                    height: 220,
                                    color: theme.colorScheme.surface,
                                    child: CupertinoPicker(
                                      itemExtent: 36,
                                      scrollController: FixedExtentScrollController(initialItem: _salaryDay - 1),
                                      onSelectedItemChanged: (idx) => setState(() => _salaryDay = idx + 1),
                                      children: List.generate(31, (i) => Center(child: Text('يوم ${i + 1}', style: TextStyle(color: theme.colorScheme.onSurface, fontFamily: 'Cairo')))),
                                    ),
                                  ),
                                );
                              },
                              child: Text(
                                'يوم $_salaryDay',
                                style: const TextStyle(color: Color(0xFF007AFF), fontFamily: 'Cairo'),
                              ),
                            ),
                          ],
                        ),
                      ),
                      Divider(height: 1, indent: 52, color: theme.colorScheme.outlineVariant),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                        child: Row(
                          children: [
                            Container(
                              width: 30,
                              height: 30,
                              decoration: BoxDecoration(
                                color: const Color(0xFFAF52DE),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: const Icon(CupertinoIcons.sparkles, color: Colors.white, size: 17),
                            ),
                            const SizedBox(width: 12),
                            Expanded(child: Text('عمل حر / دخل غير ثابت', style: TextStyle(fontSize: 14, color: theme.colorScheme.onSurface))),
                            CupertinoSwitch(
                              value: _isFreelance,
                              activeTrackColor: const Color(0xFF34C759),
                              onChanged: (v) => setState(() => _isFreelance = v),
                            ),
                          ],
                        ),
                      ),
                      Divider(height: 1, indent: 52, color: theme.colorScheme.outlineVariant),
                      _IosFormRow(
                        icon: CupertinoIcons.book_fill,
                        iconColor: const Color(0xFFFF2D55),
                        label: 'مهارة الإجازة',
                        controller: _skillCtrl,
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 24),
                CupertinoButton(
                  color: const Color(0xFF007AFF),
                  foregroundColor: AppTheme.labelOnFill(const Color(0xFF007AFF)),
                  borderRadius: BorderRadius.circular(14),
                  padding: const EdgeInsets.symmetric(vertical: 15),
                  onPressed: _completeSetup,
                  child: const Text(
                    'حفظ والدخول للوحة التحكم',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, fontFamily: 'Cairo'),
                  ),
                ),
                const SizedBox(height: 10),
                CupertinoButton(
                  color: isDark ? theme.colorScheme.surfaceContainerHighest : Colors.white,
                  borderRadius: BorderRadius.circular(14),
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  onPressed: () => context.go('/dashboard'),
                  child: const Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(CupertinoIcons.bolt_fill, color: Color(0xFF007AFF), size: 18),
                      SizedBox(width: 6),
                      Text(
                        'تجربة سريعة (Guest Mode)',
                        style: TextStyle(color: Color(0xFF007AFF), fontWeight: FontWeight.w600, fontFamily: 'Cairo'),
                      ),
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

class _IosFormRow extends StatelessWidget {
  final IconData icon;
  final Color iconColor;
  final String label;
  final TextEditingController controller;
  final bool isNumber;

  const _IosFormRow({
    required this.icon,
    required this.iconColor,
    required this.label,
    required this.controller,
    this.isNumber = false,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
      child: Row(
        children: [
          Container(
            width: 30,
            height: 30,
            decoration: BoxDecoration(
              color: iconColor,
              borderRadius: BorderRadius.circular(8),
            ),
            child: Icon(icon, color: Colors.white, size: 17),
          ),
          const SizedBox(width: 12),
          SizedBox(
            width: 90,
            child: Text(label, style: TextStyle(fontSize: 14, color: theme.colorScheme.onSurface)),
          ),
          Expanded(
            child: CupertinoTextField(
              controller: controller,
              keyboardType: isNumber ? TextInputType.number : TextInputType.text,
              textAlign: TextAlign.end,
              decoration: null,
              style: TextStyle(color: theme.colorScheme.onSurface, fontFamily: 'Cairo'),
            ),
          ),
        ],
      ),
    );
  }
}
