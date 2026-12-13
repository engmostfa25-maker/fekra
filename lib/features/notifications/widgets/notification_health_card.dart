import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/utils/platform_settings.dart';
import '../../ai_router/services/smart_reminder_service.dart';
import '../../muslim/services/adhan_service.dart';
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
  bool _askingBattery = false;
  static const String _packageId = 'com.fekra.app';

  bool? _allowed;
  bool? _exact;

  /// هل النظام مستثني التطبيق من تحسين البطارية. بيتقري من النظام مباشرة،
  /// مش متخمّن. null = مش أندرويد أو مقدرناش نقرا.
  bool? _batteryIgnored;

  /// طلبنا الاستثناء مرة واحدة قبل كده. لو رفضه مش بنعيد الطلب.
  bool _batteryAsked = false;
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
    bool? batteryIgnored;
    var batteryAsked = false;
    try {
      final health = await AdhanAudioService.diagnose();
      batteryIgnored = health?.batteryIgnored;
      final prefs = await SharedPreferences.getInstance();
      batteryAsked = prefs.getBool(_batteryAskedKey) ?? false;
    } catch (_) {}
    if (!mounted) return;
    setState(() {
      _allowed = allowed;
      _exact = exact;
      _batteryIgnored = batteryIgnored;
      _batteryAsked = batteryAsked;
      _loading = false;
    });
  }

  /// طلب استثناء البطارية من الكارت نفسه، مرة واحدة بس. لو رفضه المستخدم
  /// مبنطلبش تاني، والصف بيختفي.
  Future<void> _askBattery() async {
    if (_askingBattery) return;
    setState(() => _askingBattery = true);
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_batteryAskedKey, true);
      await PlatformSettings.requestBatteryExemption(_packageId);
    } finally {
      if (mounted) {
        setState(() {
          _askingBattery = false;
          _batteryAsked = true;
        });
      }
    }
  }

  /// Asks for whatever is missing, in order: notifications, then exact alarms.
  /// استثناء البطارية له صفّه لوحده تحت، مش جوّه الزرار ده.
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
          if (_batteryIgnored == false && !_batteryAsked) ...[
            const SizedBox(height: 12),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: const Color(0xFFFFF7E6),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: const Color(0xFFF0D9A8)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'استثناء البطارية',
                    style: TextStyle(
                        fontFamily: 'Cairo',
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: Color(0xFF8A5A00)),
                  ),
                  const SizedBox(height: 4),
                  const Text(
                    'من غير الاستثناء ده التنبيهات ممكن متضربش على شاومي وأوبو وهواوي، لأن النظام بيقفل التطبيق وهو مقفول.',
                    textAlign: TextAlign.right,
                    style: TextStyle(fontFamily: 'Cairo', fontSize: 12.5, height: 1.5),
                  ),
                  const SizedBox(height: 8),
                  SizedBox(
                    width: double.infinity,
                    child: CupertinoButton(
                      color: const Color(0xFF4F46E5),
                      borderRadius: BorderRadius.circular(12),
                      padding: const EdgeInsets.symmetric(vertical: 10),
                      onPressed: _askingBattery ? null : _askBattery,
                      child: const Text(
                        'افتح إعداد الاستثناء',
                        style: TextStyle(
                            fontFamily: 'Cairo',
                            fontWeight: FontWeight.w700,
                            color: Colors.white),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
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
