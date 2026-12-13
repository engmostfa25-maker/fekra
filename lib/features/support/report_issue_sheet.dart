import 'package:flutter/cupertino.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// "ابلغ عن مشكلة": رسالة واحدة بتروح تذكرة في لوحة الإدارة.
///
/// التذكرة بتتكتب من حساب المستخدم نفسه (RLS: صاحبها بس اللي يكتبها)،
/// فمفيش أي مفتاح خدمة في التطبيق.
class ReportIssueSheet extends StatefulWidget {
  const ReportIssueSheet({Key? key}) : super(key: key);

  static Future<void> show(BuildContext context) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      isDismissible: true,
      backgroundColor: Colors.transparent,
      builder: (_) => const ReportIssueSheet(),
    );
  }

  @override
  State<ReportIssueSheet> createState() => _ReportIssueSheetState();
}

class _ReportIssueSheetState extends State<ReportIssueSheet> {
  final _ctrl = TextEditingController();
  bool _sending = false;
  String? _error;
  String? _sentId;

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  String? get _userId {
    try {
      return Supabase.instance.client.auth.currentUser?.id;
    } catch (_) {
      return null;
    }
  }

  String get _platform => switch (defaultTargetPlatform) {
        TargetPlatform.iOS => 'iOS',
        TargetPlatform.android => 'Android',
        TargetPlatform.macOS => 'macOS',
        TargetPlatform.windows => 'Windows',
        TargetPlatform.linux => 'Linux',
        TargetPlatform.fuchsia => 'Fuchsia',
      };

  Future<void> _send() async {
    final text = _ctrl.text.trim();
    if (text.length < 5) {
      setState(() => _error = 'اكتب المشكلة في سطرين عشان نقدر نساعد.');
      return;
    }
    final uid = _userId;
    if (uid == null) {
      setState(() => _error = 'سجّل دخول الأول عشان نعرف نرد عليك.');
      return;
    }
    setState(() {
      _sending = true;
      _error = null;
    });
    try {
      var version = '';
      try {
        version = (await PackageInfo.fromPlatform()).version;
      } catch (_) {}
      final row = await Supabase.instance.client
          .from('support_tickets')
          .insert({
            'user_id': uid,
            'message': text,
            'app_version': version,
            'platform': _platform,
          })
          .select('id')
          .maybeSingle();
      if (!mounted) return;
      setState(() {
        _sending = false;
        _sentId = (row?['id'] as String?)?.substring(0, 8).toUpperCase() ?? 'تم';
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _sending = false;
        _error = 'مش قادر أبعت دلوقتي. جرّب تاني بعد شوية.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final onSurface = theme.colorScheme.onSurface;
    final muted = theme.colorScheme.onSurfaceVariant;
    final sent = _sentId != null;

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
                sent ? 'وصلتنا' : 'ابلغ عن مشكلة',
                style: TextStyle(
                    fontSize: 17, fontWeight: FontWeight.w700, fontFamily: 'Cairo', color: onSurface),
              ),
              const SizedBox(height: 6),
              Text(
                sent
                    ? 'رقم التذكرة $_sentId. هتشوفها في لوحة الإدارة وهنرد عليك على نفس الرقم.'
                    : 'اكتب اللي حصل بالتفصيل. إصدار التطبيق ونوع الموبايل بيتبعتوا معاك تلقائي.',
                style: TextStyle(fontSize: 12.5, height: 1.5, fontFamily: 'Cairo', color: muted),
              ),
              if (!sent) ...[
                const SizedBox(height: 14),
                TextField(
                  controller: _ctrl,
                  minLines: 4,
                  maxLines: 8,
                  textInputAction: TextInputAction.newline,
                  style: const TextStyle(fontFamily: 'Cairo', fontSize: 13),
                  decoration: InputDecoration(
                    hintText: 'مثال: لما بفتح مواعيدي مش بيظهر وقت الشغل.',
                    hintStyle: const TextStyle(fontFamily: 'Cairo', fontSize: 12.5),
                    filled: true,
                    fillColor: theme.colorScheme.surfaceContainerHighest.withValues(alpha: 0.6),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: BorderSide.none,
                    ),
                  ),
                ),
                if (_error != null) ...[
                  const SizedBox(height: 8),
                  Text(_error!,
                      style: const TextStyle(
                          fontSize: 12, fontFamily: 'Cairo', color: Color(0xFFFF3B30))),
                ],
                const SizedBox(height: 16),
                SizedBox(
                  width: double.infinity,
                  child: CupertinoButton(
                    padding: const EdgeInsets.symmetric(vertical: 13),
                    color: const Color(0xFF007AFF),
                    borderRadius: BorderRadius.circular(16),
                    onPressed: _sending ? null : _send,
                    child: Text(
                      _sending ? 'بيبعت...' : 'ابعت',
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        fontFamily: 'Cairo',
                        color: Colors.white,
                      ),
                    ),
                  ),
                ),
              ] else
                const SizedBox(height: 12),
              Center(
                child: TextButton(
                  onPressed: () => Navigator.of(context).pop(),
                  child: Text('قفل',
                      style: TextStyle(fontSize: 13, fontFamily: 'Cairo', color: muted)),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
