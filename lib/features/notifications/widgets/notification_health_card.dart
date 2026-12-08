import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/utils/platform_settings.dart';
import '../../ai_router/services/smart_reminder_service.dart';
import '../screens/notification_diagnostics_screen.dart';

/// Live state of the three things that decide whether a reminder can reach the
/// phone while the app is closed, plus a real one-minute background test.
class NotificationHealthCard extends StatefulWidget {
  const NotificationHealthCard({Key? key}) : super(key: key);

  @override
  State<NotificationHealthCard> createState() => _NotificationHealthCardState();
}

class _NotificationHealthCardState extends State<NotificationHealthCard>
    with WidgetsBindingObserver {
  static const String _batteryAskedKey = 'notif_battery_asked';
  bool _enabling = false;
  static const String _packageId = 'com.fekra.app';

  bool? _allowed;
  bool? _exact;
  bool _loading = true;
  bool _testing = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _load();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _load();
  }

  Future<void> _load() async {
    final allowed = await SmartReminderService.notificationsAllowed();
    final exact = await SmartReminderService.exactAlarmsAllowed();
    if (!mounted) return;
    setState(() {
      _allowed = allowed;
      _exact = exact;
      _loading = false;
    });
  }

  /// Asks for whatever is missing, in order: notifications, exact alarms,
  /// then the battery exemption (once, its state cannot be read back).
  Future<void> _enable() async {
    if (_enabling) return;
    setState(() => _enabling = true);
    try {
      if (_allowed == false) {
        await SmartReminderService.requestAlertPermissions();
        await _load();
      }
      if (_allowed == true && _exact == false) {
        await PlatformSettings.openExactAlarmSettings(_packageId);
        return; // state is re-read when the app resumes
      }
      if (_allowed == true && _exact == true) {
        final prefs = await SharedPreferences.getInstance();
        if (!(prefs.getBool(_batteryAskedKey) ?? false)) {
          await prefs.setBool(_batteryAskedKey, true);
          await PlatformSettings.requestBatteryExemption(_packageId);
        }
      }
    } finally {
      if (mounted) setState(() => _enabling = false);
      await _load();
    }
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

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Padding(
        padding: EdgeInsets.all(16),
        child: Center(child: CupertinoActivityIndicator()),
      );
    }
    final working = (_allowed ?? true) && (_exact ?? true);
    final color = working ? const Color(0xFF1F9D55) : const Color(0xFFD9534F);
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
      child: Column(
        children: [
          Row(
            children: [
              Icon(
                working ? CupertinoIcons.checkmark_circle_fill : CupertinoIcons.exclamationmark_circle_fill,
                color: color,
                size: 24,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  working ? 'التنبيهات شغالة' : 'التنبيهات مقفولة',
                  style: TextStyle(
                      fontFamily: 'Cairo', fontSize: 15, fontWeight: FontWeight.w700, color: color),
                ),
              ),
            ],
          ),
          if (!working) ...[
            const SizedBox(height: 10),
            SizedBox(
              width: double.infinity,
              child: CupertinoButton(
                color: const Color(0xFF4F46E5),
                borderRadius: BorderRadius.circular(12),
                padding: const EdgeInsets.symmetric(vertical: 12),
                onPressed: _enabling ? null : _enable,
                child: const Text('خلّي التنبيهات تشتغل',
                    style: TextStyle(
                        fontFamily: 'Cairo', fontWeight: FontWeight.w700, color: Colors.white)),
              ),
            ),
          ] else
            Align(
              alignment: Alignment.centerRight,
              child: CupertinoButton(
                padding: const EdgeInsets.only(top: 6),
                minimumSize: Size.zero,
                onPressed: _testing ? null : _test,
                child: Text(
                  _testing ? 'بيتسجل...' : 'جرّب إشعار بعد دقيقة',
                  style: const TextStyle(
                      fontFamily: 'Cairo', fontSize: 12, color: CupertinoColors.systemGrey),
                ),
              ),
            ),
          Align(
            alignment: Alignment.centerRight,
            child: CupertinoButton(
              padding: const EdgeInsets.only(top: 2),
              minimumSize: Size.zero,
              onPressed: () => Navigator.of(context).push(
                CupertinoPageRoute(
                  builder: (_) => const NotificationDiagnosticsScreen(),
                ),
              ),
              child: const Text(
                'شوف الحالة بالتفصيل',
                style: TextStyle(
                    fontFamily: 'Cairo', fontSize: 12, color: Color(0xFF4F46E5)),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
