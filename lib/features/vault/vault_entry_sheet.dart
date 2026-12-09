/// شيت إضافة/تعديل مدخل، وفيه التنبيه الإلزامي قبل أول حفظ.
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'vault_models.dart';
import 'vault_provider.dart';
import 'vault_style.dart';

Future<void> showVaultEntrySheet(
  BuildContext context,
  WidgetRef ref, {
  VaultEntry? existing,
}) =>
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: kVaultBg,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
      ),
      builder: (context) => _VaultEntrySheet(existing: existing),
    );

class _VaultEntrySheet extends ConsumerStatefulWidget {
  final VaultEntry? existing;

  const _VaultEntrySheet({this.existing});

  @override
  ConsumerState<_VaultEntrySheet> createState() => _VaultEntrySheetState();
}

class _VaultEntrySheetState extends ConsumerState<_VaultEntrySheet> {
  late final TextEditingController _name;
  late final TextEditingController _username;
  late final TextEditingController _password;
  late final TextEditingController _note;
  late bool _acknowledged;
  bool _saving = false;
  String? _error;

  bool get _isNew => widget.existing == null;

  @override
  void initState() {
    super.initState();
    final e = widget.existing;
    _name = TextEditingController(text: e?.name ?? '');
    _username = TextEditingController(text: e?.username ?? '');
    _password = TextEditingController(text: e?.password ?? '');
    _note = TextEditingController(text: e?.note ?? '');
    // التعديل مش محتاج موافقة تانية؛ أول حفظ هو اللي لازم يتأكد منه.
    _acknowledged = !_isNew;
  }

  @override
  void dispose() {
    _name.dispose();
    _username.dispose();
    _password.dispose();
    _note.dispose();
    super.dispose();
  }

  void _generate() {
    const chars = 'ABCDEFGHJKLMNPQRSTUVWXYZabcdefghijkmnopqrstuvwxyz23456789!@#%&*';
    final rnd = Random.secure();
    final value = List.generate(16, (_) => chars[rnd.nextInt(chars.length)]).join();
    setState(() => _password.text = value);
  }

  Future<void> _save() async {
    if (_saving) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    final controller = ref.read(vaultControllerProvider.notifier);
    final ok = _isNew
        ? await controller.addEntry(
              name: _name.text,
              username: _username.text,
              password: _password.text,
              note: _note.text,
            ) !=
            null
        : await controller.updateEntry(widget.existing!.copyWith(
            name: _name.text.trim(),
            username: _username.text.trim(),
            password: _password.text,
            note: _note.text.trim(),
          ));
    if (!mounted) return;
    if (!ok) {
      setState(() {
        _saving = false;
        _error = ref.read(vaultControllerProvider).error ?? 'الحفظ فشل.';
      });
      return;
    }
    Navigator.of(context).pop();
  }

  Widget _label(String text) => Padding(
        padding: const EdgeInsets.only(bottom: 5),
        child: Text(text, style: vaultStyle(11.5, color: kVaultMuted, weight: FontWeight.w600)),
      );

