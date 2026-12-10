import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../database/app_database.dart';
import '../../providers/fekra_provider.dart';

/// الحساب اللي بيتحذف لازم المستخدم يكتب إيمهول بنفسه قبل الحذف.
/// مقارنة نص بسيطة: من غير مسافات، وحروف صغيرة، وعشان لو الإيميل فيه
/// حروف كبيرة في التسجيل مايبقاش الحذف مستحيل.
bool deleteEmailMatches(String typed, String? accountEmail) {
  final a = typed.trim().toLowerCase();
  final b = (accountEmail ?? '').trim().toLowerCase();
  if (b.isEmpty) return false;
  return a == b;
}

/// نافذة تأكيد الحذف: بتطلب الإيميل، وبتقفل بـ true بس لما يطابق.
/// لوحدها في widget عشان تتشال صورتها في الاختبار من غير شبكة.
class DeleteAccountDialog extends StatefulWidget {
  final String? accountEmail;

  const DeleteAccountDialog({super.key, required this.accountEmail});

  @override
  State<DeleteAccountDialog> createState() => _DeleteAccountDialogState();
}

class _DeleteAccountDialogState extends State<DeleteAccountDialog> {
  final _emailCtrl = TextEditingController();
  bool _canDelete = false;

  @override
  void dispose() {
    _emailCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return CupertinoAlertDialog(
      title: const Text('حذف الحساب نهائياً'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'سيتم حذف حسابك وكل بياناتك (المعاملات، المواعيد، الأشخاص، المهارات) من هذا الجهاز ومن خوادمنا. لا يمكن التراجع عن هذا الإجراء.',
          ),
          const SizedBox(height: 10),
          Text(
            'اكتب إيميل حسابك (${widget.accountEmail ?? 'مش معروف'}) عشان نتأكد إنك بتحذف الحساب الصح:',
          ),
          const SizedBox(height: 8),
          CupertinoTextField(
            controller: _emailCtrl,
            placeholder: 'الإيميل',
            keyboardType: TextInputType.emailAddress,
            autocorrect: false,
            enableSuggestions: false,
            textInputAction: TextInputAction.done,
            onChanged: (v) {
              final ok = deleteEmailMatches(v, widget.accountEmail);
              if (ok != _canDelete) setState(() => _canDelete = ok);
            },
          ),
        ],
      ),
      actions: [
        CupertinoDialogAction(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('إلغاء')),
        CupertinoDialogAction(
          isDestructiveAction: true,
          onPressed: _canDelete ? () => Navigator.pop(context, true) : null,
          child: Text(
            _canDelete ? 'حذف نهائياً' : 'اكتب الإيميل الأول',
            style: TextStyle(
              color: _canDelete ? null : const Color(0xFF8E8E93),
            ),
          ),
        ),
      ],
    );
  }
}

/// Permanently deletes the signed-in account (server record via the
/// `delete-account` Edge Function) and wipes all local data.
Future<void> confirmAndDeleteAccount(BuildContext context, WidgetRef ref) async {
  final accountEmail = Supabase.instance.client.auth.currentUser?.email;
  final confirmed = await showCupertinoDialog<bool>(
    context: context,
    builder: (ctx) => DeleteAccountDialog(accountEmail: accountEmail),
  );
  if (confirmed != true || !context.mounted) return;

  final messenger = ScaffoldMessenger.of(context);
  final router = GoRouter.of(context);
  final client = Supabase.instance.client;

  try {
    if (client.auth.currentSession != null) {
      final res = await client.functions.invoke('delete-account');
      if (res.status != 200) {
        throw Exception('delete failed (${res.status})');
      }
      try {
        await client.auth.signOut();
      } catch (_) {}
    }
    await ref.read(appDatabaseProvider).wipeAllData();
    ref.read(fekraProvider.notifier).resetAppData();
    ref.read(fekraProvider.notifier).signOut();
    router.go('/login');
    messenger.showSnackBar(const SnackBar(content: Text('تم حذف حسابك وبياناتك')));
  } catch (_) {
    messenger.showSnackBar(
      const SnackBar(content: Text('تعذر حذف الحساب. تأكد من اتصالك بالإنترنت وحاول مرة أخرى.')),
    );
  }
}
