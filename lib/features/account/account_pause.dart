import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// إيقاف الحساب مؤقتاً — مش حذف.
///
/// البان في المصادقة بيقفل الدخول لمدة يختارها المستخدم، و user_limits.blocked
/// بيوقف المساعد. مفيش أي بيانات بتتمسح، لا على السيرفر ولا على الجهاز، فالحساب
/// بيرجع بنفس الإيميل وبنفس كل حاجة لما المدة تخلص.
Future<void> confirmAndPauseAccount(BuildContext context, WidgetRef ref) async {
  final days = await showModalBottomSheet<int>(
    context: context,
    backgroundColor: Colors.transparent,
    isScrollControlled: true,
    builder: (_) => const PauseAccountSheet(),
  );
  if (days == null || !context.mounted) return;

  final until = DateTime.now().add(Duration(days: days));
  final confirmed = await showCupertinoDialog<bool>(
    context: context,
    builder: (ctx) => CupertinoAlertDialog(
      title: const Text('إيقاف الحساب مؤقتاً'),
      content: Text(
        'هيتوقف الدخول لحسابك لحد ${_arDate(until)}، وبعدها بيرجع لوحده.\n\n'
        'ده مش حذف: المصاريف والمواعيد ودفتر الناس وكل بياناتك بتفضل زي ما هي، '
        'وترجع بنفس الإيميل وتلاقي كل حاجة مكانها.',
        style: const TextStyle(fontFamily: 'Cairo', height: 1.5),
      ),
      actions: [
        CupertinoDialogAction(
          onPressed: () => Navigator.pop(ctx, false),
          child: const Text('رجوع'),
        ),
        CupertinoDialogAction(
          isDestructiveAction: true,
          onPressed: () => Navigator.pop(ctx, true),
          child: const Text('أوقف الحساب'),
        ),
      ],
    ),
  );
  if (confirmed != true || !context.mounted) return;

  final messenger = ScaffoldMessenger.of(context);
  final router = GoRouter.of(context);
  final client = Supabase.instance.client;
  try {
    final res = await client.functions.invoke(
      'account-status',
      body: {'action': 'pause', 'days': days},
    );
    if (res.status != 200) throw Exception('pause failed (${res.status})');
    // بنسجّل خروج بس، من غير أي مسح للبيانات المحلية.
    try {
      await client.auth.signOut();
    } catch (_) {}
    router.go('/login');
    messenger.showSnackBar(
      SnackBar(
        content: Text(
          'حسابك متوقف لحد ${_arDate(until)}. بياناتك محفوظة، وترجع بنفس الإيميل.',
          style: const TextStyle(fontFamily: 'Cairo'),
        ),
      ),
    );
  } catch (_) {
    messenger.showSnackBar(
      const SnackBar(
        content: Text(
          'مقدرتش أوقف الحساب. اتأكد من اتصالك وجرّب تاني.',
          style: TextStyle(fontFamily: 'Cairo'),
        ),
      ),
    );
  }
}

String _arDate(DateTime d) => '${d.day}/${d.month}/${d.year}';

/// شيت اختيار المدة. منفصل في widget عشان يتعرض ويتصوّر لوحده.
class PauseAccountSheet extends StatefulWidget {
  const PauseAccountSheet({Key? key}) : super(key: key);

  @override
  State<PauseAccountSheet> createState() => _PauseAccountSheetState();
}

class _PauseAccountSheetState extends State<PauseAccountSheet> {
  int _days = 30;

  static const _options = <(int, String, String)>[
    (30, 'شهر', 'أقصر مدة — بيرجع لوحده بعد 30 يوم'),
    (90, '٣ شهور', 'مناسبة لو مش هتستخدم التطبيق فترة'),
    (365, 'سنة', 'أطول مدة — لسه بنفس الشروط، بياناتك محفوظة'),
  ];

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final dark = theme.brightness == Brightness.dark;
    return Container(
      decoration: BoxDecoration(
        color: theme.scaffoldBackgroundColor,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
      ),
      padding: const EdgeInsets.fromLTRB(20, 10, 20, 24),
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 42,
                height: 4,
                decoration: BoxDecoration(
                  color: dark ? const Color(0xFF3A3F48) : const Color(0xFFD8DCE3),
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
            ),
            const SizedBox(height: 18),
            Row(
              children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: const Color(0xFFFF9500).withValues(alpha: dark ? 0.18 : 0.12),
                    borderRadius: BorderRadius.circular(13),
                  ),
                  child: const Icon(CupertinoIcons.pause_fill, color: Color(0xFFFF9500), size: 20),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'إيقاف الحساب مؤقتاً',
                        style: TextStyle(
                          fontFamily: 'Cairo',
                          fontSize: 17,
                          fontWeight: FontWeight.w800,
                          color: theme.colorScheme.onSurface,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'ده مش حذف — بياناتك بتفضل زي ما هي',
                        style: TextStyle(
                          fontFamily: 'Cairo',
                          fontSize: 12,
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: const Color(0xFFFF9500).withValues(alpha: dark ? 0.12 : 0.08),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(CupertinoIcons.info_circle_fill, color: Color(0xFFFF9500), size: 16),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'مش هتقدر تدخل التطبيق طول المدة، وبعدها بترجع بنفس الإيميل وتلاقي كل حاجة مكانها: المصاريف، المواعيد، دفتر الناس، والباقة.',
                      style: TextStyle(
                        fontFamily: 'Cairo',
                        fontSize: 12,
                        height: 1.5,
                        color: theme.colorScheme.onSurface,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            for (final o in _options) ...[
              _OptionRow(
                title: o.$2,
                subtitle: o.$3,
                selected: _days == o.$1,
                onTap: () => setState(() => _days = o.$1),
              ),
              const SizedBox(height: 8),
            ],
            const SizedBox(height: 8),
            SizedBox(
              width: double.infinity,
              child: CupertinoButton(
                color: const Color(0xFFFF9500),
                borderRadius: BorderRadius.circular(16),
                onPressed: () => Navigator.pop(context, _days),
                child: const Text(
                  'كمّل',
                  style: TextStyle(fontFamily: 'Cairo', fontWeight: FontWeight.w700),
                ),
              ),
            ),
            const SizedBox(height: 10),
            Center(
              child: Text(
                'لو عايز تمسح كل حاجة خالص، فيه «حذف الحساب» في الإعدادات.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontFamily: 'Cairo',
                  fontSize: 11,
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _OptionRow extends StatelessWidget {
  final String title;
  final String subtitle;
  final bool selected;
  final VoidCallback onTap;
  const _OptionRow({
    required this.title,
    required this.subtitle,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Material(
      color: selected
          ? const Color(0xFFFF9500).withValues(alpha: theme.brightness == Brightness.dark ? 0.16 : 0.09)
          : theme.colorScheme.surface,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: selected ? const Color(0xFFFF9500) : Colors.transparent,
              width: 1.5,
            ),
          ),
          child: Row(
            children: [
              Icon(
                selected ? CupertinoIcons.checkmark_circle_fill : CupertinoIcons.circle,
                size: 20,
                color: selected ? const Color(0xFFFF9500) : theme.colorScheme.onSurfaceVariant,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: TextStyle(
                        fontFamily: 'Cairo',
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: theme.colorScheme.onSurface,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      style: TextStyle(
                        fontFamily: 'Cairo',
                        fontSize: 11,
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
