import '../../ai_companion/companion_nav.dart';
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../services/phone_activation.dart';
import '../services/phone_format.dart';

/// Account activation: the user enters their WhatsApp number and confirms the
/// 6-digit code Fekra sends there.
class PhoneActivationScreen extends StatefulWidget {
  const PhoneActivationScreen({super.key});

  @override
  State<PhoneActivationScreen> createState() => _PhoneActivationScreenState();
}

class _PhoneActivationScreenState extends State<PhoneActivationScreen> {
  final _phoneCtrl = TextEditingController();
  final _codeCtrl = TextEditingController();
  String? _e164;
  bool _busy = false;
  String? _error;
  int _cooldown = 0;
  Timer? _timer;

  @override
  void dispose() {
    _timer?.cancel();
    _phoneCtrl.dispose();
    _codeCtrl.dispose();
    super.dispose();
  }

  void _startCooldown() {
    _timer?.cancel();
    setState(() => _cooldown = 45);
    _timer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) return t.cancel();
      setState(() => _cooldown = _cooldown - 1);
      if (_cooldown <= 0) t.cancel();
    });
  }

  Future<void> _send() async {
    final e164 = EgyptPhone.normalize(_phoneCtrl.text);
    if (e164 == null) {
      setState(() => _error = 'اكتب رقم موبايل مصري صحيح، مثال: 01012345678');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await PhoneActivation.sendCode(e164);
      if (!mounted) return;
      setState(() => _e164 = e164);
      _startCooldown();
    } on AuthException catch (e) {
      final m = e.message.toLowerCase();
      setState(() => _error = m.contains('rate') || m.contains('seconds')
          ? 'استنى شوية قبل ما تطلب كود جديد.'
          : m.contains('already') || m.contains('registered')
              ? 'الرقم ده مربوط بحساب تاني.'
              : 'ماقدرناش نبعت الكود دلوقتي. جرّب تاني بعد شوية.');
    } catch (_) {
      setState(() => _error = 'مفيش اتصال بالسيرفر. اتأكد من النت وجرّب تاني.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _verify() async {
    final code = _codeCtrl.text.trim();
    if (code.length != 6) {
      setState(() => _error = 'اكتب الكود المكوّن من ٦ أرقام.');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await PhoneActivation.verify(_e164!, code);
      final prefs = await SharedPreferences.getInstance();
      final done = prefs.getBool('hasCompletedProfileSetup') ?? false;
      if (!mounted) return;
      context.go(done ? kHomeRoute : '/quick-setup');
    } on AuthException {
      setState(() => _error = 'الكود غلط أو انتهت صلاحيته.');
    } catch (_) {
      setState(() => _error = 'مفيش اتصال بالسيرفر. جرّب تاني.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final codeStep = _e164 != null;
    return Scaffold(
      appBar: AppBar(title: const Text('تفعيل الحساب')),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 460),
            child: ListView(
              padding: const EdgeInsets.all(24),
              children: [
                Icon(Icons.chat, size: 56, color: theme.colorScheme.primary),
                const SizedBox(height: 16),
                Text(
                  codeStep ? 'اكتب الكود اللي وصلك على واتساب' : 'فعّل حسابك بالواتساب',
                  textAlign: TextAlign.center,
                  style: theme.textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 8),
                Text(
                  codeStep
                      ? 'بعتنا كود من ٦ أرقام على ${EgyptPhone.display(_e164!)}'
                      : 'هنبعتلك كود تفعيل على رقم الواتساب بتاعك.',
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodyMedium?.copyWith(color: theme.colorScheme.onSurfaceVariant),
                ),
                const SizedBox(height: 24),
                if (!codeStep)
                  TextField(
                    controller: _phoneCtrl,
                    keyboardType: TextInputType.phone,
                    textDirection: TextDirection.ltr,
                    decoration: const InputDecoration(
                      labelText: 'رقم الموبايل',
                      hintText: '01012345678',
                      prefixText: '+20  ',
                      border: OutlineInputBorder(),
                    ),
                    onSubmitted: (_) => _send(),
                  )
                else
                  TextField(
                    controller: _codeCtrl,
                    keyboardType: TextInputType.number,
                    textAlign: TextAlign.center,
                    textDirection: TextDirection.ltr,
                    maxLength: 6,
                    autofillHints: const [AutofillHints.oneTimeCode],
                    inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                    style: const TextStyle(fontSize: 28, letterSpacing: 10, fontWeight: FontWeight.w700),
                    decoration: const InputDecoration(counterText: '', border: OutlineInputBorder()),
                    onChanged: (v) {
                      if (v.length == 6 && !_busy) _verify();
                    },
                  ),
                if (_error != null) ...[
                  const SizedBox(height: 12),
                  Text(_error!, textAlign: TextAlign.center, style: TextStyle(color: theme.colorScheme.error)),
                ],
                const SizedBox(height: 20),
                FilledButton(
                  onPressed: _busy ? null : (codeStep ? _verify : _send),
                  style: FilledButton.styleFrom(padding: const EdgeInsets.symmetric(vertical: 16)),
                  child: _busy
                      ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
                      : Text(codeStep ? 'تأكيد' : 'ابعت الكود'),
                ),
                if (codeStep) ...[
                  const SizedBox(height: 8),
                  TextButton(
                    onPressed: _busy || _cooldown > 0 ? null : _send,
                    child: Text(_cooldown > 0 ? 'ابعت تاني بعد $_cooldown ثانية' : 'ابعت الكود تاني'),
                  ),
                  TextButton(
                    onPressed: _busy
                        ? null
                        : () => setState(() {
                              _e164 = null;
                              _codeCtrl.clear();
                              _error = null;
                            }),
                    child: const Text('غيّر الرقم'),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
