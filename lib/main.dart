import 'core/services/device_timezone.dart';
import 'features/notifications/background_rearm.dart';
import 'core/content/stage_vocabulary.dart';
import 'features/daily_brief/services/daily_brief_service.dart';
import 'features/daily_brief/widgets/daily_brief_card.dart';
import 'features/muslim/providers/muslim_provider.dart';
import 'features/muslim/widgets/location_confirm.dart';
import 'features/muslim/services/adhan_service.dart';
import 'features/muslim/views/adhan_playing_screen.dart';
import 'dart:async';
import 'dart:convert';
import 'package:flutter/cupertino.dart';
import 'package:flutter/foundation.dart' show kIsWeb, defaultTargetPlatform;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'features/ai_companion/screens/usage_access_screen.dart';
import 'package:go_router/go_router.dart';
import 'package:home_widget/home_widget.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'core/theme/app_theme.dart';
import 'core/utils/time_format.dart';
import 'core/utils/platform_settings.dart';
import 'features/notifications/screens/notification_diagnostics_screen.dart';
import 'features/kids/kids_screen.dart';
import 'features/vault/vault_screen.dart';
import 'features/vault/vault_entry_screen.dart';
import 'features/notifications/screens/notification_permissions_screen.dart';
import 'features/auth/presentation/app_lock_gate.dart';
import 'features/auth/presentation/startup_gate_view.dart';
import 'models/fekra_models.dart';
import 'features/wallet/services/bank_notification_service.dart';
import 'features/wallet/widgets/bank_tx_confirm_sheet.dart';
import 'features/auth/presentation/phone_activation_screen.dart';
import 'features/auth/services/phone_activation.dart';
import 'features/auth/services/profile_restore.dart';
import 'features/profile/services/profile_media_service.dart';
import 'widgets/splash_intro.dart';
import 'core/services/startup_probe.dart';
import 'features/floating_avatar/floating_avatar_service.dart';
import 'features/floating_avatar/overlay_app.dart';
import 'database/app_database.dart';

import 'features/ai_router/services/smart_reminder_service.dart';
import 'features/notifications/notification_permissions.dart';
import 'features/widget/home_widget_service.dart';
import 'features/ai_router/widgets/voice_text_capture_sheet.dart';
import 'features/auth/presentation/auth_screen.dart';
import 'features/auth/presentation/onboarding_screen.dart';
import 'features/auth/presentation/quick_setup_wizard.dart';
import 'features/ai_companion/screens/voice_companion_screen.dart';
import 'features/voice_call/services/voice_call_reminder_service.dart';
import 'providers/fekra_provider.dart';
import 'screens/dashboard.dart';
import 'features/ideas/ideas_page.dart';
import 'screens/calendar.dart';
import 'screens/wallet.dart';
import 'screens/people_ledger.dart';
import 'screens/person_ledger_screen.dart';
import 'screens/goal_planner.dart';
import 'screens/settings.dart';
import 'features/tools/tools_screen.dart';
import 'features/azkar/azkar_screen.dart';
import 'features/dated/dated_models.dart';
import 'features/dated/dated_screen.dart';
import 'features/screen_time/screen_time_screen.dart';
import 'features/daily_money/screens/daily_money_screen.dart';
import 'features/medications/screens/dose_alarm_screen.dart';
import 'features/muslim/views/quran_wird_screen.dart';
import 'screens/support_faq_screen.dart';
import 'screens/profile.dart';
import 'screens/student_hub.dart';
import 'features/subscription/paywall_screen.dart';
import 'features/admin/admin_console_screen.dart';
import 'features/legal/privacy_policy_screen.dart';
import 'features/skills/models/skill_roadmap_models.dart';
import 'features/skills/screens/skills_list_screen.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'features/skills/screens/skill_roadmap_detail_screen.dart';

/// Entry point of the floating-avatar overlay engine (looked up by name).
@pragma('vm:entry-point')
void overlayMain() => runFloatingOverlay();

