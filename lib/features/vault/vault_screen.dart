/// شاشة الخزنة: قفل بالبصمة، قايمة المدخلات، وتصدير/استيراد مشفّر.
/// القفل بيرجع لوحده أول ما التطبيق يخرج من المقدمة.
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import 'vault_entry_sheet.dart';
import 'vault_models.dart';
import 'vault_provider.dart';
import 'vault_style.dart';

class VaultScreen extends ConsumerStatefulWidget {
  const VaultScreen({super.key});

  @override
  ConsumerState<VaultScreen> createState() => _VaultScreenState();
}

class _VaultScreenState extends ConsumerState<VaultScreen> with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused || state == AppLifecycleState.hidden) {
      ref.read(vaultControllerProvider.notifier).lock();
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(vaultControllerProvider);
    final controller = ref.read(vaultControllerProvider.notifier);
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: kVaultBg,
        body: SafeArea(
          child: state.unlocked
              ? _buildList(context, state, controller)
              : _buildGate(context, state, controller),
        ),
      ),
    );
  }

  // ───────────────────────── القفل ─────────────────────────

  Widget _buildGate(BuildContext context, VaultState state, VaultController controller) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
      child: Column(
        children: [
          Row(
            children: [
              GestureDetector(
                onTap: () => context.pop(),
                child: const Icon(Icons.chevron_left, size: 24, color: kVaultInk),
              ),
              const Spacer(),
            ],
          ),
          const Spacer(flex: 2),
          Container(
            width: 92,
            height: 92,
            decoration: BoxDecoration(
              color: const Color(0xFFEEF2FF),
              shape: BoxShape.circle,
              border: Border.all(color: const Color(0xFFDBE3FF)),
            ),
            child: const Icon(Icons.lock_outline, size: 40, color: Color(0xFF1E40AF)),
          ),
          const SizedBox(height: 18),
          Text('الخزنة مقفولة', style: vaultStyle(19, weight: FontWeight.w800)),
          const SizedBox(height: 6),
          Text('افتحها ببصمة الإصبع أو بوشك.',
              textAlign: TextAlign.center,
              style: vaultStyle(12, color: kVaultMuted, weight: FontWeight.w500)),
          if (state.error != null) ...[
            const SizedBox(height: 10),
            Text(state.error!,
                textAlign: TextAlign.center,
                style: vaultStyle(11.5, color: kVaultRed, weight: FontWeight.w600)),
          ],
          const Spacer(flex: 2),
          SizedBox(
            height: 50,
            width: double.infinity,
            child: ElevatedButton(
              onPressed: state.busy ? null : () => controller.unlock(),
              style: ElevatedButton.styleFrom(
                backgroundColor: kVaultBlue,
                elevation: 0,
                side: BorderSide.none,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
              ),
              child: state.busy
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                    )
                  : Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const Icon(Icons.fingerprint, size: 22, color: Colors.white),
                        const SizedBox(width: 8),
                        Text('بصمة الإصبع',
                            style: vaultStyle(15, weight: FontWeight.w700, color: Colors.white)),
                      ],
                    ),
            ),
          ),
          const SizedBox(height: 10),
          SizedBox(
            height: 50,
            width: double.infinity,
            child: OutlinedButton(
              onPressed: state.busy ? null : () => controller.unlock(),
              style: OutlinedButton.styleFrom(
                side: const BorderSide(color: kVaultLine),
                backgroundColor: Colors.white,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(Icons.face, size: 22, color: kVaultInk),
                  const SizedBox(width: 8),
                  Text('بوشك', style: vaultStyle(15, weight: FontWeight.w700)),
                ],
              ),
            ),
          ),
          const SizedBox(height: 14),
          Text('لو البصمة أو الوش مش متاحين، قفل الموبايل نفسه يفتحها.',
              textAlign: TextAlign.center,
              style: vaultStyle(11, color: kVaultMuted, weight: FontWeight.w500)),
          const SizedBox(height: 12),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.smartphone, size: 13, color: kVaultMuted),
              const SizedBox(width: 5),
              Flexible(
                child: Text('المفتاح على الموبايل بس، ومش بيطلع منه.',
                    style: vaultStyle(10.5, color: kVaultMuted, weight: FontWeight.w500)),
              ),
            ],
          ),
          const Spacer(),
        ],
      ),
    );
  }

  // ───────────────────────── القايمة ─────────────────────────

  Widget _buildList(BuildContext context, VaultState state, VaultController controller) {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(14, 6, 14, 6),
          child: Row(
            children: [
              GestureDetector(
                onTap: () => context.pop(),
                child: const Icon(Icons.chevron_left, size: 24, color: kVaultInk),
              ),
              const Expanded(
                child: Center(
                  child: Text('الخزنة',
                      style: TextStyle(
                          fontFamily: 'Cairo',
                          fontSize: 17,
                          fontWeight: FontWeight.w800,
                          color: kVaultInk)),
                ),
              ),
              Row(
                children: [
                  GestureDetector(
                    onTap: () => showVaultEntrySheet(context, ref),
                    child: Row(mainAxisSize: MainAxisSize.min, children: [
                      Icon(Icons.add, size: 16, color: kVaultBlue),
                      Text('جديد',
                          style: vaultStyle(14,
                              weight: FontWeight.w700, color: kVaultBlue)),
                    ]),
                  ),
                  const SizedBox(width: 6),
                  _menu(context, controller),
                ],
              ),
            ],
          ),
        ),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(14, 4, 14, 20),
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(
                      color: const Color(0xFFECFDF5),
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: const Color(0xFFA7F3D0)),
                    ),
                    child: Row(
                      children: [
                        const Icon(Icons.lock_open, size: 13, color: kVaultGreen),
                        const SizedBox(width: 4),
                        Text('مفتوحة دلوقتي',
                            style: vaultStyle(10.5, weight: FontWeight.w700, color: kVaultGreen)),
                      ],
                    ),
                  ),
                  const Spacer(),
                  Text('${state.entries.length} مدخلات',
                      style: vaultStyle(11, color: kVaultMuted, weight: FontWeight.w500)),
                ],
              ),
              const SizedBox(height: 10),
              const VaultWarnBox(
                title: 'كل حاجة هنا على الموبايل بس',
                body: 'مفيش نسخة على السيرفر ولا في الكلاود. اللي بتحفظه هنا مش بيطلع من الجهاز.',
              ),
              const SizedBox(height: 8),
              const VaultWarnBox(
                title: 'لو غيّرت الموبايل أو مسحت التطبيق، مش هترجع',
                body: 'المدخلات بتتمسح مع التطبيق. مفيش استرجاع إلا من ملف تصدير انت عملته بكلمة سر.',
                icon: Icons.warning_amber_rounded,
              ),
              const SizedBox(height: 12),
              if (state.entries.isEmpty)
                VaultCard(
                  child: Column(
                    children: [
                      const Icon(Icons.vpn_key_outlined, size: 30, color: kVaultMuted),
                      const SizedBox(height: 8),
                      Text('لسه مفيش حاجة في الخزنة',
                          style: vaultStyle(13.5, weight: FontWeight.w700)),
                      const SizedBox(height: 4),
                      Text('دوس + جديد وتكتب الاسم والباسورد.',
                          style: vaultStyle(11, color: kVaultMuted, weight: FontWeight.w500)),
                      const SizedBox(height: 12),
                      SizedBox(
                        height: 42,
                        width: double.infinity,
                        child: ElevatedButton(
                          onPressed: () => showVaultEntrySheet(context, ref),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: kVaultBlue,
                            elevation: 0,
                            side: BorderSide.none,
                            shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12)),
                          ),
                          child: Row(mainAxisSize: MainAxisSize.min, children: [
                            const Icon(Icons.add, size: 16, color: Colors.white),
                            Text('جديد',
                                style: vaultStyle(13.5,
                                    weight: FontWeight.w700,
                                    color: Colors.white)),
                          ]),
                        ),
                      ),
                    ],
                  ),
                )
              else
                for (final entry in state.entries) ...[
                  _entryTile(context, entry),
                  const SizedBox(height: 8),
                ],
              if (state.error != null) ...[
                const SizedBox(height: 10),
                Text(state.error!,
                    style: vaultStyle(11.5, color: kVaultRed, weight: FontWeight.w600)),
              ],
              const SizedBox(height: 14),
              Text('الخزنة بتتقفل لوحدها لما تسيب التطبيق.',
                  style: vaultStyle(10.5, color: kVaultMuted, weight: FontWeight.w500)),
            ],
          ),
        ),
      ],
    );
  }

  Widget _entryTile(BuildContext context, VaultEntry entry) {
    const colors = [
      Color(0xFF1877F2),
      Color(0xFFEA4335),
      Color(0xFFC13584),
      Color(0xFF0F766E),
      Color(0xFF7C3AED),
    ];
    final color = colors[entry.name.hashCode.abs() % colors.length];
    return GestureDetector(
      onTap: () => context.push('/vault/entry/${entry.id}'),
      child: VaultCard(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        child: Row(
          children: [
            Container(
              width: 34,
              height: 34,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(11),
              ),
              child: Text(entry.initial,
                  style: vaultStyle(15, weight: FontWeight.w800, color: color)),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(entry.name, style: vaultStyle(13.5, weight: FontWeight.w700)),
                  if (entry.username.isNotEmpty) ...[
                    const SizedBox(height: 1),
                    Text(entry.username,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: vaultStyle(11, color: kVaultMuted, weight: FontWeight.w500)),
                  ],
                ],
              ),
            ),
            const Icon(Icons.chevron_right, size: 18, color: kVaultMuted),
          ],
        ),
      ),
    );
  }

  Widget _menu(BuildContext context, VaultController controller) {
    return PopupMenuButton<String>(
      icon: const Icon(Icons.more_vert, size: 20, color: kVaultInk),
      onSelected: (value) {
        if (value == 'export') _export(context, controller);
        if (value == 'import') _import(context, controller);
        if (value == 'wipe') _wipe(context, controller);
      },
      itemBuilder: (context) => [
        PopupMenuItem(
          value: 'export',
          child: Text('تصدير مشفّر', style: vaultStyle(12.5, weight: FontWeight.w600)),
        ),
        PopupMenuItem(
          value: 'import',
          child: Text('استيراد من ملف', style: vaultStyle(12.5, weight: FontWeight.w600)),
        ),
        PopupMenuItem(
          value: 'wipe',
          child: Text('مسح الخزنة كلها',
              style: vaultStyle(12.5, weight: FontWeight.w600, color: kVaultRed)),
        ),
      ],
    );
  }

  // ───────────────────────── تصدير واستيراد ─────────────────────────

  Future<void> _export(BuildContext context, VaultController controller) async {
    final passphrase = await askVaultPassphrase(
      context,
      title: 'كلمة سر ملف التصدير',
      hint: '٨ حروف على الأقل',
      confirm: true,
    );
    if (passphrase == null) return;
    final bytes = await controller.exportBytes(passphrase);
    if (bytes == null || !context.mounted) return;
    try {
      final dir = await getTemporaryDirectory();
      final stamp = DateTime.now().millisecondsSinceEpoch;
      final file = File('${dir.path}/fekra-vault-$stamp.fekravault');
      await file.writeAsBytes(bytes, flush: true);
      await Share.shareXFiles(
        [XFile(file.path, mimeType: 'application/octet-stream')],
        text: 'نسخة مشفرة من خزنة فكرة. مش بتتفتح غير بكلمة السر.',
      );
    } catch (e) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('التصدير فشل. جرّب تاني.', style: vaultStyle(12))),
      );
    }
  }

  Future<void> _import(BuildContext context, VaultController controller) async {
    final picked = await FilePicker.pickFiles(dialogTitle: 'اختار ملف الخزنة');
    if (picked.isEmpty) return;
    final bytes = await picked.first.readAsBytes();
    if (bytes.isEmpty || !context.mounted) return;
    final passphrase = await askVaultPassphrase(
      context,
      title: 'كلمة سر الملف',
      hint: 'كلمة السر اللي كتبتها وقت التصدير',
    );
    if (passphrase == null || !context.mounted) return;
    final count = await controller.importBytes(bytes, passphrase);
    if (!context.mounted) return;
    final error = ref.read(vaultControllerProvider).error;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          error ?? (count == null ? 'الاستيراد فشل.' : 'اتضاف $count مدخل من الملف.'),
          style: vaultStyle(12),
        ),
      ),
    );
  }

  Future<void> _wipe(BuildContext context, VaultController controller) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('مسح الخزنة؟', style: vaultStyle(15, weight: FontWeight.w800)),
        content: Text(
          'كل المدخلات والمفتاح هيتشالوا من الجهاز. مفيش رجوع، إلا لو عندك ملف تصدير.',
          style: vaultStyle(12.5, weight: FontWeight.w500),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text('لأ', style: vaultStyle(12.5)),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: Text('امسح', style: vaultStyle(12.5, color: kVaultRed)),
          ),
        ],
      ),
    );
    if (ok != true) return;
    await controller.wipeAll();
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('الخزنة اتمسحت.', style: vaultStyle(12))),
    );
  }
}

