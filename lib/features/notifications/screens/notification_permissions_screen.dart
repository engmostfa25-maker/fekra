import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/utils/platform_settings.dart';
import '../../ai_router/services/smart_reminder_service.dart';
import '../services/notification_diagnostics.dart';

/// أول تشغيل: بنسأل عن التلات أذونات اللي التنبيهات بتقف عليها، واحد ورا
/// التاني، وكل واحد بسطر واحد يقول ليه فكرة محتاجاه.
///
/// اللي يرفض بيكمّل عادي: التطبيق شغال، والتنبيهات بتبقى غير دقيقة أو مقفولة،
/// وده بيبان في شاشة التشخيص بدل ما يبقى حاجة ميتة من غير ما حد يعرف.
class NotificationPermissionsScreen extends StatefulWidget {
  const NotificationPermissionsScreen({Key? key}) : super(key: key);

  /// بيتحفظ بعد أول مرة، عشان مسألوش كل مرة يفتح التطبيق.
  static const String doneKey = 'notif_permission_flow_done_v1';

  static Future<bool> alreadyAsked() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return prefs.getBool(doneKey) ?? false;
    } catch (_) {
      return true;
    }
  }

  static Future<void> markAsked() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(doneKey, true);
    } catch (_) {}
  }

  @override
  State<NotificationPermissionsScreen> createState() =>
      _NotificationPermissionsScreenState();
}

class _NotificationPermissionsScreenState
    extends State<NotificationPermissionsScreen>
    with WidgetsBindingObserver {
  static const String _packageId = 'com.fekra.app';

  int _step = 0;
  bool _busy = false;
  NotificationDiagnostics? _state;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _refresh();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _refresh(advance: true);
  }

  Future<void> _refresh({bool advance = false}) async {
    NotificationDiagnostics? next;
    try {
      next = await NotificationDiagnostics.collect();
    } catch (e) {
      debugPrint('permission flow refresh failed: $e');
    }
    if (!mounted) return;
    setState(() => _state = next);
    if (advance && next != null) _advanceIfSatisfied(next);
  }

  /// لو الخطوة اللي واقفين عليها اتظبطت، بنكمّل لوحدنا من غير ما يدوس تاني.
  void _advanceIfSatisfied(NotificationDiagnostics d) {
    if (_step == 0 && d.notificationsEnabled) {
      setState(() => _step = 1);
    } else if (_step == 1 && d.exactAlarmsAllowed) {
      setState(() => _step = 2);
    }
  }

  Future<void> _act() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      switch (_step) {
        case 0:
          await SmartReminderService.requestNotificationsOnly();
          await _refresh(advance: true);
          break;
        case 1:
          await PlatformSettings.openExactAlarmSettings(_packageId);
          break;
        case 2:
          await PlatformSettings.requestBatteryExemption(_packageId);
          break;
        default:
          break;
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _next() async {
    if (_step >= 2) {
      await _finish();
      return;
    }
    setState(() => _step = _step + 1);
  }

  Future<void> _finish() async {
    await NotificationPermissionsScreen.markAsked();
    if (!mounted) return;
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final d = _state;
    final title = switch (_step) {
      0 => 'التنبيهات',
      1 => 'المنبهات الدقيقة',
      2 => 'البطارية',
      _ => 'خلصنا',
    };
    final why = switch (_step) {
      0 => 'من غير الإذن ده مفيش أي تنبيه هيوصلك، ولا الأذان، والتطبيق مقفول.',
      1 => 'عشان التنبيه يجي في معاده بالدقيقة، مش متأخر دقايق أو ساعات.',
      2 => 'عشان النظام ميقفلش فكرة في الخلفية ويوقف تنبيهاتك من غير ما تعرف.',
      _ => 'تقدر ترجع لأي واحدة منهم من الإعدادات ← الإشعارات والتنبيهات.',
    };
    final done = _step >= 3;
    final stateLine = switch (_step) {
      0 => d == null
          ? ''
          : (d.notificationsEnabled ? 'مسموح' : 'مقفول لحد الآن'),
      1 => d == null ? '' : (d.exactAlarmsAllowed ? 'مسموح' : 'مش مسموح لحد الآن'),
      2 => d == null ? '' : (d.batteryIgnored ? 'التطبيق مستثنى' : 'مقيّد لحد الآن'),
      _ => '',
    };

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      appBar: AppBar(
        title: Text(title,
            style: const TextStyle(
                fontFamily: 'Cairo', fontWeight: FontWeight.w700)),
        centerTitle: true,
        leading: IconButton(
          icon: const Icon(Icons.close),
          onPressed: _finish,
        ),
      ),
      body: Padding(
        padding: const EdgeInsets.fromLTRB(18, 18, 18, 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (!done)
              Text('${_step + 1} من 3',
                  style: TextStyle(
                      fontFamily: 'Cairo',
                      fontSize: 12,
                      color: theme.colorScheme.onSurfaceVariant)),
            const SizedBox(height: 10),
            Text(why,
                style: const TextStyle(
                    fontFamily: 'Cairo', fontSize: 15, height: 1.6)),
            if (stateLine.isNotEmpty) ...[
              const SizedBox(height: 8),
              Text(stateLine,
                  style: TextStyle(
                      fontFamily: 'Cairo',
                      fontSize: 12.5,
                      color: theme.colorScheme.onSurfaceVariant)),
            ],
            const Spacer(),
            if (!done)
              CupertinoButton(
                color: const Color(0xFF4F46E5),
                borderRadius: BorderRadius.circular(12),
                padding: const EdgeInsets.symmetric(vertical: 14),
                onPressed: _busy ? null : _act,
                child: Text(
                  switch (_step) {
                    0 => 'اسمح بالتنبيهات',
                    1 => 'افتح إعدادات المنبهات',
                    _ => 'استثني التطبيق من البطارية',
                  },
                  style: const TextStyle(
                      fontFamily: 'Cairo',
                      fontWeight: FontWeight.w700,
                      color: Colors.white),
                ),
              ),
            const SizedBox(height: 8),
            CupertinoButton(
              padding: const EdgeInsets.symmetric(vertical: 10),
              onPressed: _busy ? null : (_step >= 2 ? _finish : _next),
              child: Text(
                done
                    ? 'تمام'
                    : (_step == 2 ? 'كمّل من غير الاستثناء' : 'كمّل من غير الإذن'),
                style: TextStyle(
                    fontFamily: 'Cairo',
                    fontSize: 13,
                    color: theme.colorScheme.onSurfaceVariant),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