void main() async {
  // القياس بيبدأ قبل أي حاجة، وأول فريم بيتسجل بعد runApp.
  StartupProbe.start();
  WidgetsFlutterBinding.ensureInitialized();

  try {
    await initializeDateFormatting('ar', null);
  } catch (e) {
    debugPrint('DateFormatting init warning: $e');
  }

  try {
    await Supabase.initialize(
      url: 'https://sewwvdpvpmhigswidyla.supabase.co',
      anonKey: 'sb_publishable_-vu2I635fIfrGSPzQqzsxw_kJ4EDXDv',
    );
  } catch (e) {
    debugPrint('Supabase init warning: $e');
  }

  try {
    await SmartReminderService.initialize();
    // لو التطبيق فيه تنبيهات والصلاحيات ناقصة، بنطلبها من النظام مرة واحدة
    // عند الفتح. مفيش أي شاشة من عندنا.
    unawaited(NotificationPermissions.ensure(isNewReminder: false));
    // تسليح مستمر في الخلفية: من غير كده التنبيهات بتقف لو التطبيق مقفل
    // أكتر من أسبوع. التسجيل آمن إنه يتنادى كل تشغيل (keep).
    unawaited(registerBackgroundRearm());
  } catch (e) {
    debugPrint('SmartReminderService init warning: $e');
  }

  try {
    await VoiceCallReminderService.initialize();
  } catch (e) {
    debugPrint('VoiceCallReminderService init warning: $e');
  }

  runApp(const ProviderScope(child: FekraApp()));
  WidgetsBinding.instance.addPostFrameCallback((_) => StartupProbe.firstFrame());
}

final GlobalKey<NavigatorState> rootNavigatorKey = GlobalKey<NavigatorState>();

class AuthGate extends ConsumerStatefulWidget {
  const AuthGate({Key? key}) : super(key: key);

  @override
  ConsumerState<AuthGate> createState() => _AuthGateState();
}

class _AuthGateState extends ConsumerState<AuthGate> {
  var _isDisposed = false;

  /// البوابة: بنعرض تحميل لحد ما نسخة الحساب توصل، ولو فشلت بنعرض "جرب تاني".
  StartupPhase _phase = StartupPhase.loading;
  bool _retrying = false;

  @override
  void initState() {
    super.initState();
    _startRouting();
  }

  @override
  void dispose() {
    _isDisposed = true;
    super.dispose();
  }

  void _startRouting() {
    Future.microtask(() async {
      await Future.delayed(const Duration(milliseconds: 500));
      if (_isDisposed || !mounted) return;
      _checkRouting();
    });
  }

  Future<void> _checkRouting() async {
    if (_isDisposed || !mounted) return;
    if (_phase != StartupPhase.loading) {
      setState(() => _phase = StartupPhase.loading);
    }
    try {
      final prefs = await SharedPreferences.getInstance();
      final hasCompletedOnboarding = prefs.getBool('hasCompletedOnboarding') ??
          prefs.getBool('fekra_has_completed_onboarding') ??
          false;
      final hasCompletedProfileSetup =
          prefs.getBool('hasCompletedProfileSetup') ?? false;
      final hasLocalAuthSession = prefs.getBool('hasLocalAuthSession') ?? false;
      Session? session;
      try {
        session = Supabase.instance.client.auth.currentSession;
      } catch (_) {}
      var setUpAlready = hasCompletedProfileSetup;
      var onboardedAlready = hasCompletedOnboarding;
      if (session != null && !hasCompletedProfileSetup) {
        // Signed in but local flags missing (reinstall / cleared data): trust the cloud profile.
        setUpAlready = await ProfileRestore.alreadySetUp();
        if (setUpAlready) onboardedAlready = true;
      }

      if (_isDisposed || !mounted) return;
      if (!onboardedAlready) {
        context.go('/onboarding');
        return;
      }
      if (session == null && !hasLocalAuthSession) {
        context.go('/auth');
        return;
      }

      // بوابة الدخول: مفيش شاشة تطبيق قبل ما نسخة الحساب توصل. أي شاشة بتتفتح
      // قبل كده بتعرض بيانات ناقصة، والعميل يفتكر إن حسابه ضاع.
      if (session != null) {
        // الكاش على الجهاز هو المسار الأساسي: لو الحساب ده نزل على الجهاز قبل
        // كده، التطبيق بيفتح فورًا من الكاش والمزامنة بتشتغل ورا الشاشات.
        // البوابة بتستنى بس أول مرة: حساب لسه ما نزلش على الجهاز ده خالص.
        final cached =
            prefs.getBool('fekra_cache_ready_${session.user.id}') ?? false;
        if (cached) {
          unawaited(ref.read(fekraProvider.notifier).syncFromCloud());
        } else {
          var ok = false;
          try {
            // حساب جديد على الجهاز ده: بنفضّي بيانات أي حساب قديم الأول.
            await ref
                .read(fekraProvider.notifier)
                .switchAccountIfNeeded(session.user.id);
            // مهلة: السبينر ما يفضلش يلف للأبد.
            ok = await ref
                .read(fekraProvider.notifier)
                .syncFromCloud()
                .timeout(const Duration(seconds: 30));
          } catch (e) {
            debugPrint('AuthGate first sync warning: $e');
            ok = false;
          }
          if (_isDisposed || !mounted) return;
          if (!ok) {
            setState(() {
              _phase = StartupPhase.failed;
              _retrying = false;
            });
            return;
          }
        }
      }

      if (_isDisposed || !mounted) return;
      if (PhoneActivation.needed(session)) {
        context.go('/activate-phone');
      } else if (!setUpAlready) {
        context.go('/quick-setup');
      } else {
        context.go('/dashboard');
      }
    } catch (e) {
      debugPrint('AuthGate routing warning: $e');
      if (!_isDisposed && mounted) context.go('/onboarding');
    }
  }

