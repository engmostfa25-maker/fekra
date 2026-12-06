import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Second factor for the owner console (TOTP authenticator app).
/// The server enforces it (admin_guard needs an aal2 session once the account
/// has a verified factor). This file only collects the code.
class AdminMfa {
  static SupabaseClient get _db => Supabase.instance.client;

  static Future<Map<String, dynamic>> state() async {
    final r = await _db.rpc('admin_mfa_state');
    return Map<String, dynamic>.from(r as Map);
  }

  /// Asks for the 6-digit code and upgrades the session to aal2. true on success.
  static Future<bool> verify(BuildContext context) async {
    final factors = await _db.auth.mfa.listFactors();
    if (factors.totp.isEmpty) return false;
    if (!context.mounted) return false;
    final id = factors.totp.first.id;
    final ok = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => Directionality(textDirection: TextDirection.rtl, child: _CodeSheet(factorId: id)),
    );
    return ok == true;
  }

  /// Enrols a new authenticator app. true when the factor ended up verified.
  static Future<bool> enrol(BuildContext context) async {
    final res = await _db.auth.mfa.enroll(factorType: FactorType.totp, friendlyName: 'fekra-owner-${DateTime.now().millisecondsSinceEpoch}');
    if (!context.mounted) return false;
    final ok = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => Directionality(
        textDirection: TextDirection.rtl,
        child: _CodeSheet(factorId: res.id, secret: res.totp?.secret, uri: res.totp?.uri),
      ),
    );
    if (ok != true) {
      try {
        await _db.auth.mfa.unenroll(res.id);
      } catch (_) {}
    }
    return ok == true;
  }
}

class _CodeSheet extends StatefulWidget {
  final String factorId;
  final String? secret;
  final String? uri;
  const _CodeSheet({required this.factorId, this.secret, this.uri});

  @override
  State<_CodeSheet> createState() => _CodeSheetState();
}

class _CodeSheetState extends State<_CodeSheet> {
  final _code = TextEditingController();
  bool _busy = false;
  String? _err;

  @override
  void dispose() {
    _code.dispose();
    super.dispose();
  }

  Future<void> _go() async {
    final c = _code.text.trim();
    if (c.length != 6) {
      setState(() => _err = 'اكتب الكود من ٦ أرقام.');
      return;
    }
    setState(() {
      _busy = true;
      _err = null;
    });
    try {
      await Supabase.instance.client.auth.mfa.challengeAndVerify(factorId: widget.factorId, code: c);
      if (mounted) Navigator.pop(context, true);
    } catch (_) {
      if (mounted) {
        setState(() {
          _busy = false;
          _err = 'الكود غلط أو انتهى. جرّب الكود الجديد.';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final enrolling = widget.secret != null;
    return Padding(
      padding: EdgeInsets.fromLTRB(20, 4, 20, 20 + MediaQuery.of(context).viewInsets.bottom),
      child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text(enrolling ? 'تفعيل التحقق بخطوتين' : 'كود التحقق', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
        const SizedBox(height: 10),
        if (enrolling) ...[
          const Text('افتح تطبيق Authenticator (جوجل أو أي تطبيق تاني) واختار إضافة حساب بمفتاح يدوي، وحط المفتاح ده:'),
          const SizedBox(height: 10),
          Directionality(
            textDirection: TextDirection.ltr,
            child: SelectableText(widget.secret!, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700, letterSpacing: 1.5)),
          ),
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: TextButton.icon(
              onPressed: () => Clipboard.setData(ClipboardData(text: widget.secret!)),
              icon: const Icon(Icons.copy, size: 16),
              label: const Text('نسخ المفتاح'),
            ),
          ),
          const Text('بعدها اكتب الكود اللي ظهر في التطبيق.'),
        ] else
          const Text('اكتب الكود الحالي من تطبيق Authenticator.'),
        const SizedBox(height: 12),
        TextField(
          controller: _code,
          keyboardType: TextInputType.number,
          maxLength: 6,
          textAlign: TextAlign.center,
          inputFormatters: [FilteringTextInputFormatter.digitsOnly],
          style: const TextStyle(fontSize: 24, letterSpacing: 6),
          onSubmitted: (_) => _go(),
          decoration: InputDecoration(counterText: '', errorText: _err, border: const OutlineInputBorder()),
        ),
        const SizedBox(height: 10),
        FilledButton(onPressed: _busy ? null : _go, child: Text(_busy ? '...' : 'تأكيد')),
      ]),
    );
  }
}
