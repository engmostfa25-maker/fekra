import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:drift/drift.dart' as drift;

import '../../../core/content/stage_vocabulary.dart';
import '../../../database/app_database.dart';
import '../../../models/fekra_models.dart';
import '../../../providers/fekra_provider.dart';
import '../../muslim/models/muslim_settings_model.dart';
import '../../muslim/providers/muslim_provider.dart';

class QuickSetupWizardScreen extends ConsumerStatefulWidget {
  const QuickSetupWizardScreen({Key? key}) : super(key: key);

  @override
  ConsumerState<QuickSetupWizardScreen> createState() => _QuickSetupWizardScreenState();
}

class _QuickSetupWizardScreenState extends ConsumerState<QuickSetupWizardScreen> {
  int _currentStep = 0; // 0 = Profile & Mode, 1 = Wallet & Muslim Mode

  // Step 1 Controllers & State
  late final TextEditingController _nameCtrl;
  String _selectedMode = 'الكل معاً';

  /// المرحلة: بتتسأل هنا كمرحلة، مش كسن، عشان الكلام يتظبط على المستخدم.
  EducationStage _stage = EducationStage.unknown;

  final List<String> _modes = const [
    'عمل ومصاريف شخصية',
    'طالب - حصص ومذاكرة',
    'الكل معاً',
  ];

