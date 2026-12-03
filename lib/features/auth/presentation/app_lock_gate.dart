import 'package:android_intent_plus/android_intent.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../providers/fekra_provider.dart';
import '../services/app_lock_service.dart';

/// Full-screen gate shown over the app when App Lock is enabled and the
/// session is locked: on cold start, and again when the app returns from the
/// background after [AppLockService.backgroundTimeout].
class AppLockGate extends ConsumerStatefulWidget {
  const AppLockGate({Key? key, required this.child}) : super(key: key);

  final Widget child;

  @override
  ConsumerState<AppLockGate> createState() => _AppLockGateState();
}

class _AppLockGateState extends ConsumerState<AppLockGate>
    with WidgetsBindingObserver {
  bool _locked = false;
  bool _authenticating = false;
  bool _deviceCanLock = true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _evaluate(coldStart: true);
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.hidden) {
      AppLockService.markBackgrounded();
    } else if (state == AppLifecycleState.resumed) {
      _evaluate();
    }
  }

  Future<void> _evaluate({bool coldStart = false}) async {
    final enabled = ref.read(fekraProvider).settings.appLockEnabled;
    if (!mounted || !enabled) return;
    if (coldStart) {
      _deviceCanLock = await AppLockService.deviceCanLock();
      if (!mounted) return;
    }
    if (AppLockService.needsUnlock(enabled: enabled)) {
      setState(() => _locked = true);
      if (_deviceCanLock) _authenticate();
    }
  }

  Future<void> _authenticate() async {
    if (_authenticating) return;
    _authenticating = true;
    final ok = await AppLockService.unlock();
    _authenticating = false;
    if (!mounted) return;
    setState(() => _locked = !ok);
  }

  Future<void> _openDeviceSecuritySettings() async {
    if (kIsWeb) return;
    try {
      await const AndroidIntent(
        action: 'android.settings.SECURITY_SETTINGS',
      ).launch();
    } catch (e) {
      debugPrint('Open security settings failed: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    final enabled = ref.watch(
      fekraProvider.select((s) => s.settings.appLockEnabled),
    );
    ref.listen(fekraProvider.select((s) => s.settings.appLockEnabled),
        (prev, next) {
      if (next == true && prev == false) {
        _deviceCanLock = true;
        _evaluate(coldStart: true);
      }
    });
    final showLock = enabled && _locked;

    return Stack(
      fit: StackFit.expand,
      children: [
        widget.child,
        if (showLock) _buildLockScreen(context),
      ],
    );
  }

  Widget _buildLockScreen(BuildContext context) {
    final theme = Theme.of(context);
    return Positioned.fill(
      child: Material(
        color: theme.scaffoldBackgroundColor,
        child: SafeArea(
          child: Center(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 32),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Container(
                    width: 80,
                    height: 80,
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        colors: [Color(0xFF007AFF), Color(0xFF5856D6)],
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      ),
                      borderRadius: BorderRadius.circular(24),
                    ),
                    child: const Icon(
                      CupertinoIcons.lock_fill,
                      color: Colors.white,
                      size: 38,
                    ),
                  ),
                  const SizedBox(height: 24),
                  Text(
                    'فكرة مقفلة',
                    style: TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.w800,
                      color: theme.colorScheme.onSurface,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    _deviceCanLock
                        ? 'افتحها ببصمة الهاتف أو رمز قفل الشاشة'
                        : 'مفيش قفل شاشة مفعّل على الهاتف. فكرة مش هتقدر تتقفل لحد ما تفعّل قفل شاشة (بصمة أو رمز) من إعدادات الهاتف.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 14,
                      height: 1.5,
                      color: theme.colorScheme.onSurface.withValues(alpha: 0.6),
                    ),
                  ),
                  const SizedBox(height: 28),
                  if (_deviceCanLock)
                    SizedBox(
                      width: double.infinity,
                      child: CupertinoButton(
                        color: const Color(0xFF007AFF),
                        borderRadius: BorderRadius.circular(14),
                        onPressed: _authenticate,
                        child: const Text(
                          'افتح التطبيق',
                          style: TextStyle(
                            fontWeight: FontWeight.w700,
                            color: Colors.white,
                          ),
                        ),
                      ),
                    )
                  else ...[
                    SizedBox(
                      width: double.infinity,
                      child: CupertinoButton(
                        color: const Color(0xFF007AFF),
                        borderRadius: BorderRadius.circular(14),
                        onPressed: _openDeviceSecuritySettings,
                        child: const Text(
                          'فتح إعدادات الهاتف',
                          style: TextStyle(
                            fontWeight: FontWeight.w700,
                            color: Colors.white,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextButton(
                      onPressed: () {
                        ref.read(fekraProvider.notifier).updateSettings(
                              ref
                                  .read(fekraProvider)
                                  .settings
                                  .copyWith(appLockEnabled: false),
                            );
                        setState(() => _locked = false);
                      },
                      child: const Text('إيقاف قفل التطبيق'),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
