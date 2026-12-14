import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../providers/fekra_provider.dart';
import '../ai_companion/screens/usage_access_screen.dart';
import '../ai_companion/services/usage_service.dart';

/// وقت الشاشة مقابل خطة النهاردة.
///
/// قراءة الاستخدام بتحصل من قناة أندرويد الموجودة أصلًا (Usage access)، ومفيش
/// أي قراءة قبل ما المستخدم يوافق ويفتح الإذن من إعدادات النظام. الحساب محلي:
/// صفر سنت، مفيش أي نداء سيرفر.
class ScreenTimeScreen extends ConsumerStatefulWidget {
  const ScreenTimeScreen({super.key, this.clock, this.debugUsage});

  final DateTime Function()? clock;

  /// للاختبارات والصور بس: قراءة جاهزة بدل قراءة الجهاز.
  final UsageSnapshot? debugUsage;

  static String duration(int minutes) {
    if (minutes < 60) return '$minutes دقيقة';
    final h = minutes ~/ 60;
    final m = minutes % 60;
    return m == 0 ? '$h ساعة' : '$h ساعة و$m دقيقة';
  }

  static String timeOf(DateTime at) {
    final h = at.hour % 12 == 0 ? 12 : at.hour % 12;
    return '$h:${at.minute.toString().padLeft(2, '0')} ${at.hour < 12 ? 'ص' : 'م'}';
  }


  @override
  ConsumerState<ScreenTimeScreen> createState() => _ScreenTimeScreenState();
}

class _ScreenTimeScreenState extends ConsumerState<ScreenTimeScreen> {
  UsageSnapshot? _usage;
  bool _loading = true;
  bool _consent = false;
  bool _access = false;

  DateTime get _now => (widget.clock ?? DateTime.now)();

  @override
  void initState() {
    super.initState();
    _refresh();
  }

  Future<void> _refresh() async {
    if (widget.debugUsage != null) {
      setState(() {
        _consent = true;
        _access = true;
        _usage = widget.debugUsage;
        _loading = false;
      });
      return;
    }
    final consent = await UsageService.hasConsent();
    final access = await UsageService.hasAccess();
    UsageSnapshot? usage;
    if (consent && access) usage = await UsageService.today();
    if (!mounted) return;
    setState(() {
      _consent = consent;
      _access = access;
      _usage = usage;
      _loading = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final state = ref.watch(fekraProvider);
    final now = _now;
    final today = DateTime(now.year, now.month, now.day);
    final remaining = state.events
        .where((e) => !e.isCompleted)
        .where((e) => e.startTime.year == today.year &&
            e.startTime.month == today.month &&
            e.startTime.day == today.day)
        .toList()
      ..sort((a, b) => a.startTime.compareTo(b.startTime));
    final setting = state.screenTime;
    final reminder = setting['enabled'] as bool? ?? false;
    final hour = (setting['hour'] as num?)?.toInt() ?? 20;

    Widget card({required Widget child}) => Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: theme.colorScheme.surface,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: theme.colorScheme.outlineVariant),
          ),
          child: child,
        );

    if (_loading) {
      return Scaffold(
        appBar: AppBar(title: const Text('وقت الشاشة')),
        body: const Center(child: CircularProgressIndicator()),
      );
    }

    if (!_consent || !_access) {
      return Scaffold(
        appBar: AppBar(title: const Text('وقت الشاشة')),
        body: Padding(
          padding: const EdgeInsets.all(16),
          child: card(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text('محتاج إذن استخدام التطبيقات',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                const SizedBox(height: 8),
                Text(
                  'عشان أعرف وقت الشاشة، أندرويد لازم يسمح للتطبيق يقرا استخدام التطبيقات. مفيش حاجة بتتقرا قبل ما توافق وتفتح الإذن من إعدادات النظام، والقراءة كلها على جهازك.',
                  style: TextStyle(color: theme.colorScheme.onSurfaceVariant, height: 1.6),
                ),
                const SizedBox(height: 16),
                FilledButton(
                  onPressed: () async {
                    await Navigator.of(context).push(
                      MaterialPageRoute(builder: (_) => const UsageAccessScreen()),
                    );
                    await _refresh();
                  },
                  child: const Text('افتح الإعداد'),
                ),
              ],
            ),
          ),
        ),
      );
    }

    final usage = _usage;
    return Scaffold(
      appBar: AppBar(
        title: const Text('وقت الشاشة'),
        actions: [
          IconButton(onPressed: _refresh, tooltip: 'تحديث', icon: const Icon(Icons.refresh)),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
        children: [
          card(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text('على الموبايل النهاردة',
                    style: TextStyle(fontSize: 14, color: theme.colorScheme.onSurfaceVariant)),
                const SizedBox(height: 6),
                Text(
                  usage == null ? 'مش قادر أقرا الاستخدام' : ScreenTimeScreen.duration(usage.totalMinutes),
                  style: TextStyle(
                      fontSize: 36,
                      fontWeight: FontWeight.bold,
                      color: theme.colorScheme.primary),
                ),
                if (usage != null && usage.topApps.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  for (final app in usage.topApps.take(3))
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 3),
                      child: Row(
                        children: [
                          Expanded(child: Text(app.name)),
                          Text(ScreenTimeScreen.duration(app.minutes),
                              style: TextStyle(
                                  fontSize: 12, color: theme.colorScheme.onSurfaceVariant)),
                        ],
                      ),
                    ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 12),
          card(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text('فاضل من خطة النهاردة: ${remaining.length}',
                    style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold)),
                const SizedBox(height: 8),
                if (remaining.isEmpty)
                  Text('كل حاجة النهاردة خلصت.',
                      style: TextStyle(color: theme.colorScheme.onSurfaceVariant))
                else
                  for (final event in remaining.take(6))
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 4),
                      child: Row(
                        children: [
                          Expanded(child: Text(event.title)),
                          Text(ScreenTimeScreen.timeOf(event.startTime),
                              style: TextStyle(
                                  fontSize: 12, color: theme.colorScheme.onSurfaceVariant)),
                        ],
                      ),
                    ),
                const SizedBox(height: 10),
                Text(
                  usage == null
                      ? 'الاستخدام مش متاح دلوقتي.'
                      : 'قعدت ${ScreenTimeScreen.duration(usage.totalMinutes)} على الموبايل، وفاضل ${remaining.length} حاجة من خطتك.',
                  style: TextStyle(
                      fontSize: 12, color: theme.colorScheme.onSurfaceVariant, height: 1.6),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          card(
            child: Material(
              type: MaterialType.transparency,
              child: SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('تذكير الساعة ٨ م'),
                subtitle: const Text('تنبيه واحد بالليل يفتح الشاشة دي'),
                value: reminder,
                onChanged: (value) => ref
                    .read(fekraProvider.notifier)
                    .setScreenTimeReminder(enabled: value, hour: hour),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
