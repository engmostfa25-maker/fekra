/// مدخل مفتوح: الإيميل والباسورد مع نسخ، تعديل، ومسح.
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'vault_entry_sheet.dart';
import 'vault_models.dart';
import 'vault_provider.dart';
import 'vault_style.dart';

class VaultEntryScreen extends ConsumerWidget {
  final String entryId;

  const VaultEntryScreen({super.key, required this.entryId});

  void _copy(BuildContext context, String label, String value) {
    if (value.isEmpty) return;
    Clipboard.setData(ClipboardData(text: value));
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('اتنسخ $label', style: vaultStyle(12))),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(vaultControllerProvider);
    final controller = ref.read(vaultControllerProvider.notifier);
    final found = state.entries.where((e) => e.id == entryId).toList();
    final entry = found.isEmpty ? null : found.first;

    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: kVaultBg,
        appBar: AppBar(
          backgroundColor: kVaultBg,
          elevation: 0,
          centerTitle: true,
          leading: IconButton(
            icon: const Icon(Icons.chevron_left, size: 24, color: kVaultInk),
            onPressed: () => context.pop(),
          ),
          title: Text(entry?.name ?? 'المدخل',
              style: vaultStyle(16, weight: FontWeight.w800)),
          actions: [
            if (entry != null)
              IconButton(
                icon: const Icon(Icons.edit_outlined, size: 18, color: kVaultInk),
                onPressed: () => showVaultEntrySheet(context, ref, existing: entry),
              ),
          ],
        ),
        body: SafeArea(
          child: entry == null
              ? Center(
                  child: Text('المدخل مش موجود، يمكن الخزنة اتقفلت.',
                      style: vaultStyle(13, color: kVaultMuted)),
                )
              : ListView(
                  padding: const EdgeInsets.fromLTRB(14, 4, 14, 24),
                  children: [
                    VaultCard(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _fieldBlock(
                            context,
                            label: 'الإيميل أو اليوزر',
                            value: entry.username,
                            onCopy: () => _copy(context, 'الإيميل', entry.username),
                          ),
                          const SizedBox(height: 12),
                          _fieldBlock(
                            context,
                            label: 'الباسورد',
                            value: entry.password,
                            obscure: true,
                            onCopy: () => _copy(context, 'الباسورد', entry.password),
                          ),
                          const SizedBox(height: 12),
                          _fieldBlock(
                            context,
                            label: 'ملاحظة',
                            value: entry.note.isEmpty ? 'مفيش' : entry.note,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),
                    SizedBox(
                      height: 46,
                      child: ElevatedButton(
                        onPressed: () => _copy(context, 'الباسورد', entry.password),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: kVaultBlue,
                          elevation: 0,
                          side: BorderSide.none,
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14)),
                        ),
                        child: Text('انسخ الباسورد',
                            style: vaultStyle(14, weight: FontWeight.w700, color: Colors.white)),
                      ),
                    ),
                    const SizedBox(height: 8),
                    SizedBox(
                      height: 46,
                      child: OutlinedButton(
                        onPressed: () => _copy(context, 'الإيميل', entry.username),
                        style: OutlinedButton.styleFrom(
                          side: const BorderSide(color: kVaultLine),
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14)),
                        ),
                        child: Text('انسخ الإيميل',
                            style: vaultStyle(14, weight: FontWeight.w700)),
                      ),
                    ),
                    const SizedBox(height: 14),
                    Center(
                      child: TextButton(
                        onPressed: () => _confirmDelete(context, controller, entry),
                        child: Text('مسح المدخل',
                            style: vaultStyle(12.5, weight: FontWeight.w700, color: kVaultRed)),
                      ),
                    ),
                    const SizedBox(height: 16),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const Icon(Icons.smartphone, size: 13, color: kVaultMuted),
                        const SizedBox(width: 5),
                        Text('محفوظ على الموبايل بس، مش على السيرفر.',
                            style: vaultStyle(10.5,
                                color: kVaultMuted, weight: FontWeight.w500)),
                      ],
                    ),
                  ],
                ),
        ),
      ),
    );
  }

  Widget _fieldBlock(
    BuildContext context, {
    required String label,
    required String value,
    bool obscure = false,
    VoidCallback? onCopy,
  }) =>
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: vaultStyle(11, color: kVaultMuted, weight: FontWeight.w500)),
          const SizedBox(height: 4),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
            decoration: BoxDecoration(
              color: const Color(0xFFF7F8FA),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: kVaultLine),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    obscure && value.isNotEmpty ? '•' * value.length.clamp(4, 16).toInt() : value,
                    style: vaultStyle(13, weight: FontWeight.w600),
                  ),
                ),
                if (onCopy != null)
                  GestureDetector(
                    onTap: onCopy,
                    child: Text('انسخ',
                        style: vaultStyle(11, weight: FontWeight.w700, color: kVaultBlue)),
                  ),
              ],
            ),
          ),
        ],
      );

  Future<void> _confirmDelete(
      BuildContext context, VaultController controller, VaultEntry entry) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('مسح ${entry.name}؟', style: vaultStyle(15, weight: FontWeight.w800)),
        content: Text('المدخل هيتشال من الجهاز. مفيش رجوع.',
            style: vaultStyle(12.5, weight: FontWeight.w500)),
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
    await controller.deleteEntry(entry.id);
    if (!context.mounted) return;
    context.pop();
  }
}
