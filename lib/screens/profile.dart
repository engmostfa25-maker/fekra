import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/cupertino.dart';
import 'package:image_picker/image_picker.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../models/fekra_models.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../providers/fekra_provider.dart';
import '../core/utils/time_format.dart';
import '../features/profile/services/profile_media_service.dart';
import '../features/suggestions/gap_finder.dart';
import '../features/suggestions/gap_suggestion_service.dart';
import '../widgets/time_picker_12h.dart';

class ProfileScreen extends ConsumerStatefulWidget {
  const ProfileScreen({Key? key}) : super(key: key);

  @override
  ConsumerState<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends ConsumerState<ProfileScreen> {
  static const List<String> _weekDays = [
    'السبت',
    'الأحد',
    'الإثنين',
    'الثلاثاء',
    'الأربعاء',
    'الخميس',
    'الجمعة',
  ];

  late TextEditingController _nameCtrl;
  late TextEditingController _profCtrl;
  late TextEditingController _salaryCtrl;
  late TextEditingController _skillCtrl;
  late TextEditingController _specCtrl;
  late TextEditingController _gradCtrl;
  late TextEditingController _expCtrl;
  bool _isUploading = false;

  /// رابط الصورة الجاهز للعرض. بيتولد من المسار المتخزن في البروفايل،
  /// ومش بنكتبه في البروفايل عشان مايتحفظش رابط بينتهي.
  String? _avatarDisplay;

  @override
  void initState() {
    super.initState();
    final p = ref.read(fekraProvider).profile;
    _nameCtrl = TextEditingController(text: p.fullName);
    _profCtrl = TextEditingController(text: p.profession);
    _salaryCtrl =
        TextEditingController(text: p.monthlySalary.toStringAsFixed(0));
    _skillCtrl = TextEditingController(text: p.targetSkill);
    _specCtrl = TextEditingController(text: p.specialization);
    _gradCtrl = TextEditingController(text: p.graduationYear?.toString() ?? '');
    _expCtrl = TextEditingController(text: p.yearsExperience?.toString() ?? '');
    WidgetsBinding.instance.addPostFrameCallback((_) => _refreshAvatarLink());
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _profCtrl.dispose();
    _salaryCtrl.dispose();
    _skillCtrl.dispose();
    _specCtrl.dispose();
    _gradCtrl.dispose();
    _expCtrl.dispose();
    super.dispose();
  }

  void _saveProfileChanges() {
    final current = ref.read(fekraProvider).profile;
    ref.read(fekraProvider.notifier).updateProfile(
          current.copyWith(
            fullName: _nameCtrl.text.trim().isEmpty
                ? current.fullName
                : _nameCtrl.text.trim(),
            profession: _profCtrl.text.trim().isEmpty
                ? current.profession
                : _profCtrl.text.trim(),
            monthlySalary:
                double.tryParse(_salaryCtrl.text) ?? current.monthlySalary,
            targetSkill: _skillCtrl.text.trim().isEmpty
                ? current.targetSkill
                : _skillCtrl.text.trim(),
            // فاضي معناها «سيب اللي عندك»: الشاشة ممكن تكون اتبنت قبل ما
            // بيانات الحساب توصل، والحفظ وقتها كان بيمسح التخصص.
            specialization: _specCtrl.text.trim().isEmpty
                ? current.specialization
                : _specCtrl.text.trim(),
            graduationYear: int.tryParse(_gradCtrl.text.trim()),
            yearsExperience: int.tryParse(_expCtrl.text.trim()),
          ),
        );
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('اتحفظت التعديلات، واتحدّث الفايض ومعدل الصرف اليومي'),
        backgroundColor: Color(0xFF34C759),
      ),
    );
  }

  /// البروفايل المتخزن فيه مسار الصورة (أو رابط قديم)، والرابط الموقّع
  /// بيتولد هنا للعرض بس — من غير ما نكتبه في البروفايل.
  Future<void> _refreshAvatarLink() async {
    final uid = _userId;
    if (uid == null) return;
    final stored = ref.read(fekraProvider).profile.avatarUrl;
    final url = await ProfileMediaService.resolveAvatarUrl(stored, userId: uid);
    if (!mounted) return;
    if (url != _avatarDisplay) setState(() => _avatarDisplay = url);
  }

  /// الشاشة بتتبني مرة واحدة، فلو الحساب وصل بعد ما اتبنت (تسجيل دخول أو
  /// سحب من السحابة) الخانات تفضل فاضية. بنملا الفاضي بس، عشان ما نمسحش
  /// اللي المستخدم بيكتبه.
  void _fillEmptyFieldsFromProfile(UserProfile p) {
    void fill(TextEditingController c, String v) {
      if (c.text.trim().isEmpty && v.trim().isNotEmpty) c.text = v;
    }

    fill(_nameCtrl, p.fullName);
    fill(_profCtrl, p.profession);
    fill(_skillCtrl, p.targetSkill);
    fill(_specCtrl, p.specialization);
    fill(_gradCtrl, p.graduationYear?.toString() ?? '');
    fill(_expCtrl, p.yearsExperience?.toString() ?? '');
  }

  /// رقم الموبايل المرتبط بالحساب، من غير ما توقع الشاشة لو
  /// Supabase لسه مش متظبط (معاينات/اختبارات).
  String get _currentUserPhone {
    try {
      return Supabase.instance.client.auth.currentUser?.phone ?? '';
    } catch (_) {
      return '';
    }
  }

  String? get _userId {
    try {
      return Supabase.instance.client.auth.currentUser?.id;
    } catch (_) {
      return null;
    }
  }

  /// اللي بيتعرض دلوقتي: الرابط المولّد، أو رابط قديم متخزن في البروفايل.
  String? _avatarSrc(UserProfile p) {
    if (_avatarDisplay != null) return _avatarDisplay;
    final stored = (p.avatarUrl ?? '').trim();
    return stored.startsWith('http') ? stored : null;
  }

  void _toast(String message, {bool ok = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: ok ? const Color(0xFF34C759) : const Color(0xFFFF3B30),
      ),
    );
  }

  /// صورة البروفايل: نختار من المعرض، نقصها مربع من نصها ونصغّرها،
  /// وبعدها نرفعها على حساب المستخدم عشان ترجع على أي جهاز.
  Future<void> _pickAvatar() async {
    try {
      final picked = await ImagePicker().pickImage(
        source: ImageSource.gallery,
        maxWidth: 1600,
        maxHeight: 1600,
        imageQuality: 95,
      );
      if (picked == null) return;
      final bytes = await picked.readAsBytes();
      final service = ProfileMediaService(supabase: Supabase.instance.client);
      final square = service.squareCropJpeg(bytes);

      final uid = _userId;
      if (uid == null) {
        final dir = Directory('${Directory.systemTemp.path}/fekra_profile');
        await dir.create(recursive: true);
        final file = File('${dir.path}/avatar.jpg')..writeAsBytesSync(square);
        ref.read(fekraProvider.notifier).patchProfile(avatarUrl: file.path);
        _toast('اتحفظت على الجهاز. سجّل الدخول عشان ترجع على أي موبايل.',
            ok: true);
        return;
      }

      setState(() => _isUploading = true);
      // بنحفظ المسار مش الرابط: الرابط بينتهي بعد سنة، والمسار لأ.
      final path = await service.uploadAvatar(square, userId: uid);
      ref.read(fekraProvider.notifier).patchProfile(avatarUrl: path);
      final url = await ProfileMediaService.resolveAvatarUrl(path, userId: uid);
      if (mounted) setState(() => _avatarDisplay = url);
      _toast('اتحدّثت الصورة على حسابك.', ok: true);
    } on ProfileMediaException catch (e) {
      _toast(e.message);
    } catch (e) {
      _toast('مش قادر يفتح المعرض دلوقتي.');
    } finally {
      if (mounted) setState(() => _isUploading = false);
    }
  }

  /// الـ CV: ملف PDF واحد، بيترفع على نفس مساحة البروفايل.
  Future<void> _pickCv() async {
    try {
      final files = await FilePicker.pickFiles(
        dialogTitle: 'اختار الـ CV (PDF)',
        type: FileType.custom,
        allowedExtensions: const ['pdf'],
      );
      if (files.isEmpty) return;
      final picked = files.first;
      final bytes = await picked.readAsBytes();
      if (bytes.isEmpty) {
        _toast('الملف فاضي أو مش مقروء.');
        return;
      }

      final uid = _userId;
      if (uid == null) {
        _toast('سجّل الدخول الأول عشان الـ CV يتحفظ على حسابك.');
        return;
      }

      setState(() => _isUploading = true);
      final service = ProfileMediaService(supabase: Supabase.instance.client);
      final path = await service.uploadCv(bytes, userId: uid);
      ref.read(fekraProvider.notifier).patchProfile(
            cvPath: path,
            cvFileName: picked.name,
          );
      _toast('اترفع الـ CV على حسابك.', ok: true);
    } on ProfileMediaException catch (e) {
      _toast(e.message);
    } catch (e) {
      _toast('مش قادر يقرا الملف دلوقتي.');
    } finally {
      if (mounted) setState(() => _isUploading = false);
    }
  }

  /// الـ CV شخصي، فبنتولد رابط موقّت كل مرة بدل ما نخزنه.
  Future<void> _openCv() async {
    final path = ref.read(fekraProvider).profile.cvPath;
    if (path == null || path.isEmpty) return;
    try {
      setState(() => _isUploading = true);
      final url = await ProfileMediaService(supabase: Supabase.instance.client)
          .signedCvUrl(path);
      final opened =
          await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
      if (!opened) _toast('مش قادر يفتح الـ CV على الجهاز ده.');
    } on ProfileMediaException catch (e) {
      _toast(e.message);
    } catch (_) {
      _toast('مش قادر يفتح الـ CV دلوقتي.');
    } finally {
      if (mounted) setState(() => _isUploading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(fekraProvider);
    final notifier = ref.read(fekraProvider.notifier);
    final p = state.profile;
    final s = state.settings;
    // لو البروفايل اتغيّر والشاشة مفتوحة (سحب من السحابة بعد الدخول، أو
    // تعديل من مكان تاني) بنملا الخانات اللي لسه فاضية.
    ref.listen<UserProfile>(
      fekraProvider.select((st) => st.profile),
      (_, next) => _fillEmptyFieldsFromProfile(next),
    );
    if (_avatarDisplay == null && (p.avatarUrl ?? '').isNotEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _refreshAvatarLink());
    }

    final weeklyWorkHours =
        p.workDays.length * (p.workEndHour - p.workStartHour).clamp(0, 24);
    final budgetPct = s.monthlyBudgetLimit > 0
        ? ((1 - (state.totalExpenses / s.monthlyBudgetLimit)) * 100)
            .clamp(0, 100)
            .round()
        : 100;
    final skillEventsHours = state.events
        .where((e) => e.type == EventType.skill)
        .fold<double>(
            0,
            (sum, e) =>
                sum + e.endTime.difference(e.startTime).inMinutes / 60.0);

    final accountBadge = state.isGuest
        ? 'وضع الضيف'
        : (s.isPro ? 'فكرة Pro' : 'الباقة المجانية');

    final theme = Theme.of(context);

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      appBar: AppBar(
        title: const Text('الحساب الشخصي'),
        leadingWidth: 104,
        leading: CupertinoButton(
          padding: const EdgeInsets.symmetric(horizontal: 10),
          onPressed: () {
            if (context.canPop()) {
              context.pop();
            } else {
              context.go('/dashboard');
            }
          },
          child: const Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(CupertinoIcons.back, color: Color(0xFF007AFF), size: 22),
              Flexible(
                child: Text(
                  'رجوع',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                      color: Color(0xFF007AFF),
                      fontSize: 14,
                      fontFamily: 'Cairo'),
                ),
              ),
            ],
          ),
        ),
        actions: [
          CupertinoButton(
            padding: const EdgeInsets.symmetric(horizontal: 14),
            onPressed: _saveProfileChanges,
            child: const Text(
              'حفظ',
              style: TextStyle(
                  color: Color(0xFF007AFF),
                  fontWeight: FontWeight.w700,
                  fontFamily: 'Cairo'),
            ),
          ),
        ],
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 680),
          child: ListView(
            physics: const BouncingScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 40),
            children: [
              // 1. بطاقة الهوية والملخص السريع
              Container(
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  color: theme.colorScheme.surface,
                  borderRadius: BorderRadius.circular(22),
                ),
                child: Column(
                  children: [
                    Row(
                      children: [
                        GestureDetector(
                          onTap: _isUploading ? null : _pickAvatar,
                          child: Stack(
                            children: [
                              CircleAvatar(
                                radius: 32,
                                backgroundColor:
                                    theme.brightness == Brightness.dark
                                        ? const Color(0xFF1E3A5F)
                                        : const Color(0xFFE5F1FF),
                                backgroundImage: _avatarSrc(p) != null
                                    ? NetworkImage(_avatarSrc(p)!)
                                    : null,
                                onBackgroundImageError: _avatarSrc(p) != null
                                    ? (_, __) {
                                        // الرابط انتهى أو الصورة اتشالت: نرجع للحرف
                                        // من غير ما نمسح المسار المتخزن.
                                        if (mounted)
                                          setState(() => _avatarDisplay = null);
                                      }
                                    : null,
                                child: _avatarSrc(p) != null
                                    ? null
                                    : Text(
                                        p.fullName.isNotEmpty
                                            ? p.fullName[0]
                                            : 'ف',
                                        style: const TextStyle(
                                          fontSize: 24,
                                          fontWeight: FontWeight.bold,
                                          color: Color(0xFF007AFF),
                                        ),
                                      ),
                              ),
                              Positioned(
                                bottom: 0,
                                right: 0,
                                child: Container(
                                  width: 24,
                                  height: 24,
                                  decoration: const BoxDecoration(
                                    color: Color(0xFF1C1C1E),
                                    shape: BoxShape.circle,
                                  ),
                                  child: const Icon(CupertinoIcons.camera_fill,
                                      color: Colors.white, size: 12),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            children: [
                              CupertinoTextField(
                                controller: _nameCtrl,
                                placeholder: 'الاسم بالكامل',
                                style: TextStyle(
                                    fontWeight: FontWeight.w700,
                                    fontSize: 16,
                                    color: theme.colorScheme.onSurface),
                                decoration: null,
                              ),
                              Divider(
                                  height: 8,
                                  color: theme.colorScheme.outlineVariant),
                              CupertinoTextField(
                                controller: _profCtrl,
                                placeholder: 'المسمى الوظيفي',
                                style: TextStyle(
                                    color: theme.colorScheme.onSurfaceVariant,
                                    fontSize: 13),
                                decoration: null,
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Flexible(
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 12, vertical: 5),
                            decoration: BoxDecoration(
                              color: s.isPro
                                  ? (theme.brightness == Brightness.dark
                                      ? const Color(0xFF3D2810)
                                      : const Color(0xFFFFF4E5))
                                  : (theme.brightness == Brightness.dark
                                      ? const Color(0xFF1E3A5F)
                                      : const Color(0xFFE5F1FF)),
                              borderRadius: BorderRadius.circular(14),
                            ),
                            child: Text(
                              accountBadge,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                color: s.isPro
                                    ? const Color(0xFFB45309)
                                    : const Color(0xFF007AFF),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Flexible(
                          child: CupertinoButton(
                            padding: EdgeInsets.zero,
                            minSize: 0,
                            onPressed: () => context.push('/settings'),
                            child: Text(
                              state.isGuest
                                  ? 'ربط الحساب الآن'
                                  : 'إدارة الباقة',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                  fontSize: 12.5, fontFamily: 'Cairo'),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    // 3 Quick Stat Tiles
                    Row(
                      children: [
                        Expanded(
                          child: _QuickStatBox(
                            label: 'ساعات العمل',
                            value: '$weeklyWorkHours س/أسبوع',
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: _QuickStatBox(
                            label: 'الالتزام بالميزانية',
                            value: '$budgetPct%',
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: _QuickStatBox(
                            label: 'تطوير الذات',
                            value:
                                '${skillEventsHours.toStringAsFixed(1)} س/شهر',
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),

              // 1ب. بطاقة التخصص والخبرة والـ CV
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: theme.colorScheme.surface,
                  borderRadius: BorderRadius.circular(22),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Icon(CupertinoIcons.person_badge_plus,
                            size: 18, color: Color(0xFF007AFF)),
                        const SizedBox(width: 8),
                        Text(
                          'التخصص والخبرة',
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                            color: theme.colorScheme.onSurface,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'المساعد بيستخدم الجزء ده عشان يخصّص كلامه وخطط المهارات.',
                      style: TextStyle(
                          fontSize: 11.5,
                          color: theme.colorScheme.onSurfaceVariant),
                    ),
                    const SizedBox(height: 12),
                    CupertinoTextField(
                      controller: _specCtrl,
                      placeholder: 'التخصص (هندسة حاسبات، طب، محاسبة...)',
                      placeholderStyle: TextStyle(
                          fontSize: 13,
                          color: theme.colorScheme.onSurfaceVariant),
                      style: TextStyle(
                          fontSize: 13.5, color: theme.colorScheme.onSurface),
                      decoration: null,
                    ),
                    Divider(
                        height: 12, color: theme.colorScheme.outlineVariant),
                    Row(
                      children: [
                        Expanded(
                          child: CupertinoTextField(
                            controller: _gradCtrl,
                            placeholder: 'سنة التخرج',
                            placeholderStyle: TextStyle(
                                fontSize: 13,
                                color: theme.colorScheme.onSurfaceVariant),
                            keyboardType: TextInputType.number,
                            style: TextStyle(
                                fontSize: 13.5,
                                color: theme.colorScheme.onSurface),
                            decoration: null,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: CupertinoTextField(
                            controller: _expCtrl,
                            placeholder: 'سنين الخبرة',
                            placeholderStyle: TextStyle(
                                fontSize: 13,
                                color: theme.colorScheme.onSurfaceVariant),
                            keyboardType: TextInputType.number,
                            style: TextStyle(
                                fontSize: 13.5,
                                color: theme.colorScheme.onSurface),
                            decoration: null,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 12, vertical: 8),
                      decoration: BoxDecoration(
                        color:
                            theme.colorScheme.onSurface.withValues(alpha: 0.05),
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Row(
                        children: [
                          Icon(
                            p.cvPath != null && p.cvPath!.isNotEmpty
                                ? CupertinoIcons.checkmark_seal_fill
                                : CupertinoIcons.doc_text,
                            size: 18,
                            color: p.cvPath != null && p.cvPath!.isNotEmpty
                                ? const Color(0xFF34C759)
                                : theme.colorScheme.onSurfaceVariant,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              p.cvPath != null && p.cvPath!.isNotEmpty
                                  ? (p.cvFileName?.isNotEmpty == true
                                      ? p.cvFileName!
                                      : 'الـ CV مرفوع على حسابك')
                                  : 'ارفع الـ CV بتاعك (PDF)',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                  fontSize: 12.5,
                                  color: theme.colorScheme.onSurface),
                            ),
                          ),
                          if (p.cvPath != null && p.cvPath!.isNotEmpty)
                            CupertinoButton(
                              padding:
                                  const EdgeInsets.symmetric(horizontal: 6),
                              minSize: 0,
                              onPressed: _isUploading ? null : _openCv,
                              child: const Text(
                                'فتح',
                                style: TextStyle(
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w700),
                              ),
                            ),
                          CupertinoButton(
                            padding: EdgeInsets.zero,
                            minSize: 0,
                            onPressed: _isUploading ? null : _pickCv,
                            child: Text(
                              p.cvPath != null && p.cvPath!.isNotEmpty
                                  ? 'استبدال'
                                  : 'رفع',
                              style: const TextStyle(
                                  fontSize: 12.5, fontWeight: FontWeight.w700),
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (_isUploading)
                      const Padding(
                        padding: EdgeInsets.only(top: 8),
                        child: LinearProgressIndicator(minHeight: 2),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 14),

              // 2. بطاقة الدخل والالتزامات الثابتة
              const _CardHeader('الدخل والالتزامات الثابتة (BR-06)'),
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                    color: theme.colorScheme.surface,
                    borderRadius: BorderRadius.circular(20)),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Flexible(
                          child: Text(
                            'العملة الأساسية',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                                fontWeight: FontWeight.w600,
                                color: theme.colorScheme.onSurface),
                          ),
                        ),
                        const SizedBox(width: 8),
                        CupertinoSlidingSegmentedControl<String>(
                          groupValue: p.currency,
                          children: const {
                            'ج.م': Text('EGP'),
                            'ر.س': Text('SAR'),
                            '\$': Text('USD'),
                          },
                          onValueChanged: (v) => notifier
                              .updateProfile(p.copyWith(currency: v ?? 'ج.م')),
                        ),
                      ],
                    ),
                    Divider(
                        height: 22, color: theme.colorScheme.outlineVariant),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(
                          child: Text(
                            'عمل حر / دخل متغير',
                            style: TextStyle(
                                fontWeight: FontWeight.w600,
                                color: theme.colorScheme.onSurface),
                          ),
                        ),
                        CupertinoSwitch(
                          value: p.isFreelance,
                          activeTrackColor: const Color(0xFF34C759),
                          onChanged: (v) => notifier
                              .updateProfile(p.copyWith(isFreelance: v)),
                        ),
                      ],
                    ),
                    if (!p.isFreelance) ...[
                      Divider(
                          height: 22, color: theme.colorScheme.outlineVariant),
                      Row(
                        children: [
                          Expanded(
                              child: Text('الراتب الشهري الصافي',
                                  style: TextStyle(
                                      fontWeight: FontWeight.w600,
                                      color: theme.colorScheme.onSurface))),
                          SizedBox(
                            width: 120,
                            child: CupertinoTextField(
                              controller: _salaryCtrl,
                              keyboardType: TextInputType.number,
                              textAlign: TextAlign.end,
                              style:
                                  TextStyle(color: theme.colorScheme.onSurface),
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 10, vertical: 8),
                              decoration: BoxDecoration(
                                color:
                                    theme.colorScheme.surfaceContainerHighest,
                                borderRadius: BorderRadius.circular(10),
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Expanded(
                            child: Text(
                              'يوم النزول: ${p.salaryDay} (متبقي ${state.daysUntilNextSalary} يوم)',
                              style: const TextStyle(
                                  fontSize: 13,
                                  color: Color(0xFF007AFF),
                                  fontWeight: FontWeight.w600),
                            ),
                          ),
                          const SizedBox(width: 8),
                          DropdownButton<int>(
                            value: p.salaryDay,
                            items: List.generate(31, (i) => i + 1)
                                .map((d) => DropdownMenuItem(
                                    value: d, child: Text('يوم $d')))
                                .toList(),
                            onChanged: (v) => notifier
                                .updateProfile(p.copyWith(salaryDay: v ?? 28)),
                          ),
                        ],
                      ),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Expanded(
                            child: Text(
                              'إضافة الراتب تلقائياً في موعده (BR-03)',
                              style: TextStyle(
                                  fontSize: 13,
                                  color: theme.colorScheme.onSurface),
                            ),
                          ),
                          CupertinoSwitch(
                            value: s.autoSalaryEnabled,
                            activeTrackColor: const Color(0xFF34C759),
                            onChanged: (v) => notifier.updateSettings(
                                s.copyWith(autoSalaryEnabled: v)),
                          ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 16),

              // 3. بطاقة الروتين الوظيفي ودرع الحماية
              const _CardHeader('الروتين الوظيفي ودرع الحماية (BR-04 / BR-05)'),
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                    color: theme.colorScheme.surface,
                    borderRadius: BorderRadius.circular(20)),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                        'أيام العمل الرسمية (الأيام غير المحددة = إجازة أسبوعية)',
                        style: TextStyle(
                            fontSize: 12.5,
                            color: theme.colorScheme.onSurfaceVariant)),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: _weekDays.map((day) {
                        final isWorkDay = p.workDays.contains(day);
                        return GestureDetector(
                          onTap: () {
                            final updated = List<String>.from(p.workDays);
                            if (isWorkDay) {
                              updated.remove(day);
                            } else {
                              updated.add(day);
                            }
                            notifier
                                .updateProfile(p.copyWith(workDays: updated));
                          },
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 12, vertical: 8),
                            decoration: BoxDecoration(
                              color: isWorkDay
                                  ? const Color(0xFF5856D6)
                                  : (theme.brightness == Brightness.dark
                                      ? theme
                                          .colorScheme.surfaceContainerHighest
                                      : const Color(0xFFE8F8EE)),
                              borderRadius: BorderRadius.circular(18),
                            ),
                            child: Text(
                              isWorkDay ? day : '$day (إجازة)',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: isWorkDay
                                    ? Colors.white
                                    : (theme.brightness == Brightness.dark
                                        ? theme.colorScheme.onSurface
                                        : const Color(0xFF166534)),
                              ),
                            ),
                          ),
                        );
                      }).toList(),
                    ),
                    Divider(
                        height: 22, color: theme.colorScheme.outlineVariant),
                    Row(
                      children: [
                        Expanded(
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Flexible(
                                child: Text(
                                  'البداية:',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                      fontSize: 13,
                                      color: theme.colorScheme.onSurface),
                                ),
                              ),
                              Time12Field(
                                hour24: p.workStartHour,
                                requireExplicitPeriod: true,
                                showMinutes: false,
                                onChanged: (h, _) => notifier.updateProfile(
                                    p.copyWith(
                                        workStartHour: h,
                                        workEndHour: p.workEndHour <= h
                                            ? (h + 1).clamp(1, 23)
                                            : p.workEndHour)),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Flexible(
                                child: Text(
                                  'النهاية:',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                      fontSize: 13,
                                      color: theme.colorScheme.onSurface),
                                ),
                              ),
                              Time12Field(
                                hour24: p.workEndHour,
                                requireExplicitPeriod: true,
                                showMinutes: false,
                                onChanged: (h, _) {
                                  // نفس قاعدة شاشة الإعدادات: الاختيار
                                  // بيتحفظ دايماً، ومفيش تجاهل صامت.
                                  final end = h > p.workStartHour
                                      ? h
                                      : (p.workStartHour + 1).clamp(1, 23);
                                  notifier.updateProfile(
                                      p.copyWith(workEndHour: end));
                                },
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: theme.colorScheme.surfaceContainerHighest,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(
                        'درع الحماية نشط من ${fmtHour12(p.workStartHour)} إلى ${fmtHour12(p.workEndHour)}: كتم الإشعارات غير العاجلة تلقائياً وتنبيه تعارض المواعيد.',
                        style: TextStyle(
                            fontSize: 11.5,
                            color: theme.colorScheme.onSurfaceVariant),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),

              // 4. بطاقة الطموح المهني وتطوير الذات
              const _CardHeader('الطموح المهني وتطوير الذات (BR-08)'),
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                    color: theme.colorScheme.surface,
                    borderRadius: BorderRadius.circular(20)),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    CupertinoTextField(
                      controller: _skillCtrl,
                      placeholder: 'المهارة أو اللغة المستهدفة',
                      style: TextStyle(color: theme.colorScheme.onSurface),
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: theme.colorScheme.surfaceContainerHighest,
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      'وقت التعلم في يوم الإجازة: ${p.vacationStudyMinutes} دقيقة (بحد أقصى 25% Anti-Burnout)',
                      style: const TextStyle(
                          fontSize: 12.5, fontWeight: FontWeight.w600),
                    ),
                    CupertinoSlider(
                      value: p.vacationStudyMinutes.toDouble().clamp(30, 240),
                      min: 30,
                      max: 240,
                      divisions: 7,
                      onChanged: (v) => notifier.updateProfile(
                          p.copyWith(vacationStudyMinutes: v.round())),
                    ),
                    const SizedBox(height: 8),
                    CupertinoButton(
                      color: const Color(0xFFFF9500),
                      borderRadius: BorderRadius.circular(14),
                      padding: const EdgeInsets.symmetric(vertical: 11),
                      onPressed: () {
                        // Next day off, then the free-gap finder: work hours,
                        // appointments, quiet hours and prayer times all count.
                        final day =
                            GapSuggestionService.nextDayOff(p, DateTime.now());
                        final gap = day == null
                            ? null
                            : ref.read(fekraProvider).bestGapFor(day);
                        if (day == null || gap == null) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text(
                                  'مفيش يوم إجازة فيه فراغ في الأسبوعين الجايين. عدّل مواعيدك وجرب تاني'),
                            ),
                          );
                          return;
                        }
                        final wanted =
                            Duration(minutes: p.vacationStudyMinutes);
                        final session = gap.length >= wanted
                            ? wanted
                            : sessionLengthFor(gap);
                        final skill = p.targetSkill.trim();
                        notifier.addEvent(
                          title:
                              skill.isEmpty ? 'تطوير ذات' : 'تطوير ذات: $skill',
                          type: EventType.skill,
                          startTime: gap.start,
                          endTime: gap.start.add(session),
                        );
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text(
                              'حجزنا جلسة ${GapSuggestionService.lengthWord(session)} '
                              'يوم ${arabicWeekdayName(day.weekday)} '
                              'من ${fmtTime12(gap.start)} لـ ${fmtTime12(gap.start.add(session))}',
                            ),
                          ),
                        );
                      },
                      child: const Text(
                        'وزّع جلسات التعلم على إجازتي القادمة',
                        style: TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.w700,
                            fontFamily: 'Cairo'),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),

              // 5. إدارة الحساب والأمان السريع
              const _CardHeader('إدارة الحساب والأمان السريع'),
              Container(
                decoration: BoxDecoration(
                    color: theme.colorScheme.surface,
                    borderRadius: BorderRadius.circular(20)),
                child: Column(
                  children: [
                    Padding(
                      padding: const EdgeInsets.all(14),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceAround,
                        children: [
                          _ProviderChip('Google', false),
                          _ProviderChip(
                              'Apple', state.authProviderName == 'apple'),
                          _ProviderChip('Facebook', false),
                          _ProviderChip(
                              'الموبايل', _currentUserPhone.isNotEmpty),
                        ],
                      ),
                    ),
                    Divider(height: 1, color: theme.colorScheme.outlineVariant),
                    ListTile(
                      leading: const Icon(CupertinoIcons.shield_lefthalf_fill,
                          color: Color(0xFF007AFF)),
                      title: Text('الخزنة السرية والورثة الرقميين',
                          style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                              color: theme.colorScheme.onSurface)),
                      trailing:
                          const Icon(CupertinoIcons.chevron_back, size: 16),
                      onTap: () => context.push('/settings'),
                    ),
                    Divider(height: 1, color: theme.colorScheme.outlineVariant),
                    ListTile(
                      leading: const Icon(CupertinoIcons.gear_solid,
                          color: Color(0xFF5856D6)),
                      title: Text('الإعدادات الكاملة',
                          style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                              color: theme.colorScheme.onSurface)),
                      trailing:
                          const Icon(CupertinoIcons.chevron_back, size: 16),
                      onTap: () => context.push('/settings'),
                    ),
                    Divider(height: 1, color: theme.colorScheme.outlineVariant),
                    ListTile(
                      leading: const Icon(CupertinoIcons.square_arrow_left,
                          color: Color(0xFFFF3B30)),
                      title: const Text('تسجيل الخروج',
                          style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                              color: Color(0xFFFF3B30))),
                      subtitle: Text('بياناتك المحلية محفوظة بأمان على الجهاز',
                          style: TextStyle(
                              fontSize: 11,
                              color: theme.colorScheme.onSurfaceVariant)),
                      onTap: () {
                        notifier.signOut();
                        context.go('/login');
                      },
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 18),
              CupertinoButton(
                color: const Color(0xFF007AFF),
                borderRadius: BorderRadius.circular(14),
                padding: const EdgeInsets.symmetric(vertical: 14),
                onPressed: _saveProfileChanges,
                child: const Text(
                  'حفظ جميع التعديلات',
                  style: TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w700,
                      fontFamily: 'Cairo'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _CardHeader extends StatelessWidget {
  final String title;
  const _CardHeader(this.title);

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(6, 4, 6, 8),
      child: Text(
        title,
        style: TextStyle(
            fontSize: 13.5,
            fontWeight: FontWeight.w700,
            color: theme.colorScheme.onSurfaceVariant),
      ),
    );
  }
}

class _QuickStatBox extends StatelessWidget {
  final String label;
  final String value;
  const _QuickStatBox({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 6),
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        children: [
          Text(value,
              style: TextStyle(
                  fontWeight: FontWeight.w700,
                  fontSize: 13,
                  color: theme.colorScheme.onSurface)),
          const SizedBox(height: 2),
          Text(label,
              style: TextStyle(
                  fontSize: 10.5, color: theme.colorScheme.onSurfaceVariant),
              textAlign: TextAlign.center),
        ],
      ),
    );
  }
}

class _ProviderChip extends StatelessWidget {
  final String name;
  final bool linked;
  const _ProviderChip(this.name, this.linked);

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: linked
            ? (isDark ? const Color(0xFF143D2D) : const Color(0xFFE8F8EE))
            : theme.colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Text(
        name,
        style: TextStyle(
          fontSize: 11.5,
          fontWeight: FontWeight.w600,
          color: linked
              ? (isDark ? const Color(0xFF34D399) : const Color(0xFF166534))
              : theme.colorScheme.onSurfaceVariant,
        ),
      ),
    );
  }
}