  Widget _field(
    TextEditingController controller, {
    String hint = '',
    bool obscure = false,
    IconData? trailing,
    VoidCallback? onTrailing,
    TextInputType? keyboard,
  }) =>
      Container(
        decoration: BoxDecoration(
          color: const Color(0xFFF7F8FA),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: kVaultLine),
        ),
        padding: const EdgeInsets.symmetric(horizontal: 12),
        child: Row(
          children: [
            Expanded(
              child: TextField(
                controller: controller,
                obscureText: obscure,
                keyboardType: keyboard,
                style: vaultStyle(13),
                decoration: InputDecoration(
                  hintText: hint,
                  hintStyle: vaultStyle(12, color: kVaultMuted, weight: FontWeight.w500),
                  border: InputBorder.none,
                  isDense: true,
                  contentPadding: const EdgeInsets.symmetric(vertical: 14),
                ),
              ),
            ),
            if (trailing != null)
              GestureDetector(
                onTap: onTrailing,
                child: Icon(trailing, size: 18, color: kVaultBlue),
              ),
          ],
        ),
      );

  @override
  Widget build(BuildContext context) {
    final canSave = _acknowledged && _name.text.trim().isNotEmpty && !_saving;
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
        child: SafeArea(
          top: false,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const SizedBox(height: 10),
              Container(
                width: 44,
                height: 4,
                decoration: BoxDecoration(
                  color: const Color(0xFFD1D5DB),
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(14, 8, 14, 4),
                child: Row(
                  children: [
                    GestureDetector(
                      onTap: () => Navigator.of(context).pop(),
                      child: Text('إلغاء',
                          style: vaultStyle(13, color: kVaultMuted, weight: FontWeight.w600)),
                    ),
                    const Expanded(
                      child: Center(
                        child: Text('مدخل جديد',
                            style: TextStyle(
                                fontFamily: 'Cairo',
                                fontSize: 16,
                                fontWeight: FontWeight.w800,
                                color: kVaultInk)),
                      ),
                    ),
                    const SizedBox(width: 32),
                  ],
                ),
              ),
              Flexible(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(14, 4, 14, 20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _label('الاسم'),
                      _field(_name, hint: 'فيسبوك'),
                      const SizedBox(height: 12),
                      _label('الإيميل أو اليوزر'),
                      _field(_username, hint: 'mostafa@example.com', keyboard: TextInputType.emailAddress),
                      const SizedBox(height: 12),
                      _label('الباسورد'),
                      _field(
                        _password,
                        obscure: true,
                        hint: '••••••••',
                        trailing: Icons.autorenew_rounded,
                        onTrailing: _generate,
                      ),
                      const SizedBox(height: 4),
                      Text('دوس على العلامة عشان التطبيق يولّد باسورد قوي.',
                          style: vaultStyle(10, color: kVaultMuted, weight: FontWeight.w500)),
                      const SizedBox(height: 12),
                      _label('ملاحظة (اختياري)'),
                      _field(_note, hint: 'الحساب الأساسي'),
                      if (_isNew) ...[
                        const SizedBox(height: 16),
                        const VaultWarnBox(
                          title: 'قبل ما تحفظ، اعرف الحقيقتين دول',
                          body: 'المدخل بيتحفظ على الموبايل ده بس، ومش بيتبعت للسيرفر ولا للكلاود.\n'
                              'ولو غيّرت الموبايل أو مسحت التطبيق، المدخل مش هيرجع تاني. مفيش نسخة احتياطية '
                              'غير ملف تصدير انت تعمله بكلمة سر.',
                          icon: Icons.warning_amber_rounded,
                        ),
                        const SizedBox(height: 10),
                        GestureDetector(
                          onTap: () => setState(() => _acknowledged = !_acknowledged),
                          child: Row(
                            children: [
                              Container(
                                width: 20,
                                height: 20,
                                decoration: BoxDecoration(
                                  color: _acknowledged ? kVaultBlue : Colors.transparent,
                                  borderRadius: BorderRadius.circular(6),
                                  border: Border.all(
                                      color: _acknowledged ? kVaultBlue : kVaultLine),
                                ),
                                child: _acknowledged
                                    ? const Icon(Icons.check, size: 14, color: Colors.white)
                                    : null,
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                    'فهمت إن مفيش نسخة احتياطية، واحفظه على مسؤوليتي.',
                                    style: vaultStyle(11.5, weight: FontWeight.w600)),
                              ),
                            ],
                          ),
                        ),
                      ],
                      if (_error != null) ...[
                        const SizedBox(height: 10),
                        Text(_error!,
                            style: vaultStyle(11.5, color: kVaultRed, weight: FontWeight.w600)),
                      ],
                      const SizedBox(height: 16),
                      SizedBox(
                        height: 46,
                        width: double.infinity,
                        child: ElevatedButton(
                          onPressed: canSave ? _save : null,
                          style: ElevatedButton.styleFrom(
                            backgroundColor: kVaultBlue,
                            elevation: 0,
                            side: BorderSide.none,
                            disabledBackgroundColor: kVaultBlue.withValues(alpha: 0.35),
                            shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(14)),
                          ),
                          child: _saving
                              ? const SizedBox(
                                  width: 18,
                                  height: 18,
                                  child: CircularProgressIndicator(
                                      strokeWidth: 2, color: Colors.white),
                                )
                              : Text(_isNew ? 'احفظ المدخل' : 'احفظ التعديل',
                                  style: vaultStyle(14,
                                      weight: FontWeight.w700, color: Colors.white)),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