  Future<void> _retry() async {
    if (_retrying) return;
    setState(() => _retrying = true);
    await _checkRouting();
    if (!_isDisposed && mounted) setState(() => _retrying = false);
  }

  @override
  Widget build(BuildContext context) {
    return StartupGateView(
      phase: _phase,
      retrying: _retrying,
      onRetry: _retry,
    );
  }
}

final _router = GoRouter(
  navigatorKey: rootNavigatorKey,
  initialLocation: '/',
  routes: [
    GoRoute(
      path: '/',
      pageBuilder: (context, state) => const CupertinoPage(child: AuthGate()),
    ),
    GoRoute(
      path: '/onboarding',
      pageBuilder: (context, state) =>
          const CupertinoPage(child: OnboardingScreen()),
    ),
    GoRoute(
      path: '/auth',
      pageBuilder: (context, state) => const CupertinoPage(child: AuthScreen()),
    ),
    GoRoute(
      path: '/activate-phone',
      pageBuilder: (context, state) =>
          const CupertinoPage(child: PhoneActivationScreen()),
    ),
    GoRoute(
      path: '/quick-setup',
      pageBuilder: (context, state) =>
          const CupertinoPage(child: QuickSetupWizardScreen()),
    ),
    GoRoute(
      path: '/login',
      pageBuilder: (context, state) => const CupertinoPage(child: AuthScreen()),
    ),
    GoRoute(
      path: '/ideas',
      pageBuilder: (context, state) => const CupertinoPage(child: IdeasPage()),
    ),
    GoRoute(
      path: '/dashboard',
      pageBuilder: (context, state) =>
          const CupertinoPage(child: DashboardScreen()),
    ),
    GoRoute(
      path: '/usage-access',
      pageBuilder: (context, state) =>
          const CupertinoPage(child: UsageAccessScreen()),
    ),
    GoRoute(
      path: '/companion',
      pageBuilder: (context, state) =>
          const CupertinoPage(child: VoiceCompanionScreen()),
    ),
    GoRoute(
      path: '/calendar',
      pageBuilder: (context, state) =>
          const CupertinoPage(child: CalendarScreen()),
    ),
    GoRoute(
      path: '/wallet',
      pageBuilder: (context, state) =>
          const CupertinoPage(child: WalletScreen()),
    ),
    GoRoute(
      path: '/people',
      pageBuilder: (context, state) =>
          const CupertinoPage(child: PeopleLedgerScreen()),
    ),
    GoRoute(
      path: '/person',
      pageBuilder: (context, state) {
        final personId = (state.extra as String?) ?? '';
        return CupertinoPage(child: PersonLedgerScreen(personId: personId));
      },
    ),
    GoRoute(
      path: '/goals',
      pageBuilder: (context, state) =>
          const CupertinoPage(child: GoalPlannerScreen()),
    ),
    GoRoute(
      path: '/student-hub',
      pageBuilder: (context, state) =>
          const CupertinoPage(child: StudentHubScreen()),
    ),
    GoRoute(
      path: '/vault',
      pageBuilder: (context, state) =>
          const CupertinoPage(child: VaultScreen()),
    ),
    GoRoute(
      path: '/vault/entry/:id',
      pageBuilder: (context, state) => CupertinoPage(
          child: VaultEntryScreen(entryId: state.pathParameters['id'] ?? '')),
    ),
    GoRoute(
      path: '/kids',
      pageBuilder: (context, state) => const CupertinoPage(child: KidsScreen()),
    ),
    GoRoute(
      path: '/tools',
      pageBuilder: (context, state) =>
          const CupertinoPage(child: ToolsScreen()),
    ),
    GoRoute(
      path: '/settings',
      pageBuilder: (context, state) =>
          const CupertinoPage(child: SettingsScreen()),
    ),
    GoRoute(
      path: '/notif-diagnostics',
      pageBuilder: (context, state) =>
          const CupertinoPage(child: NotificationDiagnosticsScreen()),
    ),
    GoRoute(
      path: '/profile',
      pageBuilder: (context, state) =>
          const CupertinoPage(child: ProfileScreen()),
    ),
    GoRoute(
      path: '/support',
      pageBuilder: (context, state) =>
          const CupertinoPage(child: SupportFaqScreen()),
    ),
    GoRoute(
      path: '/privacy',
      pageBuilder: (context, state) =>
          const CupertinoPage(child: PrivacyPolicyScreen()),
    ),
    GoRoute(
      path: '/paywall',
      pageBuilder: (context, state) =>
          const CupertinoPage(child: PaywallScreen()),
    ),
    GoRoute(
      path: '/admin',
      pageBuilder: (context, state) =>
          const CupertinoPage(child: AdminConsoleScreen()),
    ),
    GoRoute(
      path: '/skills',
      pageBuilder: (context, state) =>
          const CupertinoPage(child: SkillsListScreen()),
    ),
    GoRoute(
      path: '/skills/detail',
      pageBuilder: (context, state) {
        final roadmap = state.extra as SkillRoadmapItem;
        return CupertinoPage(child: SkillRoadmapDetailScreen(roadmap: roadmap));
      },
    ),
  ],
);

