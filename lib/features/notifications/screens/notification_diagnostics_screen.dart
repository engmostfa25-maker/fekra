import 'package:flutter/cupertino.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../../../core/utils/platform_settings.dart';
import '../../ai_router/services/smart_reminder_service.dart';
import '../services/notification_diagnostics.dart';
import '../services/notification_ledger.dart';

/// شاشة "تشخيص التنبيهات".
///
/// بتقرا حالة الموبايل الحقيقية: إذن التنبيهات، المنبهات الدقيقة، البطارية،
/// القنوات وصوتها، وكام تنبيه متظبط فعلاً وأقرب واحد إمتى. الغرض إن أي حد
/// يفتحها على موبايل بيشتكي ويشوف السبب في شاشة واحدة، بدل تخمين.
class NotificationDiagnosticsScreen extends StatefulWidget {
  const NotificationDiagnosticsScreen({Key? key}) : super(key: key);

  @override
  State<NotificationDiagnosticsScreen> createState() =>
      _NotificationDiagnosticsScreenState();
}

class _NotificationDiagnosticsScreenState
    extends State<NotificationDiagnosticsScreen> with WidgetsBindingObserver {
  static const String _packageId = 'com.fekra.app';

  NotificationDiagnostics? _data;
  List<LedgerEntry> _history = const <LedgerEntry>[];
  Set<int> _pending = <int>{};
  bool _loading = true;
  bool _busy = false;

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
    if (mounted) setState(() => _loading = true);
    NotificationDiagnostics? data;
    try {
      data = await NotificationDiagnostics.collect();
    } catch (e) {
      debugPrint('notification diagnostics failed: $e');
      data = null;
    }
    List<LedgerEntry> history = const <LedgerEntry>[];
    Set<int> pending = <int>{};
    try {
      history = await NotificationLedger.history();
      pending = await NotificationDiagnostics.pendingIds();
    } catch (e) {
      debugPrint('notification ledger read failed: $e');
    }
    if (!mounted) return;
    setState(() {
      _data = data;
      _history = history;
      _pending = pending;
      _loading = false;
    });
  }

  /// بيطلب اللي ناقص بالترتيب: إذن التنبيهات، بعدين المنبهات الدقيقة، وبعدين
  /// استثناء البطارية. كل خطوة بتفتح شاشة النظام بتاعتها لو محتاجة.
  Future<void> _fixEverything() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final data = _data;
      if (data == null) return;
      if (!data.notificationsEnabled || !data.permissionGranted) {
        await SmartReminderService.requestAlertPermissions();
        await _load();
        return;
      }
      if (!data.exactAlarmsAllowed) {
        await PlatformSettings.openExactAlarmSettings(_packageId);
        return;
      }
      if (!data.batteryIgnored) {
        await PlatformSettings.requestBatteryExemption(_packageId);
        return;
      }
      // كل حاجة مظبوطة: بنعيد تسليح التنبيهات الجاية.
      await SmartReminderService.scheduleTestAlert(after: const Duration(minutes: 1));
    } finally {
      if (mounted) setState(() => _busy = false);
      await _load();
    }
  }

  Future<void> _testAlert() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await SmartReminderService.scheduleTestAlert(after: const Duration(minutes: 1));
      await _load();
      if (!mounted) return;
      await showCupertinoDialog<void>(
        context: context,
        builder: (c) => CupertinoAlertDialog(
          title: const Text('اتظبط تنبيه بعد دقيقة',
              style: TextStyle(fontFamily: 'Cairo')),
          content: const Text(
            'اقفل التطبيق خالص من الريسنت واستنى دقيقة. لو التنبيه وصلك، يبقى التنبيهات شغالة والتطبيق مقفول. لو موصلش، ارجع للشاشة دي وشوف آخر خطأ.',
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
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  String _after(DateTime? at) {
    if (at == null) return 'مفيش';
    final diff = at.difference(DateTime.now());
    if (diff.isNegative) return 'فات';
    if (diff.inMinutes < 60) return 'بعد ${diff.inMinutes} دقيقة';
    if (diff.inHours < 24) {
      final minutes = diff.inMinutes - diff.inHours * 60;
      return 'بعد ${diff.inHours} ساعة${minutes > 0 ? ' و$minutes دقيقة' : ''}';
    }
    return 'بعد ${diff.inDays} يوم';
  }

  String _clock(DateTime? at) {
    if (at == null) return '';
    final h = at.hour % 12 == 0 ? 12 : at.hour % 12;
    final m = at.minute.toString().padLeft(2, '0');
    return '$h:$m ${at.hour < 12 ? 'ص' : 'م'}';
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final data = _data;
    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      appBar: AppBar(
        title: const Text('تشخيص التنبيهات',
            style: TextStyle(fontFamily: 'Cairo', fontWeight: FontWeight.w700)),
        centerTitle: true,
      ),
      body: _loading && data == null
          ? const Center(child: CupertinoActivityIndicator(radius: 12))
          : data == null
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Text(
                      'مقدرتش أقرا حالة التنبيهات. اقفل الشاشة وافتحها تاني.',
                      textAlign: TextAlign.center,
                      style: const TextStyle(fontFamily: 'Cairo', fontSize: 13),
                    ),
                  ),
                )
              : RefreshIndicator(
              onRefresh: _load,
              child: ListView(
                padding: const EdgeInsets.fromLTRB(14, 12, 14, 28),
                children: [
                  _summaryCard(theme, data),
                  const SizedBox(height: 12),
                  _reasonsCard(theme, data),
                  const SizedBox(height: 12),
                  _armedCard(theme, data),
                  const SizedBox(height: 12),
                  _ledgerCard(theme, data),
                  const SizedBox(height: 12),
                  _adhanCard(theme, data),
                  const SizedBox(height: 12),
                  _errorCard(theme, data),
                  const SizedBox(height: 12),
                  _deviceCard(theme, data),
                  const SizedBox(height: 18),
                  SizedBox(
                    width: double.infinity,
                    child: CupertinoButton(
                      color: const Color(0xFF4F46E5),
                      borderRadius: BorderRadius.circular(12),
                      padding: const EdgeInsets.symmetric(vertical: 13),
                      onPressed: _busy ? null : _fixEverything,
                      child: const Text('صلّح اللي ناقص',
                          style: TextStyle(
                              fontFamily: 'Cairo',
                              fontWeight: FontWeight.w700,
                              color: Colors.white)),
                    ),
                  ),
                  const SizedBox(height: 8),
                  SizedBox(
                    width: double.infinity,
                    child: CupertinoButton(
                      color: const Color(0xFFEFEFF4),
                      borderRadius: BorderRadius.circular(12),
                      padding: const EdgeInsets.symmetric(vertical: 13),
                      onPressed: _busy ? null : _testAlert,
                      child: Text('جرّب إشعار بعد دقيقة',
                          style: TextStyle(
                              fontFamily: 'Cairo',
                              fontWeight: FontWeight.w700,
                              color: theme.colorScheme.onSurface)),
                    ),
                  ),
                ],
              ),
            ),
    );
  }

  Widget _card(ThemeData theme, List<Widget> children) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0x22000000)),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: children),
    );
  }

  Widget _cardTitle(ThemeData theme, String text) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Text(text,
          style: TextStyle(
              fontFamily: 'Cairo',
              fontSize: 13,
              fontWeight: FontWeight.w700,
              color: theme.colorScheme.onSurfaceVariant)),
    );
  }

  Widget _row(
    ThemeData theme, {
    required bool ok,
    required String label,
    required String value,
    String? actionLabel,
    VoidCallback? onAction,
    /// "لسه مش موجودة" مش عطل، فالسطر بيتعرض رمادي هادي مش أحمر.
    bool neutral = false,
  }) {
    final Color color = neutral
        ? theme.colorScheme.onSurfaceVariant
        : (ok ? const Color(0xFF1F9D55) : const Color(0xFFD9534F));
    final IconData icon = neutral
        ? CupertinoIcons.clock
        : (ok
            ? CupertinoIcons.checkmark_circle_fill
            : CupertinoIcons.exclamationmark_circle_fill);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        children: [
          Icon(
            icon,
            color: color,
            size: 18,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label,
                    style: const TextStyle(
                        fontFamily: 'Cairo', fontSize: 13.5, fontWeight: FontWeight.w600)),
                if (value.isNotEmpty)
                  Text(value,
                      style: TextStyle(
                          fontFamily: 'Cairo',
                          fontSize: 11.5,
                          color: theme.colorScheme.onSurfaceVariant)),
              ],
            ),
          ),
          if (actionLabel != null && onAction != null)
            CupertinoButton(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
              minimumSize: Size.zero,
              onPressed: onAction,
              child: Text(actionLabel,
                  style: const TextStyle(
                      fontFamily: 'Cairo', fontSize: 12, color: Color(0xFF4F46E5))),
            ),
        ],
      ),
    );
  }

  Widget _summaryCard(ThemeData theme, NotificationDiagnostics data) {
    final blocker = data.blocker;
    final warnings = data.warnings;
    final ok = blocker == null && warnings.isEmpty;
    final color = ok
        ? const Color(0xFF1F9D55)
        : (blocker == null ? const Color(0xFFF0A020) : const Color(0xFFD9534F));
    final lines = data.problems;
    return _card(theme, [
      Row(
        children: [
          Icon(
            ok
                ? CupertinoIcons.checkmark_circle_fill
                : (blocker == null
                    ? CupertinoIcons.exclamationmark_triangle_fill
                    : CupertinoIcons.exclamationmark_circle_fill),
            color: color,
            size: 26,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              ok
                  ? 'التنبيهات شغالة'
                  : (blocker == null
                      ? 'التنبيهات شغالة بس فيها تحذير'
                      : 'فيه حاجة مانعة التنبيهات'),
              style: TextStyle(
                  fontFamily: 'Cairo',
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  color: color),
            ),
          ),
        ],
      ),
      if (lines.isNotEmpty) ...[
        const SizedBox(height: 8),
        for (final line in lines.take(3))
          Padding(
            padding: const EdgeInsets.only(bottom: 4),
            child: Text('• $line',
                style: const TextStyle(
                    fontFamily: 'Cairo', fontSize: 13, height: 1.5)),
          ),
      ],
      const SizedBox(height: 6),
      Text(
        'آخر قراءة ${_clock(data.checkedAt)}',
        style: TextStyle(
            fontFamily: 'Cairo',
            fontSize: 11,
            color: theme.colorScheme.onSurfaceVariant),
      ),
    ]);
  }

  Widget _reasonsCard(ThemeData theme, NotificationDiagnostics data) {
    return _card(theme, [
      _cardTitle(theme, 'الأسباب'),
      _row(
        theme,
        ok: data.notificationsEnabled && data.permissionGranted,
        label: 'إذن التنبيهات',
        value: data.notificationsEnabled
            ? (data.permissionGranted ? 'مسموح' : 'التطبيق مسموح بس الإذن مش ممنوح')
            : 'مقفول من إعدادات الموبايل',
        actionLabel: data.notificationsEnabled ? null : 'افتح',
        onAction: () => PlatformSettings.openNotificationSettings(_packageId),
      ),
      _row(
        theme,
        ok: data.exactAlarmsAllowed,
        label: 'المنبهات الدقيقة',
        value: data.exactAlarmsAllowed
            ? 'مسموحة، التنبيه بيجي في معاده'
            : 'مش مسموحة، التنبيه ممكن يتأخر',
        actionLabel: data.exactAlarmsAllowed ? null : 'اسمح',
        onAction: () => PlatformSettings.openExactAlarmSettings(_packageId),
      ),
      _row(
        theme,
        ok: data.batteryIgnored,
        label: 'البطارية',
        value: data.batteryIgnored
            ? 'التطبيق مستثنى من تحسين البطارية'
            : 'من غير الاستثناء ده التنبيهات ممكن متضربش على شاومي وأوبو وهواوي',
        actionLabel: data.batteryIgnored ? null : 'استثني',
        onAction: () => PlatformSettings.requestBatteryExemption(_packageId),
      ),
      if (data.powerSaveMode || data.deviceIdle)
        _row(
          theme,
          ok: false,
          label: 'الموبايل دلوقتي',
          value: data.deviceIdle
              ? 'الموبايل في وضع النوم (Doze)'
              : 'وضع توفير الطاقة شغال',
        ),
      if (!data.fullScreenAllowed)
        _row(
          theme,
          ok: false,
          label: 'شاشة الأذان الكاملة',
          value: 'النظام مش سامح للتطبيق يفتح شاشة كاملة فوق القفل',
          actionLabel: 'افتح',
          onAction: () => PlatformSettings.openNotificationSettings(_packageId),
        ),
      for (final channel in data.channels)
        _row(
          theme,
          ok: channel.ok,
          neutral: !channel.exists,
          label: channel.label,
          value: !channel.exists
              ? 'بتتعمل لوحدها أول تنبيه، مفيش حاجة تعملها'
              : channel.expectsSound && !channel.hasSound
                  ? '${channel.importanceLabel} • من غير صوت — الأذان مش هيتسمع'
                  : '${channel.importanceLabel}${channel.hasSound ? ' • فيها صوت' : ' • من غير صوت'}',
          actionLabel: channel.blocked ? 'افتح' : null,
          onAction: () => PlatformSettings.openNotificationSettings(_packageId),
        ),
    ]);
  }

  Widget _armedCard(ThemeData theme, NotificationDiagnostics data) {
    final ok = data.pendingCount > 0;
    return _card(theme, [
      _cardTitle(theme, 'التنبيهات المتظبطة'),
      _row(
        theme,
        ok: ok,
        label: 'في النظام',
        value: data.pendingCount > 0
            ? '${data.pendingCount} تنبيه متظبط'
            : 'مفيش ولا تنبيه متظبط',
      ),
      _row(
        theme,
        ok: data.ledgerCount == data.pendingCount || data.ledgerCount == 0,
        label: 'في دفتر فكرة',
        value: '${data.ledgerCount} تنبيه',
      ),
      _row(
        theme,
        ok: data.nextAlertAt != null,
        label: 'أقرب تنبيه',
        value: data.nextAlertAt == null
            ? 'مفيش تنبيه جاي'
            : '${_after(data.nextAlertAt)} (${_clock(data.nextAlertAt)})'
                '${data.nextAlertTitle != null && data.nextAlertTitle!.isNotEmpty ? ' • ${data.nextAlertTitle}' : ''}',
      ),
      if (data.pendingCount == 0 && data.ledgerCount > 0) ...[
        const SizedBox(height: 6),
        const Text(
          'دفتر فكرة شايف تنبيهات متظبطة، والنظام مش شايفها. ده معناه إن النظام شال المنبهات: افتح التطبيق تاني، ولو اتكرر استثني التطبيق من البطارية.',
          style: TextStyle(fontFamily: 'Cairo', fontSize: 11.5, height: 1.5),
        ),
      ],
    ]);
  }

  /// كل تنبيه عدّى معاده: اتنفّذ ولا لسه في الطابور. أندرويد مش بيبعت
  /// إشعار للتطبيق لما ينفّذ، فده أدق دليل عندنا من غير تخمين.
  Widget _ledgerCard(ThemeData theme, NotificationDiagnostics data) {
    final now = DateTime.now();
    final rows = <Widget>[];
    final recent = _history.take(8).toList();
    if (recent.isEmpty) {
      rows.add(_row(
        theme,
        ok: true,
        neutral: true,
        label: 'مفيش تنبيه عدّى معاده لسه',
        value: 'أول ما تنبيه يعدّي، هيتسجل هنا بنتيجته',
      ));
    }
    for (final entry in recent) {
      final outcome = alertOutcome(
        at: entry.at,
        stillPending: _pending.contains(entry.id),
        now: now,
      );
      final title = entry.title.isEmpty ? 'تنبيه' : entry.title;
      final when = '${_clock(entry.at)} ${entry.at.day}/${entry.at.month}';
      if (outcome == AlertOutcome.stuck) {
        final reason = data.lastError?.message ?? data.blockedReason;
        rows.add(_row(
          theme,
          ok: false,
          label: '$title • $when',
          value: reason == null || reason.isEmpty
              ? 'عدّى معاده ولسه في طابور النظام'
              : 'عدّى معاده ولسه في طابور النظام • آخر سبب متسجل: $reason',
        ));
      } else if (outcome == AlertOutcome.fired) {
        rows.add(_row(
          theme,
          ok: true,
          label: '$title • $when',
          value: 'خرج من طابور النظام بعد معاده',
        ));
      } else {
        rows.add(_row(
          theme,
          ok: true,
          neutral: true,
          label: '$title • $when',
          value: 'لسه في الطابور، معاده مجاش',
        ));
      }
    }
    return _card(theme, [
      _cardTitle(theme, 'اللي عدّى من التنبيهات'),
      ...rows,
      const SizedBox(height: 6),
      Text(
        'أندرويد مش بيقول للتطبيق إن التنبيه ضرب. اللي بنقدر نقراه بدقة: التنبيه لسه شايله النظام في طابوره، ولا خرج منه بعد معاده.',
        style: TextStyle(
            fontFamily: 'Cairo',
            fontSize: 11.5,
            height: 1.5,
            color: theme.colorScheme.onSurfaceVariant),
      ),
    ]);
  }

  Widget _adhanCard(ThemeData theme, NotificationDiagnostics data) {
    return _card(theme, [
      _cardTitle(theme, 'الأذان'),
      _row(
        theme,
        ok: data.adhanArmed > 0,
        label: 'منبهات متظبطة',
        value: '${data.adhanArmed} منبه من ${data.adhanPending} ميعاد متسجل',
      ),
      _row(
        theme,
        ok: data.adhanNextAt != null,
        label: 'أقرب أذان',
        value: data.adhanNextAt == null
            ? 'مفيش أذان متظبط'
            : '${_after(data.adhanNextAt)} (${_clock(data.adhanNextAt)})',
      ),
      _row(
        theme,
        ok: data.adhanLastNotifiedAt != null,
        label: 'آخر أذان اتنشر فعلاً',
        value: data.adhanLastNotifiedAt == null
            ? 'مفيش تنبيه أذان اتنشر لحد دلوقتي'
            : '${adhanNotifiedLabel(data.adhanLastNotifiedAt, data.adhanLastNotifiedName)} (${_after(data.adhanLastNotifiedAt)})',
      ),
      if (adhanPlaybackLabel(data.adhanLastPlayMode) != null)
        _row(
          theme,
          ok: data.adhanLastPlayMode == 'service',
          label: 'طريقة تشغيل الصوت',
          value: adhanPlaybackLabel(data.adhanLastPlayMode)!,
        ),
      if (data.adhanLastError != null && data.adhanLastError!.isNotEmpty)
        _row(
          theme,
          ok: false,
          label: 'آخر مشكلة في الأذان',
          value: data.adhanLastError!,
        ),
    ]);
  }

  Widget _errorCard(ThemeData theme, NotificationDiagnostics data) {
    final error = data.lastError;
    return _card(theme, [
      _cardTitle(theme, 'آخر خطأ في الجدولة'),
      if (error == null)
        const Text('مفيش أخطاء مسجلة',
            style: TextStyle(fontFamily: 'Cairo', fontSize: 13))
      else ...[
        Text(error.message,
            style: const TextStyle(fontFamily: 'Cairo', fontSize: 12.5, height: 1.5)),
        const SizedBox(height: 4),
        Text(
          '${error.where} • ${_clock(error.at)} ${error.at.day}/${error.at.month}',
          style: TextStyle(
              fontFamily: 'Cairo',
              fontSize: 11,
              color: theme.colorScheme.onSurfaceVariant),
        ),
      ],
      if (data.blockedReason != null && data.blockedReason!.isNotEmpty) ...[
        const SizedBox(height: 6),
        Text('آخر سبب متسجل: ${data.blockedReason}',
            style: TextStyle(
                fontFamily: 'Cairo',
                fontSize: 11.5,
                color: theme.colorScheme.onSurfaceVariant)),
      ],
    ]);
  }

  Widget _deviceCard(ThemeData theme, NotificationDiagnostics data) {
    return _card(theme, [
      _cardTitle(theme, 'الجهاز'),
      Text(
        '${data.device}\n'
        'أندرويد ${data.sdkInt} • التطبيق بيستهدف ${data.targetSdk}\n'
        'المنطقة الزمنية: ${data.timezone}',
        style: TextStyle(
            fontFamily: 'Cairo',
            fontSize: 11.5,
            height: 1.6,
            color: theme.colorScheme.onSurfaceVariant),
      ),
    ]);
  }
}