  // Step 2 Controllers & State
  late final TextEditingController _balanceCtrl;
  bool _isMuslimModeEnabled = true;
  CityPreset _selectedCity = CityPreset.presets.first;
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    // Pre-fill full name from Supabase user metadata if available
    final user = Supabase.instance.client.auth.currentUser;
    final metaName = user?.userMetadata?['full_name'] as String? ??
        user?.userMetadata?['name'] as String? ??
        '';
    // بنملا اللي موجود أصلاً بدل ما نطلب نفس البيانات من الأول.
    final existing = ref.read(fekraProvider).profile;
    _stage = educationStageFrom(existing.educationStage);
    final savedName = existing.fullName.trim();
    _nameCtrl = TextEditingController(text: savedName.isNotEmpty ? savedName : metaName);
    _balanceCtrl = TextEditingController(
      text: existing.monthlySalary > 0 ? existing.monthlySalary.toStringAsFixed(0) : '',
    );
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _balanceCtrl.dispose();
    super.dispose();
  }

  void _nextStep() {
    if (_nameCtrl.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('يرجى إدخال اسمك الكريم للمتابعة')),
      );
      return;
    }
    setState(() => _currentStep = 1);
  }

  Future<void> _saveAndFinish() async {
    setState(() => _isSaving = true);
    final fullName = _nameCtrl.text.trim().isNotEmpty ? _nameCtrl.text.trim() : 'مستخدم فكرة';
    final initialBalance = double.tryParse(_balanceCtrl.text.replaceAll(',', '')) ?? 0.0;
    final isStudent = _selectedMode == 'طالب - حصص ومذاكرة' || _selectedMode == 'الكل معاً';

    try {
      // 1. Update Profile in Riverpod
      final currentProfile = ref.read(fekraProvider).profile;
      ref.read(fekraProvider.notifier).updateProfile(
            currentProfile.copyWith(
              fullName: fullName,
              profession: _selectedMode,
              educationStage:
                  _stage == EducationStage.unknown ? currentProfile.educationStage : _stage.storageValue,
              targetSkill: isStudent ? 'مذاكرة وحصص تعليمية' : currentProfile.targetSkill,
            ),
          );

      // 2. Record initial balance transaction if entered
      if (initialBalance > 0) {
        ref.read(fekraProvider.notifier).addTransaction(
              tx: FekraTransaction(
                id: 'tx_init_${DateTime.now().millisecondsSinceEpoch}',
                amount: initialBalance,
                type: TransactionType.income,
                category: 'رصيد افتتاحي',
                description: 'الرصيد الافتتاحي للمحفظة',
                date: DateTime.now(),
              ),
            );
      }

      // 3. Configure Muslim Mode
      if (_isMuslimModeEnabled) {
        await ref.read(muslimSettingsProvider.notifier).toggleMuslimMode(true);
        await ref.read(muslimSettingsProvider.notifier).selectCity(_selectedCity);
      } else {
        await ref.read(muslimSettingsProvider.notifier).toggleMuslimMode(false);
      }

      // 4. Local Drift SQLite Upsert
      final userId = Supabase.instance.client.auth.currentUser?.id ?? 'local_user';
      try {
        final db = ref.read(appDatabaseProvider);
        await db.customStatement(
          'CREATE TABLE IF NOT EXISTS users (id TEXT PRIMARY KEY, full_name TEXT, usage_mode TEXT, current_balance REAL, is_muslim_mode INTEGER, city_name TEXT, updated_at TEXT);',
        );
        await db.customInsert(
          'INSERT OR REPLACE INTO users (id, full_name, usage_mode, current_balance, is_muslim_mode, city_name, updated_at) VALUES (?, ?, ?, ?, ?, ?, ?)',
          variables: [
            drift.Variable(userId),
            drift.Variable(fullName),
            drift.Variable(_selectedMode),
            drift.Variable(initialBalance),
            drift.Variable(_isMuslimModeEnabled ? 1 : 0),
            drift.Variable(_selectedCity.name),
            drift.Variable(DateTime.now().toIso8601String()),
          ],
        );
      } catch (dbErr) {
        debugPrint('Local Drift user table notice: $dbErr');
      }

      // 5. Supabase public.users Upsert
      try {
        await Supabase.instance.client.from('users').upsert({
          'id': userId,
          'full_name': fullName,
          'usage_mode': _selectedMode,
          'current_balance': initialBalance,
          'is_muslim_mode': _isMuslimModeEnabled,
          'city_name': _selectedCity.name,
          'updated_at': DateTime.now().toIso8601String(),
        });
      } catch (sbErr) {
        debugPrint('Supabase users table sync notice: $sbErr');
      }

      // 6. Save hasCompletedProfileSetup to SharedPreferences
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool('hasCompletedProfileSetup', true);

      // 7. Navigate directly to HomeScreen (Dashboard)
      if (mounted) {
        context.go('/dashboard');
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('حدث خطأ أثناء الحفظ: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  void _showCityPickerSheet() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Container(
        height: MediaQuery.of(context).size.height * 0.65,
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.surface,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
        ),
        child: Column(
          children: [
            const SizedBox(height: 12),
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: Theme.of(context).colorScheme.outlineVariant,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(16),
              child: Text(
                'اختر مدينتك لحساب مواقيت الصلاة بدقة',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  color: Theme.of(context).colorScheme.onSurface,
                ),
              ),
            ),
            Divider(height: 1, color: Theme.of(context).colorScheme.outlineVariant),
            Expanded(
              child: ListView.builder(
                itemCount: CityPreset.presets.length,
                itemBuilder: (context, index) {
                  final preset = CityPreset.presets[index];
                  final isSelected = preset.name == _selectedCity.name;
                  return ListTile(
                    title: Text(
                      preset.name,
                      style: TextStyle(
                        fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                        color: isSelected
                            ? const Color(0xFF007AFF)
                            : Theme.of(context).colorScheme.onSurface,
                      ),
                    ),
                    subtitle: Text('${preset.country} • الهيئة المصرية للمساحة'),
                    trailing: isSelected
                        ? const Icon(CupertinoIcons.checkmark_circle_fill,
                            color: Color(0xFF007AFF))
                        : null,
                    onTap: () {
                      setState(() => _selectedCity = preset);
                      Navigator.pop(ctx);
                    },
                  );
                },
              ),
            ),
          ],
        ),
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
            constraints: const BoxConstraints(maxWidth: 480),
            child: ListView(
              physics: const BouncingScrollPhysics(),
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
              children: [
                const SizedBox(height: 8),

                // Stepper Header
                Row(
                  children: [
                    if (_currentStep == 1)
                      CupertinoButton(
                        padding: EdgeInsets.zero,
                        minSize: 0,
                        onPressed: () => setState(() => _currentStep = 0),
                        child: const Icon(CupertinoIcons.arrow_right, size: 22),
                      ),
                    if (_currentStep == 1) const SizedBox(width: 8),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'الإعداد السريع • الخطوة ${_currentStep + 1} من 2',
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                          ),
                          const SizedBox(height: 6),
                          ClipRRect(
                            borderRadius: BorderRadius.circular(4),
                            child: LinearProgressIndicator(
                              value: (_currentStep + 1) / 2,
                              minHeight: 6,
                              backgroundColor: theme.colorScheme.outlineVariant,
                              valueColor: const AlwaysStoppedAnimation(Color(0xFF007AFF)),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 24),

                // Animated Step Body
                if (_currentStep == 0) _buildStep1ProfileAndMode(theme, isDark),
                if (_currentStep == 1) _buildStep2WalletAndMuslim(theme, isDark),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildStep1ProfileAndMode(ThemeData theme, bool isDark) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Hero Visual Card
        Container(
          padding: const EdgeInsets.all(22),
          decoration: BoxDecoration(
            color: theme.colorScheme.surface,
            borderRadius: BorderRadius.circular(26),
            border: Border.all(color: theme.colorScheme.outlineVariant),
          ),
          child: Column(
            children: [
              Container(
                width: 54,
                height: 54,
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [Color(0xFF007AFF), Color(0xFF5856D6)],
                  ),
                  borderRadius: BorderRadius.circular(16),
                ),
                child: const Icon(CupertinoIcons.person_crop_circle_fill,
                    color: Colors.white, size: 28),
              ),
              const SizedBox(height: 12),
              Text(
                'الملف الشخصي وطبيعة الاستخدام',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                  color: theme.colorScheme.onSurface,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                'عشان فكرة ترتبلك الواجهة المناسبة لاحتياجاتك اليومية بدقة.',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 13, color: theme.colorScheme.onSurfaceVariant),
              ),
            ],
          ),
        ),
        const SizedBox(height: 20),

        // Full Name Input
        Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            color: theme.colorScheme.surface,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: theme.colorScheme.outlineVariant),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'الاسم الكامل',
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  color: theme.colorScheme.onSurface,
                ),
              ),
              const SizedBox(height: 10),
              CupertinoTextField(
                controller: _nameCtrl,
                placeholder: 'اكتب اسمك الكريم...',
                placeholderStyle: TextStyle(color: theme.colorScheme.onSurfaceVariant),
                style: TextStyle(
                  color: theme.colorScheme.onSurface,
                  fontFamily: 'Cairo',
                  fontWeight: FontWeight.w600,
                  fontSize: 15,
                ),
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
                decoration: BoxDecoration(
                  color: theme.colorScheme.surfaceContainerHighest,
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),

        // Selectable Chips: Usage Mode
        Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            color: theme.colorScheme.surface,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: theme.colorScheme.outlineVariant),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'طبيعة الاستخدام الأساسية',
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  color: theme.colorScheme.onSurface,
                ),
              ),
              const SizedBox(height: 12),
              ..._modes.map((mode) {
                final isSelected = _selectedMode == mode;
                return Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(14),
                    onTap: () => setState(() => _selectedMode = mode),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                      decoration: BoxDecoration(
                        color: isSelected
                            ? const Color(0xFF007AFF).withValues(alpha: 0.12)
                            : theme.colorScheme.surfaceContainerHighest,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: isSelected
                              ? const Color(0xFF007AFF)
                              : theme.colorScheme.outlineVariant,
                          width: isSelected ? 1.5 : 1.0,
                        ),
                      ),
                      child: Row(
                        children: [
                          Icon(
                            mode.contains('طالب')
                                ? CupertinoIcons.book_fill
                                : mode.contains('عمل')
                                    ? CupertinoIcons.briefcase_fill
                                    : CupertinoIcons.sparkles,
                            color: isSelected
                                ? const Color(0xFF007AFF)
                                : theme.colorScheme.onSurfaceVariant,
                            size: 20,
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Text(
                              mode,
                              style: TextStyle(
                                fontSize: 14,
                                fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                                color: isSelected
                                    ? const Color(0xFF007AFF)
                                    : theme.colorScheme.onSurface,
                              ),
                            ),
                          ),
                          if (isSelected)
                            const Icon(CupertinoIcons.checkmark_circle_fill,
                                color: Color(0xFF007AFF), size: 20),
                        ],
                      ),
                    ),
                  ),
                );
              }),
              const SizedBox(height: 18),
              Text(
                'إنت في مرحلة إيه؟',
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  color: theme.colorScheme.onSurface,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'عشان التطبيق يستخدم كلامك: حصص للمدرسة، محاضرات وكورسات للجامعة والخريجين.',
                style: TextStyle(fontSize: 11.5, color: theme.colorScheme.onSurfaceVariant),
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  EducationStage.school,
                  EducationStage.university,
                  EducationStage.graduate,
                ].map((stage) {
                  final isSelected = _stage == stage;
                  return InkWell(
                    borderRadius: BorderRadius.circular(12),
                    onTap: () => setState(
                      () => _stage = isSelected ? EducationStage.unknown : stage,
                    ),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
                      decoration: BoxDecoration(
                        color: isSelected
                            ? const Color(0xFF007AFF).withValues(alpha: 0.12)
                            : theme.colorScheme.surfaceContainerHighest,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: isSelected ? const Color(0xFF007AFF) : theme.colorScheme.outlineVariant,
                          width: isSelected ? 1.5 : 1.0,
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            stage.label,
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                              color: isSelected ? const Color(0xFF007AFF) : theme.colorScheme.onSurface,
                            ),
                          ),
                          Text(
                            stage.hint,
                            style: TextStyle(fontSize: 10, color: theme.colorScheme.onSurfaceVariant),
                          ),
                        ],
                      ),
                    ),
                  );
                }).toList(),
              ),
            ],
          ),
        ),
        const SizedBox(height: 24),

        // Next Button
        CupertinoButton(
          color: const Color(0xFF007AFF),
          borderRadius: BorderRadius.circular(16),
          padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 12),
          onPressed: _nextStep,
          child: const Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Flexible(
                child: Text(
                  'متابعة إلى المحفظة ومود المسلم',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w700,
                    fontSize: 15,
                    fontFamily: 'Cairo',
                  ),
                ),
              ),
              SizedBox(width: 8),
              Icon(CupertinoIcons.arrow_left, color: Colors.white, size: 18),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildStep2WalletAndMuslim(ThemeData theme, bool isDark) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Hero Visual Card
        Container(
          padding: const EdgeInsets.all(22),
          decoration: BoxDecoration(
            color: theme.colorScheme.surface,
            borderRadius: BorderRadius.circular(26),
            border: Border.all(color: theme.colorScheme.outlineVariant),
          ),
          child: Column(
            children: [
              Container(
                width: 54,
                height: 54,
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [Color(0xFF34C759), Color(0xFF10B981)],
                  ),
                  borderRadius: BorderRadius.circular(16),
                ),
                child: const Icon(CupertinoIcons.money_dollar_circle_fill,
                    color: Colors.white, size: 28),
              ),
              const SizedBox(height: 12),
              Text(
                'المحفظة وفواصل الصلاة',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                  color: theme.colorScheme.onSurface,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                'عيّن رصيدك الحالي لتتبع الفائض، وفعّل مواقيت الصلاة لتنظيم يومك.',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 13, color: theme.colorScheme.onSurfaceVariant),
              ),
            ],
          ),
        ),
        const SizedBox(height: 20),

        // Initial Balance Input
        Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            color: theme.colorScheme.surface,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: theme.colorScheme.outlineVariant),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'الرصيد الحالي في محفظتك (ج.م)',
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  color: theme.colorScheme.onSurface,
                ),
              ),
              const SizedBox(height: 10),
              CupertinoTextField(
                controller: _balanceCtrl,
                keyboardType: TextInputType.number,
                placeholder: '0.00',
                placeholderStyle: TextStyle(color: theme.colorScheme.onSurfaceVariant),
                prefix: Padding(
                  padding: const EdgeInsets.only(right: 12),
                  child: Text(
                    'ج.م',
                    style: TextStyle(
                      fontWeight: FontWeight.w700,
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ),
                style: TextStyle(
                  color: theme.colorScheme.onSurface,
                  fontFamily: 'Cairo',
                  fontWeight: FontWeight.w700,
                  fontSize: 18,
                ),
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
                decoration: BoxDecoration(
                  color: theme.colorScheme.surfaceContainerHighest,
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),

        // Muslim Mode Toggle & City Picker
        Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            color: theme.colorScheme.surface,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: theme.colorScheme.outlineVariant),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'وضع المسلم (مواقيت الصلاة الخمس)',
                          style: TextStyle(
                            fontSize: 14.5,
                            fontWeight: FontWeight.w700,
                            color: theme.colorScheme.onSurface,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'حساب أوفلاين دقيق بدون إنترنت وفق المساحة المصرية',
                          style: TextStyle(
                            fontSize: 12,
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                  CupertinoSwitch(
                    value: _isMuslimModeEnabled,
                    activeTrackColor: const Color(0xFF10B981),
                    onChanged: (val) => setState(() => _isMuslimModeEnabled = val),
                  ),
                ],
              ),
              if (_isMuslimModeEnabled) ...[
                const SizedBox(height: 14),
                Divider(height: 1, color: theme.colorScheme.outlineVariant),
                const SizedBox(height: 14),
                InkWell(
                  borderRadius: BorderRadius.circular(12),
                  onTap: _showCityPickerSheet,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                    decoration: BoxDecoration(
                      color: theme.colorScheme.surfaceContainerHighest,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(CupertinoIcons.location_solid,
                                  color: Color(0xFF10B981), size: 18),
                              const SizedBox(width: 8),
                              Flexible(
                                child: Text(
                                  _selectedCity.name,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontWeight: FontWeight.w700,
                                    fontSize: 14,
                                    color: theme.colorScheme.onSurface,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        const Text(
                          'تغيير المدينة ←',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: Color(0xFF007AFF),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 24),

        // Save & Finish Button
        CupertinoButton(
          color: const Color(0xFF007AFF),
          borderRadius: BorderRadius.circular(16),
          padding: const EdgeInsets.symmetric(vertical: 15, horizontal: 12),
          onPressed: _isSaving ? null : _saveAndFinish,
          child: _isSaving
              ? const CupertinoActivityIndicator(color: Colors.white)
              : const Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Flexible(
                      child: Text(
                        'حفظ وبدء استخدام فكرة 🚀',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w700,
                          fontSize: 16,
                          fontFamily: 'Cairo',
                        ),
                      ),
                    ),
                  ],
                ),
        ),
      ],
    );
  }
}