class FekraApp extends ConsumerStatefulWidget {
  const FekraApp({Key? key}) : super(key: key);

  @override
  ConsumerState<FekraApp> createState() => _FekraAppState();
}

class _FekraAppState extends ConsumerState<FekraApp>
    with WidgetsBindingObserver {
  /// متابعة النت: أول ما يرجع، بنرفع اللي اتسجل أوفلاين.
  StreamSubscription<List<ConnectivityResult>>? _netSub;
  Timer? _overlayTimer;
  StreamSubscription<BankNotification>? _bankSub;

  /// ضغط على ويدجت الشاشة الرئيسية.
  StreamSubscription<Uri?>? _widgetTapSub;

  /// اسم الصلاة لما الأذان يفتح التطبيق من الإشعار الكامل.
  String? _adhanName;

  /// بنقول للمستخدم مرة واحدة في كل تشغيل إن التنبيهات مقفولة.
  bool _blockedPromptShown = false;

  /// آخر حالة عرفناها لإذن المنبهات الدقيقة، عشان نعرف إمتى المستخدم سمح.
  static const String _exactAlarmKnownKey = 'notif_exact_known_v1';
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    unawaited(_armDailyBrief());
    _overlayTimer = Timer(const Duration(seconds: 2), () {
      FloatingAvatarService.restoreIfEnabled();
      _handleOverlayRequest();
    });
    _netSub = Connectivity().onConnectivityChanged.listen((results) {
      final online = results.any((r) => r != ConnectivityResult.none);
      if (!online) return;
      // النت رجع: مفيش أي حاجة تتساب على الجهاز لوحدها.
      unawaited(ref.read(fekraProvider.notifier).syncFromCloud());
    });
    SmartReminderService.onNotificationPayload
        .addListener(_handleNotificationPayload);
    SmartReminderService.blockedNotice.addListener(_onNotificationsBlocked);
    unawaited(_checkAdhanLaunch());
    unawaited(_checkWidgetLaunch());
    Future.microtask(() {
      if (!mounted) return;
      final db = ref.read(appDatabaseProvider);
      ref.read(fekraProvider.notifier).hydrateFromLocalAndDb(db).then((_) {
        // Re-arm every upcoming reminder, so events from an earlier install
        // (or whose alarm the system dropped) ring again.
        SmartReminderService.rescheduleUpcomingEvents(db,
            wallStartById: _wallStarts());
        // لو التنبيهات مقفولة من إعدادات الموبايل، المستخدم لازم يعرف بدل ما
        // يفضل مستني تنبيه مش هييجي.
        unawaited(SmartReminderService.checkCanNotify(where: 'بداية التطبيق'));
        unawaited(_maybeAskNotificationPermissions());
        ref.read(fekraProvider.notifier).syncFromCloud().then((_) {
          // نفس السبب: نجهّز رابط صورة البروفايل بعد ما الحساب يوصل.
          try {
            final uid = Supabase.instance.client.auth.currentUser?.id;
            if (uid != null) {
              unawaited(ProfileMediaService.prefetchAvatar(
                ref.read(fekraProvider).profile.avatarUrl,
                userId: uid,
              ));
            }
          } catch (_) {}
        });
        _askLocationOnce();
      });
      _initBankListener();
    });
  }

  /// Bank/wallet notifications -> parsed locally -> suggestion notification.
  /// Only runs when the user enabled the reader and picked banks.
  Future<void> _initBankListener() async {
    if (kIsWeb) return;
    final s = ref.read(fekraProvider).settings;
    if (!s.smsAutoSync) return;
    await BankNotificationService.syncWatchedPackages(s.allowedBanks);
    _bankSub ??= BankNotificationService.stream().listen(_onBankNotification);
    final queued = await BankNotificationService.drainQueue();
    for (final n in queued) {
      _onBankNotification(n);
    }
  }

  void _onBankNotification(BankNotification n) {
    final parsed = BankNotificationService.parse('${n.title}\n${n.body}');
    if (parsed == null) return;
    final bank = BankNotificationService.bankNameFor(n.pkg);
    SmartReminderService.showInstant(
      title: parsed.isExpense
          ? 'عملية خصم جديدة من $bank'
          : 'عملية إيداع جديدة في $bank',
      body:
          '${parsed.amount.toStringAsFixed(0)} ج.م${parsed.counterparty.isNotEmpty ? ' • ${parsed.counterparty}' : ''} - اضغط لإضافتها للمحفظة',
      payload: 'bank_tx:${jsonEncode({
            'amount': parsed.amount,
            'isExpense': parsed.isExpense,
            'counterparty': parsed.counterparty,
            'app': bank,
          })}',
    );
  }

  Map<String, DateTime> _wallStarts() =>
      {for (final e in ref.read(fekraProvider).events) e.id: e.startTime};

  /// The phone may have changed time zone while the app was in the background.
  /// Appointments are wall-clock times, so they keep their local time; the
  /// alarms and prayer times are armed again for the new zone.
  Future<void> _checkTimezone() async {
    final changed = await DeviceTimezone.sync();
    if (!changed || !mounted) return;
    final db = ref.read(appDatabaseProvider);
    await SmartReminderService.rescheduleUpcomingEvents(db,
        wallStartById: _wallStarts());
    ref.read(fekraProvider.notifier).resyncReminders();
    ref.read(fekraProvider.notifier).syncMealPlan();
    await ref.read(muslimSettingsProvider.notifier).onTimezoneChanged();
  }

  bool _askedLocation = false;

  /// Muslim mode is on but nobody confirmed where the user is: ask once per
  /// launch, so prayer times are not silently the Cairo default.
  Future<void> _askLocationOnce() async {
    if (_askedLocation) return;
    await Future.delayed(const Duration(seconds: 4));
    if (!mounted || _askedLocation) return;
    final m = ref.read(muslimSettingsProvider);
    if (!m.isEnabled || m.locationConfirmed) return;
    final ctx = rootNavigatorKey.currentContext;
    if (ctx == null || !ctx.mounted) return;
    _askedLocation = true;
    await showLocationConfirm(ctx, ref.read(muslimSettingsProvider.notifier));
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      unawaited(_checkAdhanLaunch());
      unawaited(_checkTimezone());
      unawaited(_checkExactAlarmGrant());
      unawaited(_armDailyBrief());
      unawaited(HomeWidgetService.update(ref.read(fekraProvider)));
      _handleOverlayRequest();
    } else if (state == AppLifecycleState.paused) {
      FloatingAvatarService.syncContext(ref.read(fekraProvider));
    }
  }

  /// الموجز بيتعاد ضبطه كل مرة التطبيق يفتح، عشان الإشعار اليومي ميضيعش لو
  /// النظام شال الجدولة أو المستخدم غيّر الوقت.
  Future<void> _armDailyBrief() async {
    try {
      final s = ref.read(fekraProvider);
      final brief = DailyBrief.build(
        state: s,
        now: DateTime.now(),
        muslimSettings: ref.read(muslimSettingsProvider),
        stage: educationStageFrom(s.profile.educationStage),
      );
      final minuteOfDay = s.settings.dailyBriefMinuteOfDay.clamp(0, 1439);
      await DailyBriefScheduler.apply(
        enabled: s.settings.dailyBriefEnabled,
        hour: minuteOfDay ~/ 60,
        minute: minuteOfDay % 60,
        preview: brief.notificationPreview,
      );
    } catch (e) {
      debugPrint('Daily brief arm failed: $e');
    }
  }

  /// ويدجت الشاشة الرئيسية فتح التطبيق (أو اتضغط والتطبيق شغال).
  /// الضغط على الويدجت بيفتح الموجز، وزرار "+ مصروف" بيفتح الإضافة السريعة.
  Future<void> _checkWidgetLaunch() async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return;
    try {
      final uri = await HomeWidget.initiallyLaunchedFromHomeWidget();
      if (uri != null) _openFromWidget(uri);
      _widgetTapSub ??= HomeWidget.widgetClicked.listen((u) {
        if (u != null) _openFromWidget(u);
      });
    } catch (e) {
      debugPrint('widget launch failed: $e');
    }
  }

  /// لو التطبيق لسه بيفتح، الشيت بيستنى الـ navigator يبقى جاهز.
  void _openFromWidget(Uri uri, {int attempt = 0}) {
    final target =
        uri.host.isNotEmpty ? uri.host : uri.path.replaceAll('/', '');
    final navContext = rootNavigatorKey.currentContext;
    if (navContext == null) {
      if (attempt < 4) {
        Future.delayed(
          const Duration(milliseconds: 400),
          () => _openFromWidget(uri, attempt: attempt + 1),
        );
      }
      return;
    }
    if (target == 'quick_add') {
      VoiceTextCaptureSheet.show(navContext);
    } else {
      // أي هدف تاني (أو مفيش هدف) بيفتح الموجز.
      DailyBriefSheet.show(navContext, ref);
    }
  }

  /// الأذان فتح التطبيق: نعرض شاشة الأذان فوق كل حاجة.
  Future<void> _checkAdhanLaunch() async {
    final name = await AdhanAudioService.consumeLaunch();
    if (name == null || !mounted) return;
    setState(() => _adhanName = name);
  }

  /// The floating avatar asked to continue in the full app.
  Future<void> _handleOverlayRequest() async {
    if (!FloatingAvatarService.supported) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.reload();
      if (prefs.getBool(FloatingAvatarKeys.openCompanion) == true) {
        await prefs.remove(FloatingAvatarKeys.openCompanion);
        rootNavigatorKey.currentContext?.go('/companion');
      }
    } catch (e) {
      debugPrint('Overlay request skipped: $e');
    }
  }

  @override
  void dispose() {
    _netSub?.cancel();
    _overlayTimer?.cancel();
    _bankSub?.cancel();
    _widgetTapSub?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    SmartReminderService.onNotificationPayload
        .removeListener(_handleNotificationPayload);
    SmartReminderService.blockedNotice.removeListener(_onNotificationsBlocked);
    super.dispose();
  }

  /// أول تشغيل: بنسأل عن أذونات التنبيهات مرة واحدة، بعد ما التطبيق يستقر
  /// والمستخدم يبقى داخل. اللي يرفض بيكمّل، والسبب بيبان في التشخيص.
  Future<void> _maybeAskNotificationPermissions() async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return;
    try {
      if (Supabase.instance.client.auth.currentUser == null) return;
      if (await NotificationPermissionsScreen.alreadyAsked()) return;
      await Future.delayed(const Duration(seconds: 4));
      if (!mounted) return;
      final navigator = rootNavigatorKey.currentState;
      if (navigator == null) return;
      await navigator.push(
        CupertinoPageRoute<bool>(
          fullscreenDialog: true,
          builder: (_) => const NotificationPermissionsScreen(),
        ),
      );
    } catch (e) {
      debugPrint('permission flow skipped: $e');
    }
  }

  /// إذن المنبهات الدقيقة اتفتح؟ المستخدم بيرجع من الإعدادات، فبنعيد تسليح كل
  /// حاجة على طول بدل ما نستنى فتحة تانية للتطبيق.
  Future<void> _checkExactAlarmGrant() async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return;
    try {
      final allowed = await SmartReminderService.exactAlarmsAllowed();
      final prefs = await SharedPreferences.getInstance();
      final wasAllowed = prefs.getBool(_exactAlarmKnownKey);
      await prefs.setBool(_exactAlarmKnownKey, allowed);
      if (!allowed || wasAllowed != false) return;
      debugPrint('Exact alarm permission granted; re-arming every alert');
      final db = ref.read(appDatabaseProvider);
      await SmartReminderService.rescheduleUpcomingEvents(db,
          wallStartById: _wallStarts());
      ref.read(fekraProvider.notifier).resyncReminders();
      ref.read(fekraProvider.notifier).syncMealPlan();
      await ref
          .read(muslimSettingsProvider.notifier)
          .reschedulePrayerNotifications();
      unawaited(_armDailyBrief());
    } catch (e) {
      debugPrint('exact alarm re-arm failed: $e');
    }
  }

  /// التنبيهات مقفولة من إعدادات الموبايل: بنقول للمستخدم مرة واحدة في كل
  /// تشغيل، ونوديه للإعدادات على طول بدل ما التطبيق يفضل ساكت.
  Future<void> _onNotificationsBlocked() async {
    final reason = SmartReminderService.blockedNotice.value;
    if (reason == null || _blockedPromptShown) return;
    _blockedPromptShown = true;
    final ctx = rootNavigatorKey.currentContext;
    if (ctx == null) return;
    await showCupertinoDialog<void>(
      context: ctx,
      builder: (dialogContext) => CupertinoAlertDialog(
        title: const Text('التنبيهات مقفولة',
            style: TextStyle(fontFamily: 'Cairo')),
        content: Text(
          '$reason.\n\nمن غيرها مش هيوصلك أي تنبيه ولا أذان والتطبيق مقفول.',
          textAlign: TextAlign.right,
          style: const TextStyle(fontFamily: 'Cairo', height: 1.5),
        ),
        actions: [
          CupertinoDialogAction(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('بعدين', style: TextStyle(fontFamily: 'Cairo')),
          ),
          CupertinoDialogAction(
            isDefaultAction: true,
            onPressed: () {
              Navigator.pop(dialogContext);
              PlatformSettings.openNotificationSettings('com.fekra.app');
            },
            child: const Text('افتح الإعدادات',
                style: TextStyle(fontFamily: 'Cairo')),
          ),
        ],
      ),
    );
  }

  void _handleNotificationPayload() {
    final payload = SmartReminderService.onNotificationPayload.value;
    if (payload != null && payload.startsWith('bank_tx:')) {
      final navContext = rootNavigatorKey.currentContext;
      if (navContext != null) {
        try {
          final m = jsonDecode(payload.substring('bank_tx:'.length))
              as Map<String, dynamic>;
          BankTxConfirmSheet.show(
            navContext,
            ParsedBankTransaction(
              amount: (m['amount'] as num).toDouble(),
              isExpense: m['isExpense'] as bool? ?? true,
              counterparty: m['counterparty'] as String? ?? '',
              rawText: '',
            ),
            sourceApp: m['app'] as String? ?? '',
          );
        } catch (e) {
          debugPrint('bank_tx payload parse failed: $e');
        }
      }
    } else if (payload == 'salary_confirm') {
      final s = ref.read(fekraProvider);
      ref.read(fekraProvider.notifier).addTransaction(
            type: TransactionType.income,
            amount: s.profile.monthlySalary,
            category: 'مرتب',
            description: 'مرتب الشهر',
          );
      final navContext = rootNavigatorKey.currentContext;
      if (navContext != null) {
        ScaffoldMessenger.of(navContext).showSnackBar(
          const SnackBar(content: Text('اتسجل مرتب الشهر في المحفظة ✅')),
        );
        navContext.go('/wallet');
      }
    } else if (payload == 'sub_radar') {
      rootNavigatorKey.currentContext?.go('/wallet');
    } else if (payload != null && payload.startsWith('gap_suggest:')) {
      _acceptGapSuggestion(payload.substring('gap_suggest:'.length));
    } else if (payload == 'daily_brief') {
      final navContext = rootNavigatorKey.currentContext;
      if (navContext != null) {
        DailyBriefSheet.show(navContext, ref);
      }
    } else if (payload != null && payload.startsWith('med_alarm:')) {
      final parts = payload.split(':');
      final planId = parts.length > 1 ? parts[1] : '';
      final time = parts.length > 2 ? parts[2] : '';
      final navContext = rootNavigatorKey.currentContext;
      if (navContext != null && planId.isNotEmpty) {
        Navigator.of(navContext).push(
          MaterialPageRoute(
            builder: (_) => DoseAlarmScreen(planId: planId, time: time),
            fullscreenDialog: true,
          ),
        );
      }
    } else if (payload == 'open_dated') {
      final navContext = rootNavigatorKey.currentContext;
      if (navContext != null) {
        Navigator.of(navContext).push(
          MaterialPageRoute(builder: (_) => const DatedScreen(kind: DatedKind.bill)),
        );
      }
    } else if (payload == 'open_screen_time') {
      final navContext = rootNavigatorKey.currentContext;
      if (navContext != null) {
        Navigator.of(navContext).push(
          MaterialPageRoute(builder: (_) => const ScreenTimeScreen()),
        );
      }
    } else if (payload == 'open_azkar') {
      final navContext = rootNavigatorKey.currentContext;
      if (navContext != null) {
        Navigator.of(navContext).push(
          MaterialPageRoute(builder: (_) => const AzkarScreen()),
        );
      }
    } else if (payload == 'open_daily_money') {
      final navContext = rootNavigatorKey.currentContext;
      if (navContext != null) {
        Navigator.of(navContext).push(
          MaterialPageRoute(builder: (_) => const DailyMoneyScreen()),
        );
      }
    } else if (payload == 'open_quran_wird') {
      final navContext = rootNavigatorKey.currentContext;
      if (navContext != null) {
        Navigator.of(navContext).push(
          MaterialPageRoute(builder: (_) => const QuranWirdScreen()),
        );
      }
    } else if (payload == 'open_voice_quick_add') {
      final navContext = rootNavigatorKey.currentContext;
      if (navContext != null) {
        VoiceTextCaptureSheet.show(navContext);
      }
    } else if (payload != null && payload.startsWith('prayer_time:')) {
      final navContext = rootNavigatorKey.currentContext;
      if (navContext != null) {
        navContext.go('/calendar');
      }
    } else if (payload != null && payload.startsWith('voice_call_trigger:')) {
      final parts = payload.split(':');
      final eventId = parts.length > 1 ? parts[1] : '';
      final title = parts.length > 2 ? parts[2] : 'موعد فكرة';
      final place = parts.length > 3 ? parts[3] : '';
      final category = parts.length > 4 ? parts[4] : 'general';
      VoiceCallReminderService.triggerIncomingCall(
        id: eventId,
        title: title,
        instructorOrPlace: place,
        category: category,
      );
    }
  }

  /// The evening suggestion was tapped: put the session in that stretch, but
  /// only while it is still free. The agenda may have changed since the alert
  /// was scheduled, and a session dropped on top of a booking is worse than
  /// no session at all.
  void _acceptGapSuggestion(String json) {
    final navContext = rootNavigatorKey.currentContext;
    DateTime? start;
    DateTime? end;
    var title = 'جلسة تطوير مهارة';
    try {
      final m = jsonDecode(json) as Map<String, dynamic>;
      start = DateTime.tryParse(m['s'] as String? ?? '');
      end = DateTime.tryParse(m['e'] as String? ?? '');
      final asked = (m['t'] as String? ?? '').trim();
      if (asked.isNotEmpty) title = asked;
    } catch (e) {
      debugPrint('gap_suggest payload parse failed: $e');
    }

    void say(String message) {
      if (navContext == null || !navContext.mounted) return;
      ScaffoldMessenger.of(navContext)
          .showSnackBar(SnackBar(content: Text(message)));
      navContext.go('/calendar');
    }

    if (start == null ||
        end == null ||
        !end.isAfter(start) ||
        !start.isAfter(DateTime.now())) {
      say('الفراغ ده عدّى. هجيبلك فراغ جديد بكرة بالليل');
      return;
    }
    final state = ref.read(fekraProvider);
    if (!state.isSlotFree(start, end)) {
      say('الفراغ ده اتغيّر، مش هضيف جلسة فوق ميعاد. شوف الأجندة');
      return;
    }
    ref.read(fekraProvider.notifier).addEvent(
          title: title,
          type: EventType.skill,
          startTime: start,
          endTime: end,
          scheduleReminders: true,
        );
    say('ضفنا: $title من ${fmtTime12(start)} لـ ${fmtTime12(end)} ✅');
  }

  @override
  Widget build(BuildContext context) {
    final modeStr =
        ref.watch(fekraProvider.select((s) => s.settings.themeMode));
    final themeMode = modeStr == 'dark'
        ? ThemeMode.dark
        : modeStr == 'system'
            ? ThemeMode.system
            : ThemeMode.light;

    return MaterialApp.router(
      debugShowCheckedModeBanner: false,
      title: 'فكرة (Fekra) – iOS Life & Finance OS',
      themeMode: themeMode,
      theme: AppTheme.lightTheme,
      darkTheme: AppTheme.darkTheme,
      builder: (context, child) {
        final isDark = Theme.of(context).brightness == Brightness.dark;
        return AnnotatedRegion<SystemUiOverlayStyle>(
          value: SystemUiOverlayStyle(
            statusBarColor: Colors.transparent,
            statusBarIconBrightness:
                isDark ? Brightness.light : Brightness.dark,
            statusBarBrightness: isDark ? Brightness.dark : Brightness.light,
            systemNavigationBarColor: Colors.transparent,
            systemNavigationBarIconBrightness:
                isDark ? Brightness.light : Brightness.dark,
          ),
          child: Directionality(
            textDirection: TextDirection.rtl,
            child: Stack(
              fit: StackFit.expand,
              children: [
                AppLockGate(child: child ?? const SizedBox.shrink()),
                if (!SplashIntro.shown)
                  SplashIntro(
                      onDone: () => setState(() => SplashIntro.shown = true)),
                if (_adhanName != null)
                  AdhanPlayingScreen(
                    prayerName: _adhanName!,
                    now: DateTime.now(),
                    onStop: () async {
                      await AdhanAudioService.stop();
                      if (mounted) setState(() => _adhanName = null);
                    },
                  ),
              ],
            ),
          ),
        );
      },
      routerConfig: _router,
    );
  }
}
