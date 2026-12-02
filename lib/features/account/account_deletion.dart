import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../database/app_database.dart';
import '../../providers/fekra_provider.dart';

/// Permanently deletes the signed-in account (server record via the
/// `delete-account` Edge Function) and wipes all local data.
Future<void> confirmAndDeleteAccount(BuildContext context, WidgetRef ref) async {
  final confirmed = await showCupertinoDialog<bool>(
    context: context,
    builder: (ctx) => CupertinoAlertDialog(
      title: const Text('حذف الحساب نهائياً'),
      content: const Text(
        'سيتم حذف حسابك وكل بياناتك (المعاملات، المواعيد، الأشخاص، المهارات) من هذا الجهاز ومن خوادمنا. لا يمكن التراجع عن هذا الإجراء.',
      ),
      actions: [
        CupertinoDialogAction(onPressed: () => Navigator.pop(ctx, false), child: const Text('إلغاء')),
        CupertinoDialogAction(
          isDestructiveAction: true,
          onPressed: () => Navigator.pop(ctx, true),
          child: const Text('حذف نهائياً'),
        ),
      ],
    ),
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