/// بيسأل عن كلمة سر الملف. بيرجّع null لو المستخدم لغى.
Future<String?> askVaultPassphrase(
  BuildContext context, {
  required String title,
  String hint = '',
  bool confirm = false,
}) {
  final first = TextEditingController();
  final second = TextEditingController();
  String? error;

  return showDialog<String>(
    context: context,
    builder: (context) => StatefulBuilder(
      builder: (context, setLocal) => AlertDialog(
        title: Text(title, style: vaultStyle(15, weight: FontWeight.w800)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: first,
              obscureText: true,
              style: vaultStyle(13),
              decoration: InputDecoration(hintText: hint, errorText: error),
            ),
            if (confirm) ...[
              const SizedBox(height: 8),
              TextField(
                controller: second,
                obscureText: true,
                style: vaultStyle(13),
                decoration: const InputDecoration(hintText: 'اكتبها تاني'),
              ),
            ],
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: Text('إلغاء', style: vaultStyle(12.5, color: kVaultMuted)),
          ),
          TextButton(
            onPressed: () {
              final value = first.text;
              if (value.trim().length < 8) {
                setLocal(() => error = '٨ حروف على الأقل');
                return;
              }
              if (confirm && second.text != value) {
                setLocal(() => error = 'الكلمتين مش زي بعض');
                return;
              }
              Navigator.of(context).pop(value);
            },
            child: Text('كمّل', style: vaultStyle(12.5, weight: FontWeight.w700, color: kVaultBlue)),
          ),
        ],
      ),
    ),
  );
}
