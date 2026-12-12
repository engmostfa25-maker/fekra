import 'dart:io';

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../providers/fekra_provider.dart';
import '../services/profile_media_service.dart';

/// خطوة أول ما يدخل بعد التسجيل: "خلّي ميرا تعرفك".
///
/// اختيارية بالكامل: "بعدين" موجود دايماً، والشيت بيتقفل بالسحب أو بالضغط
/// برّه. مفيش حاجة في التطبيق مستنية الخطوة دي.
class ProfileIntroSheet extends ConsumerStatefulWidget {
  const ProfileIntroSheet({Key? key}) : super(key: key);

  /// بتفتح الشيت وتعلّم إنه اتشاف، سواء المستخدم حفظ أو قال "بعدين".
  static Future<void> show(BuildContext context) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      isDismissible: true,
      backgroundColor: Colors.transparent,
      builder: (_) => const ProfileIntroSheet(),
    );
  }

  @override
  ConsumerState<ProfileIntroSheet> createState() => _ProfileIntroSheetState();
}

class _ProfileIntroSheetState extends ConsumerState<ProfileIntroSheet> {
  late final TextEditingController _spec;
  bool _busy = false;

  static const _suggestions = <String>[
    'تطوير ويب',
    'تطوير موبايل',
    'تصميم UI/UX',
    'تسويق رقمي',
    'محاسبة',
    'هندسة',
    'طب',
    'تدريس',
  ];

  /// رابط الصورة الجاهز للعرض (بيتولد من المسار المتخزن، مش بيتحفظ).
  String? _avatarSrc;

  @override
  void initState() {
    super.initState();
    _spec = TextEditingController(text: ref.read(fekraProvider).profile.specialization);
    WidgetsBinding.instance.addPostFrameCallback((_) => _refreshAvatar());
  }

  Future<void> _refreshAvatar() async {
    final uid = _userId;
    if (uid == null) return;
    final stored = ref.read(fekraProvider).profile.avatarUrl;
    final url = await ProfileMediaService.resolveAvatarUrl(stored, userId: uid);
    if (mounted && url != _avatarSrc) setState(() => _avatarSrc = url);
  }

  @override
  void dispose() {
    _spec.dispose();
    super.dispose();
  }

  String? get _userId {
    try {
      return Supabase.instance.client.auth.currentUser?.id;
    } catch (_) {
      return null;
    }
  }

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
        return;
      }
      setState(() => _busy = true);
      // المسار هو اللي بيتحفظ، والرابط بيتولد وقت العرض.
      final path = await service.uploadAvatar(square, userId: uid);
      ref.read(fekraProvider.notifier).patchProfile(avatarUrl: path);
      await _refreshAvatar();
    } on ProfileMediaException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('مش قادر يفتح المعرض دلوقتي.')),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _save() {
    final text = _spec.text.trim();
    if (text.isNotEmpty) {
      ref.read(fekraProvider.notifier).patchProfile(specialization: text);
    }
    ref.read(fekraProvider.notifier).markProfileIntroSeen();
    Navigator.of(context).pop();
  }

  void _later() {
    ref.read(fekraProvider.notifier).markProfileIntroSeen();
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final profile = ref.watch(fekraProvider).profile;
    final avatar = (profile.avatarUrl ?? '').trim();
    final onSurface = theme.colorScheme.onSurface;
    final muted = theme.colorScheme.onSurfaceVariant;

    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: Container(
        padding: const EdgeInsets.fromLTRB(18, 10, 18, 18),
        decoration: BoxDecoration(
          color: theme.colorScheme.surface,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(26)),
        ),
        child: SafeArea(
          top: false,
          // الشيت بيتفتح لوحده أول مرة، والكيبورد بياخد نص الشاشة، فالمحتوى
          // لازم يتزحلق بدل ما يفيض ١٨١ بكسل على شاشة ٣٩٠×٨٤٤.
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
              Center(
                child: Container(
                  width: 38,
                  height: 4,
                  decoration: BoxDecoration(
                    color: onSurface.withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Text(
                'خلّي ميرا تعرفك',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: onSurface),
              ),
              const SizedBox(height: 6),
              Text(
                'كل ما بروفايلك يبقى أكمل، ميرا تفهمك أسرع وتقترح أحسن.',
                style: TextStyle(fontSize: 12.5, color: muted, height: 1.5),
              ),
              const SizedBox(height: 18),
              Row(
                children: [
                  GestureDetector(
                    onTap: _busy ? null : _pickAvatar,
                    child: Container(
                      width: 64,
                      height: 64,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: theme.colorScheme.surfaceContainerHighest,
                        image: (_avatarSrc ?? (avatar.startsWith('http') ? avatar : null)) != null
                            ? DecorationImage(
                                image: NetworkImage(_avatarSrc ?? avatar),
                                fit: BoxFit.cover,
                              )
                            : (!avatar.startsWith('http') && avatar.isNotEmpty
                                ? DecorationImage(
                                    image: FileImage(File(avatar)) as ImageProvider,
                                    fit: BoxFit.cover,
                                  )
                                : null),
                      ),
                      child: avatar.isEmpty
                          ? const Icon(CupertinoIcons.camera, size: 22, color: Color(0xFF007AFF))
                          : null,
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          avatar.isEmpty ? 'صورة شخصية' : 'صورتك اتظبطت',
                          style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: onSurface),
                        ),
                        const SizedBox(height: 3),
                        GestureDetector(
                          onTap: _busy ? null : _pickAvatar,
                          child: Text(
                            avatar.isEmpty ? 'اختار صورة' : 'غيّرها',
                            style: const TextStyle(fontSize: 12, fontFamily: 'Cairo', color: Color(0xFF007AFF)),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 18),
              Text('تخصصك', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: onSurface)),
              const SizedBox(height: 8),
              TextField(
                controller: _spec,
                textInputAction: TextInputAction.done,
                onSubmitted: (_) => _save(),
                decoration: InputDecoration(
                  hintText: 'مثال: تطوير ويب',
                  isDense: true,
                  filled: true,
                  fillColor: theme.colorScheme.surfaceContainerHighest.withValues(alpha: 0.6),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide: BorderSide.none,
                  ),
                ),
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final s in _suggestions)
                    GestureDetector(
                      onTap: () => setState(() => _spec.text = s),
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
                        decoration: BoxDecoration(
                          color: theme.colorScheme.surfaceContainerHighest.withValues(alpha: 0.7),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Text(s, style: TextStyle(fontSize: 11.5, color: onSurface)),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 20),
              SizedBox(
                width: double.infinity,
                child: CupertinoButton(
                  padding: const EdgeInsets.symmetric(vertical: 13),
                  color: const Color(0xFF007AFF),
                  borderRadius: BorderRadius.circular(16),
                  onPressed: _busy ? null : _save,
                  child: const Text(
                    'احفظ',
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      fontFamily: 'Cairo',
                      color: Colors.white,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 4),
              Center(
                child: TextButton(
                  onPressed: _busy ? null : _later,
                  child: Text('بعدين',
                      style: TextStyle(fontSize: 13, fontFamily: 'Cairo', color: muted)),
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
