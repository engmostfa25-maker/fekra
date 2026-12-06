import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import '../../../core/utils/platform_settings.dart';
import '../../ai_router/services/smart_reminder_service.dart';

/// Live state of the three things that decide whether a reminder can reach the
/// phone while the app is closed, plus a real one-minute background test.
class NotificationHealthCard extends StatefulWidget {
  const NotificationHealthCard({Key? key}) : super(key: key);

  @override
  State<NotificationHealthCard> createState() => _NotificationHealthCardState();
}

class _NotificationHealthCardState extends State<NotificationHealthCard> {
  static const String _packageId = 'com.fekra.app';

  bool? _allowed;
  bool? _exact;
  int _pending = 0;
  bool _loading = true;
  bool _testing = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final allowed = await SmartReminderService.notificationsAllowed();
    final exact = await SmartReminderService.exactAlarmsAllowed();
    final pending = await SmartReminderService.pendingAlertCount();
    if (!mounted) return;
    setState(() {
      _allowed = allowed;
      _exact = exact;
      _pending = pending;
      _loading = false;
    });
  }

  Future<void> _enable() async {
    await SmartReminderService.requestAlertPermissions();
    await _load();
  }

  Future<void> _open(Future<void> Function() action) async {
    await action();
    // Give him time to change the setting and come back.
    await Future.delayed(const Duration(seconds: 2));
    await _load();
  }

  Future<void> _test() async {
    setState(() => _testing = true);
    await SmartReminderService.scheduleTestAlert();
    await Future.delayed(const Duration(seconds: 1));
    await _load();
    if (!mounted) return;
    setState(() => _testing = false);
    showCupertinoDialog(
      context: context,
      builder: (c) => CupertinoAlertDialog(
        title: const Text('جرّب دلوقتي', style: TextStyle(fontFamily: 'Cairo')),
        content: const Text(
          'سجّلنا إشعار بعد دقيقة من دلوقتي. اقفل التطبيق خالص من الريسنت، واستنى الدقيقة. لو الإشعار وصلك يبقى التنبيهات شغالة بره التطبيق.',
          textAlign: TextAlign.right,
          style: TextStyle(fontFamily: 'Cairo'),
        ),
        actions: [
          CupertinoDialogAction(
            isDefaultAction: true,
            onPressed: () => Navigator.pop(c),
            child: const Text('تمام', style: TextStyle(fontFamily: 'Cairo')),
          ),
        ],
      ),
    );
  }

  Widget _row({
    required IconData icon,
    required Color color,
    required String title,
    required String state,
    required bool ok,
    bool neutral = false,
    required String actionLabel,
    required VoidCallback onTap,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      child: Row(
        children: [
          Container(
            width: 30,
            height: 30,
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(9),
            ),
            child: Icon(icon, size: 17, color: color),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(title,
                    textAlign: TextAlign.right,
                    style: const TextStyle(
                        fontFamily: 'Cairo', fontSize: 14.5, fontWeight: FontWeight.w600)),
                Text(state,
                    textAlign: TextAlign.right,
                    style: TextStyle(
                      fontFamily: 'Cairo',
                      fontSize: 12,
                      color: neutral
                          ? CupertinoColors.secondaryLabel
                          : (ok ? const Color(0xFF1F9D55) : const Color(0xFFD9534F)),
                    )),
              ],
            ),
          ),
          CupertinoButton(
            padding: EdgeInsets.zero,
            minimumSize: Size.zero,
            onPressed: onTap,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
              decoration: BoxDecoration(
                color: const Color(0xFF4F46E5).withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(actionLabel,
                  style: const TextStyle(
                      fontFamily: 'Cairo',
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: Color(0xFF4F46E5))),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Padding(
        padding: EdgeInsets.all(16),
        child: Center(child: CupertinoActivityIndicator()),
      );
    }

    final allowed = _allowed ?? true;
    final exact = _exact ?? true;

    return Column(
      children: [
        _row(
          icon: CupertinoIcons.bell_fill,
          color: const Color(0xFFD9534F),
          title: 'إشعارات فكرة',
          state: allowed ? 'مسموحة' : 'مقفولة - مفيش أي تنبيه هيوصلك',
          ok: allowed,
          actionLabel: allowed ? 'الإعدادات' : 'اسمح',
          onTap: () => _open(allowed
              ? () => PlatformSettings.openNotificationSettings(_packageId)
              : _enable),
        ),
        _row(
          icon: CupertinoIcons.time_solid,
          color: const Color(0xFF007AFF),
          title: 'المنبهات الدقيقة',
          state: exact ? 'مسموحة' : 'مقفولة - التنبيه ممكن يتأخر',
          ok: exact,
          actionLabel: exact ? 'الإعدادات' : 'اسمح',
          onTap: () => _open(exact
              ? () => PlatformSettings.openNotificationSettings(_packageId)
              : () => PlatformSettings.openExactAlarmSettings(_packageId)),
        ),
        _row(
          icon: CupertinoIcons.battery_25,
          color: const Color(0xFF34C759),
          title: 'البطارية',
          state: 'اسمح لها تشتغل في الخلفية',
          ok: true,
          neutral: true,
          actionLabel: 'اسمح',
          onTap: () => _open(() => PlatformSettings.requestBatteryExemption(_packageId)),
        ),
        Container(
          height: 1,
          margin: const EdgeInsets.symmetric(horizontal: 14),
          color: const Color(0xFFEDEDF0),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(14, 10, 14, 6),
          child: Align(
            alignment: Alignment.centerRight,
            child: Text(
              _pending == 0
                  ? 'مفيش تنبيهات متسجلة دلوقتي'
                  : 'في $_pending تنبيه متسجل عند النظام',
              textAlign: TextAlign.right,
              style: const TextStyle(
                  fontFamily: 'Cairo',
                  fontSize: 12,
                  color: CupertinoColors.secondaryLabel),
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(14, 0, 14, 12),
          child: CupertinoButton(
            padding: EdgeInsets.zero,
            minimumSize: Size.zero,
            onPressed: _testing ? null : _test,
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(vertical: 9),
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: const Color(0xFF4F46E5).withValues(alpha: 0.10),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Text(
                _testing ? 'بيتسجل...' : 'جرّب إشعار بعد دقيقة',
                style: const TextStyle(
                    fontFamily: 'Cairo',
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFF4F46E5)),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
