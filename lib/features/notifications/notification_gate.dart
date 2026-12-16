import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/utils/platform_settings.dart';
import 'notification_readiness.dart';

const _packageId = 'com.fekra.app';
const _shownKey = 'fekra_notif_gate_last_shown_v1';

/// بيوري المستخدم الحالات اللي ممانعة التنبيهات إنها تخرج والتطبيق مقفول،
/// وكل واحدة بزرار يفتحلها إعدادات النظام بالظبط. بيتنادى مرة كل ١٢ ساعة
/// بحد أقصى، ومايظهرش لو كله تمام.
Future<void> maybeShowNotificationGate(BuildContext context) async {
  // في الاختبارات مفيش نظام حقيقي، فالشيت مايظهرش ويلخبط الرندرات.
  if (!kIsWeb && Platform.environment['FLUTTER_TEST'] == 'true') return;
  try {
    final prefs = await SharedPreferences.getInstance();
    final last = prefs.getInt(_shownKey) ?? 0;
    final now = DateTime.now().millisecondsSinceEpoch;
    if (now - last < const Duration(hours: 12).inMilliseconds) return;
    final readiness = await NotificationReadiness.check();
    if (readiness.ready) return;
    await prefs.setInt(_shownKey, now);
    if (!context.mounted) return;
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => NotificationGateSheet(initial: readiness),
    );
  } catch (e) {
    debugPrint('notification gate failed: $e');
  }
}

class NotificationGateSheet extends StatefulWidget {
  const NotificationGateSheet({super.key, required this.initial});

  final NotificationReadiness initial;

  @override
  State<NotificationGateSheet> createState() => _NotificationGateSheetState();
}

class _NotificationGateSheetState extends State<NotificationGateSheet> {
  late NotificationReadiness _r = widget.initial;
  bool _busy = false;

  Future<void> _recheck() async {
    setState(() => _busy = true);
    final r = await NotificationReadiness.check();
    if (!mounted) return;
    setState(() {
      _r = r;
      _busy = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final blockers = _r.blockers;
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text('التنبيهات مش هتوصل والتطبيق مقفول',
                style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
            const SizedBox(height: 6),
            Text(
              blockers.isEmpty
                  ? 'تمام، كل حاجة مظبوطة دلوقتي.'
                  : 'أندرويد بيقفل التنبيهات لو واحدة من دي مش متظبطة. دوس على كل سطر يفتحلك المكان اللي فيه الإعداد بالظبط.',
              style: TextStyle(
                  fontSize: 12.5,
                  height: 1.5,
                  color: Theme.of(context).colorScheme.onSurfaceVariant),
            ),
            const SizedBox(height: 12),
            for (final b in blockers) _Row(blocker: b, onOpen: _open),
            // التشغيل التلقائي مش حالة بنقدر نقراها، فبنوريها دايمًا.
            _Row(
              title: 'التشغيل التلقائي (Infinix / Tecno / Xiaomi)',
              body: 'من إعدادات الجهاز: التطبيق يشتغل تلقائيًا ويشتغل في الخلفية.',
              action: 'افتح الإعدادات',
              onCustom: PlatformSettings.openSecuritySettings,
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: _busy ? null : _recheck,
                    child: Text(_busy ? 'بيفحص…' : 'افحص تاني'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: FilledButton(
                    onPressed: () => Navigator.of(context).maybePop(),
                    child: const Text('تمام'),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _open(NotifBlocker b) async {
    switch (b) {
      case NotifBlocker.notificationsOff:
        await PlatformSettings.openNotificationSettings(_packageId);
      case NotifBlocker.exactAlarmsOff:
        await PlatformSettings.openExactAlarmSettings(_packageId);
      case NotifBlocker.batteryOptimized:
        await PlatformSettings.requestBatteryExemption(_packageId);
    }
  }
}

class _Row extends StatelessWidget {
  const _Row({
    this.blocker,
    this.onOpen,
    this.title,
    this.body,
    this.action,
    this.onCustom,
  });

  final NotifBlocker? blocker;
  final Future<void> Function(NotifBlocker)? onOpen;
  final Future<void> Function()? onCustom;
  final String? title;
  final String? body;
  final String? action;

  @override
  Widget build(BuildContext context) {
    final t = title ?? _titleFor(blocker!);
    final d = body ?? _bodyFor(blocker!);
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(t,
                    style: const TextStyle(
                        fontSize: 13.5, fontWeight: FontWeight.w700)),
                const SizedBox(height: 3),
                Text(d,
                    style: TextStyle(
                        fontSize: 11.5,
                        height: 1.45,
                        color: Theme.of(context).colorScheme.onSurfaceVariant)),
              ],
            ),
          ),
          const SizedBox(width: 8),
          TextButton(
            onPressed: () {
              if (onCustom != null) {
                onCustom!();
              } else {
                onOpen!(blocker!);
              }
            },
            child: Text(action ?? 'افتح'),
          ),
        ],
      ),
    );
  }

  static String _titleFor(NotifBlocker b) => switch (b) {
        NotifBlocker.notificationsOff => 'إشعارات التطبيق مقفولة',
        NotifBlocker.exactAlarmsOff => 'إذن المنبهات الدقيقة مش متفعّل',
        NotifBlocker.batteryOptimized => 'البطارية مسموح لها تقفل التطبيق',
      };

  static String _bodyFor(NotifBlocker b) => switch (b) {
        NotifBlocker.notificationsOff =>
          'من غير الإذن ده مفيش أي تنبيه بيظهر خالص.',
        NotifBlocker.exactAlarmsOff =>
          'من غيره التنبيه بيتأخر دقايق أو ساعات، وأحيانًا مايجيش.',
        NotifBlocker.batteryOptimized =>
          'لازم التطبيق يبقى مستثنى من تحسين البطارية عشان يفضل مسلّح.',
      };
}
