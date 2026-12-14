import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:go_router/go_router.dart';
import 'package:home_widget/home_widget.dart';
import '../core/content/stage_vocabulary.dart';
import '../features/daily_brief/services/daily_brief_service.dart';
import '../features/muslim/models/quran_wird_model.dart';
import '../features/muslim/providers/muslim_provider.dart';
import '../features/meals/meal_times_sheet.dart';
import '../providers/fekra_provider.dart';
import '../features/muslim/widgets/muslim_settings_card.dart';
import '../features/azkar/azkar_screen.dart';
import '../features/health/health_models.dart';
import '../features/health/water_weight_screen.dart';
import '../features/screen_time/screen_time_screen.dart';
import '../features/cycle/cycle_screen.dart';
import '../features/dated/dated_models.dart';
import '../features/dated/dated_screen.dart';
import '../features/fasting/fasting_screen.dart';
import '../features/prices/prices_screen.dart';
import '../features/shared_list/shared_list_screen.dart';
import '../features/daily_money/screens/daily_money_screen.dart';
import '../features/study_planner/study_today_screen.dart';
import '../features/medications/screens/medications_screen.dart';
import '../features/muslim/views/quran_wird_screen.dart';
import '../features/voice_call/services/voice_call_reminder_service.dart';
import '../features/ai_router/services/smart_reminder_service.dart';
import '../features/account/account_deletion.dart';
import '../features/account/account_pause.dart';
import '../features/floating_avatar/floating_avatar_service.dart';
import 'package:flutter/foundation.dart' show kIsWeb, debugPrint;
import '../features/auth/services/app_lock_service.dart';
import '../features/wallet/services/bank_notification_service.dart';
import '../core/services/data_export.dart';
import '../core/utils/platform_settings.dart';
import '../core/utils/time_format.dart';
import '../widgets/time_picker_12h.dart';
import '../features/wallet/widgets/bank_tx_confirm_sheet.dart';
import '../features/support/report_issue_sheet.dart';
import '../features/support/support_contact.dart';

/// رقم البيلد اللي بيظهر في الإعدادات، عشان المستخدم يعرف هو على أي نسخة.
const String kAppVersion = '0.1.1';
const String kBuildLabel = '2026-12-10.31';

/// سطر واحد تحت "باقة Pro مفعّلة": بتنتهي امتى، وهل بتتجدد.
String _proRenewalLine(String? expiresIso) {
  if (expiresIso == null || expiresIso.isEmpty) {
    return 'مفيش تاريخ انتهاء مسجل عندنا. التجديد بيتظبط من المتجر لو اشتركت منه.';
  }
  final d = DateTime.tryParse(expiresIso)?.toLocal();
  if (d == null) {
    return 'مفيش تاريخ انتهاء مقروء. التجديد بيتظبط من المتجر لو اشتركت منه.';
  }
  const months = [
    'يناير',
    'فبراير',
    'مارس',
    'أبريل',
    'مايو',
    'يونيو',
    'يوليو',
    'أغسطس',
    'سبتمبر',
    'أكتوبر',
    'نوفمبر',
    'ديسمبر'
  ];
  final date = '${d.day} ${months[d.month - 1]} ${d.year}';
  if (d.isAfter(DateTime.now())) {
    return 'شغالة لحد $date. مفيش تجديد تلقائي مسجل عندنا؛ لو دفعت من جوجل بلاي بيتجدد من هناك.';
  }
  return 'انتهت في $date. جدّدها من شاشة الاشتراك.';
}

class SettingsScreen extends ConsumerStatefulWidget {
  const SettingsScreen({Key? key}) : super(key: key);

  @override
  ConsumerState<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends ConsumerState<SettingsScreen> {
  int _versionTapCount = 0;
  DateTime? _lastTapTime;

  void _handleVersionTap(BuildContext context) {
    final now = DateTime.now();
    if (_lastTapTime == null ||
        now.difference(_lastTapTime!) > const Duration(seconds: 3)) {
      _versionTapCount = 1;
    } else {
      _versionTapCount++;
    }
    _lastTapTime = now;

    if (_versionTapCount >= 7) {
      _versionTapCount = 0;
      _openHiddenTools(context);
    }
  }

  /// باب المالك: السيرفر هو اللي بيقول مين مالك (admin_users)، ومفيش أي PIN في
  /// التطبيق. اللي مش مالك مش بيشوف حاجة خالص — مفيش شيت ومفيش رسالة.
  Future<void> _openHiddenTools(BuildContext context) async {
    var isOwner = false;
    try {
      final res = await Supabase.instance.client.rpc('admin_is_admin');
      isOwner = res == true;
    } catch (_) {
      isOwner = false;
    }
    if (!isOwner || !context.mounted) return;
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (ctx) => HiddenToolsSheet(
        onNotificationDiagnostics: () {
          Navigator.pop(ctx);
          context.push('/notif-diagnostics');
        },
        onReaderDiagnostics: () {
          Navigator.pop(ctx);
          _smsDiagnosticsDialog(context, ref);
        },
        onOwnerPanel: () {
          Navigator.pop(ctx);
          context.push('/admin');
        },
      ),
    );
  }

  /// حالة ربط الهاتف. لو Supabase مش متهيّأ (معاينة أو اختبار) بنقول غير مربوط
  /// بدل ما الشاشة تقع.
  bool _phoneLinked() {
    try {
      return (Supabase.instance.client.auth.currentUser?.phone ?? '').isNotEmpty;
    } catch (_) {
      return false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(fekraProvider);
    final quranWird = state.quranWird;
    final notifier = ref.read(fekraProvider.notifier);
    final profile = state.profile;
    final s = state.settings;
    final vault = state.vault;

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      appBar: AppBar(
        title: const Text('الإعدادات'),
        leadingWidth: 104,
        leading: CupertinoButton(
          padding: const EdgeInsets.symmetric(horizontal: 8),
          onPressed: () {
            if (context.canPop()) {
              context.pop();
            } else {
              context.go('/dashboard');
            }
          },
          child: const Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(CupertinoIcons.back, color: Color(0xFF007AFF), size: 22),
              Flexible(
                child: Text(
                  'رجوع',
                  style: TextStyle(
                      color: Color(0xFF007AFF),
                      fontSize: 14,
                      fontFamily: 'Cairo'),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
        ),
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 680),
          child: ListView(
            physics: const BouncingScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 40),
            children: [
              // وضع المسلم (Muslim Mode)
              const MuslimSettingsCard(),
              const SizedBox(height: 8),

              // ورد القرآن: مقدار يومي وختمة وورد الأولاد. الحساب محلي بالكامل.
              _SettingsGroup(
                children: [
                  _SettingsTile(
                    icon: CupertinoIcons.sun_max,
                    iconBg: const Color(0xFFFF9500),
                    title: 'أذكار الصباح والمساء',
                    subtitle: 'عداد لكل ذكر، وتذكيرين في اليوم',
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute(builder: (_) => const AzkarScreen()),
                    ),
                  ),
                  _SettingsTile(
                    icon: CupertinoIcons.device_phone_portrait,
                    iconBg: const Color(0xFF8E8E93),
                    title: 'وقت الشاشة',
                    subtitle: 'وقت الموبايل النهاردة مقابل خطة النهاردة',
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute(builder: (_) => const ScreenTimeScreen()),
                    ),
                  ),
                  _SettingsTile(
                    icon: CupertinoIcons.drop,
                    iconBg: const Color(0xFF32ADE6),
                    title: 'المية والوزن',
                    subtitle: '${state.water.today(DateTime.now())} مل من ${WaterLog.goalFor(state.weight.latest)} النهاردة',
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute(builder: (_) => const WaterWeightScreen()),
                    ),
                  ),
                  _SettingsTile(
                    icon: CupertinoIcons.doc_text,
                    iconBg: const Color(0xFFFF9500),
                    title: 'الفواتير والاشتراكات',
                    subtitle:
                        '${state.dated.dueSoon(DatedKind.bill, DateTime.now()).length} مستحق خلال أسبوع',
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute(
                          builder: (_) => const DatedScreen(kind: DatedKind.bill)),
                    ),
                  ),
                  _SettingsTile(
                    icon: CupertinoIcons.creditcard,
                    iconBg: const Color(0xFF5856D6),
                    title: 'صلاحية الأوراق',
                    subtitle:
                        '${state.dated.dueSoon(DatedKind.document, DateTime.now(), days: 60).length} ورق هيخلص خلال شهرين',
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute(
                          builder: (_) => const DatedScreen(kind: DatedKind.document)),
                    ),
                  ),
                  _SettingsTile(
                    icon: CupertinoIcons.gift,
                    iconBg: const Color(0xFFE91E63),
                    title: 'المناسبات والواجب',
                    subtitle:
                        '${state.dated.dueSoon(DatedKind.occasion, DateTime.now(), days: 30).length} مناسبة خلال شهر',
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute(
                          builder: (_) => const DatedScreen(kind: DatedKind.occasion)),
                    ),
                  ),
                  _SettingsTile(
                    icon: CupertinoIcons.moon_stars,
                    iconBg: const Color(0xFF5856D6),
                    title: 'الصيام',
                    subtitle: state.fasting.qadaLeft > 0
                        ? 'عليك ${state.fasting.qadaLeft} يوم قضاء'
                        : 'الاثنين والخميس والقضاء',
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute(builder: (_) => const FastingScreen()),
                    ),
                  ),
                  _SettingsTile(
                    icon: CupertinoIcons.money_dollar_circle,
                    iconBg: const Color(0xFFFF9500),
                    title: 'الذهب والدولار',
                    subtitle: 'الأسعار بتتحدث مرة كل يوم',
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute(builder: (_) => const PricesScreen()),
                    ),
                  ),
                  _SettingsTile(
                    icon: CupertinoIcons.cart,
                    iconBg: const Color(0xFF34C759),
                    title: 'قايمة المشتريات',
                    subtitle: 'مشتركة مع اللي معاك بكود',
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute(builder: (_) => const SharedListScreen()),
                    ),
                  ),
                  _SettingsTile(
                    icon: CupertinoIcons.calendar,
                    iconBg: const Color(0xFFE91E63),
                    title: 'الدورة الشهرية',
                    subtitle: state.cycle == null
                        ? 'متابعة محلية، بياناتك على جهازك بس'
                        : 'يوم ${state.cycle!.dayOfCycle(DateTime.now())} من الدورة',
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute(builder: (_) => const CycleScreen()),
                    ),
                  ),
                  _SettingsTile(
                    icon: CupertinoIcons.book,
                    iconBg: const Color(0xFF5856D6),
                    title: 'مذاكرة النهاردة',
                    subtitle: state.exams.isEmpty
                        ? 'جلسات النهاردة والعد التنازلي للامتحان'
                        : 'باقي ${state.exams.map((e) => e.daysLeft(DateTime.now())).where((d) => d >= 0).fold<int?>(null, (min, d) => min == null || d < min ? d : min) ?? 0} يوم لأقرب امتحان',
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute(builder: (_) => const StudyTodayScreen()),
                    ),
                  ),
                  _SettingsTile(
                    icon: CupertinoIcons.money_dollar_circle,
                    iconBg: const Color(0xFF34C759),
                    title: 'فلوس النهاردة',
                    subtitle:
                        'تقدر تصرف ${DailyMoneyScreen.money(state.dailyMoneyPlan.perDay, profile.currency)} النهاردة',
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute(builder: (_) => const DailyMoneyScreen()),
                    ),
                  ),
                  _SettingsTile(
                    icon: CupertinoIcons.bandage,
                    iconBg: const Color(0xFFFF3B30),
                    title: 'الدوا',
                    subtitle: state.medications.active.isEmpty
                        ? 'ضيف دوا وحدد مواعيده'
                        : '${state.medications.active.length} دواء، ${state.medications.dosesOn(DateTime.now()).length} جرعة في اليوم',
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute(builder: (_) => const MedicationsScreen()),
                    ),
                  ),
                  _SettingsTile(
                    icon: CupertinoIcons.book_fill,
                    iconBg: const Color(0xFF30B0C7),
                    title: 'ورد القرآن',
                    subtitle: quranWird.enabled
                        ? '${quranWird.pagesRead} من 604 صفحة، ${quranWird.dailyAmount} ${quranWird.unit == QuranWird.unitJuz ? 'جزء' : 'صفحة'} في اليوم'
                        : 'ابدأ ختمة بمقدار يومي وتذكير',
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute(builder: (_) => const QuranWirdScreen()),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),

              // 1. الملف الشخصي والروتين الوظيفي
              const _SectionTitle('1. بياناتك وروتين شغلك'),
              _SettingsGroup(
                children: [
                  _SettingsTile(
                    icon: CupertinoIcons.person_fill,
                    iconBg: const Color(0xFF007AFF),
                    title: 'تعديل البيانات الأساسية',
                    subtitle:
                        '${profile.fullName}، ${profile.profession}، ${profile.currency}',
                    onTap: () => _editProfileDialog(context, ref),
                  ),
                  _SettingsTile(
                    icon: CupertinoIcons.money_dollar_circle_fill,
                    iconBg: const Color(0xFF34C759),
                    title: 'الدخل والراتب الشهري',
                    subtitle: profile.isFreelance
                        ? 'عمل حر / دخل غير ثابت'
                        : '${profile.monthlySalary.toStringAsFixed(0)} ${profile.currency}، يوم ${profile.salaryDay}',
                    onTap: () => _configureIncomeDialog(context, ref),
                  ),
                  _SettingsTile(
                    icon: CupertinoIcons.briefcase_fill,
                    iconBg: const Color(0xFF5856D6),
                    title: 'جدول العمل الرسمي',
                    subtitle:
                        '${profile.workDays.length} أيام، من ${fmtHour12(profile.workStartHour)} لـ ${fmtHour12(profile.workEndHour)}',
                    onTap: () => _configureWorkScheduleDialog(context, ref),
                  ),
                  _SettingsTile(
                    icon: CupertinoIcons.book_fill,
                    iconBg: const Color(0xFFFF9500),
                    title: 'تطوير الذات في الإجازات',
                    subtitle:
                        '${profile.targetSkill}، ${profile.vacationStudyMinutes} دقيقة في اليوم، حد أقصى 25 بالمئة',
                    onTap: () => _configureSkillDialog(context, ref),
                  ),
                ],
              ),

              // 2. إعدادات المحفظة والأتمتة المالية
              const _SectionTitle('2. الفلوس والأتمتة'),
              _SettingsGroup(
                children: [
                  _SettingsTile(
                    icon: CupertinoIcons.chart_bar_fill,
                    iconBg: const Color(0xFF007AFF),
                    title: 'سقف الميزانية الشهرية',
                    subtitle:
                        '${s.monthlyBudgetLimit.toStringAsFixed(0)} ${profile.currency}',
                    onTap: () => _editBudgetLimitDialog(context, ref),
                  ),
                  _SettingsTile(
                    icon: CupertinoIcons.tag_fill,
                    iconBg: const Color(0xFFAF52DE),
                    title: 'إدارة التصنيفات',
                    subtitle: '${s.categories.length} تصنيفات نشطة',
                    onTap: () => _manageCategoriesDialog(context, ref),
                  ),
                  _SwitchTile(
                    icon: CupertinoIcons.chat_bubble_text_fill,
                    iconBg: const Color(0xFF34C759),
                    title: 'قارئ إشعارات البنك والمحافظ',
                    subtitle:
                        'تحليل محلي فقط لإشعارات ${s.allowedBanks.join("، ")}',
                    value: s.smsAutoSync,
                    onChanged: (v) => _toggleBankReader(context, ref, v),
                    onTap: () => _selectBanksDialog(context, ref),
                  ),
                  if (FloatingAvatarService.supported)
                    const _FloatingAvatarSwitch(),
                  _SettingsTile(
                    icon: CupertinoIcons.rectangle_split_3x1_fill,
                    iconBg: const Color(0xFF5856D6),
                    title: 'تقريب تقسيم الفواتير',
                    subtitle: s.billSplitRounding == 0
                        ? 'بدون تقريب (أرقام دقيقة)'
                        : 'تقريب تلقائي لأقرب ${s.billSplitRounding} ${profile.currency}',
                    onTap: () => _billRoundingDialog(context, ref),
                  ),
                  _SwitchTile(
                    icon: CupertinoIcons.antenna_radiowaves_left_right,
                    iconBg: const Color(0xFFFF3B30),
                    title: 'رادار الاشتراكات المنسية',
                    subtitle: 'تنبيه قبل التجديد بـ ${s.subRadarDays} أيام',
                    value: s.subRadarEnabled,
                    onChanged: (v) =>
                        notifier.updateSettings(s.copyWith(subRadarEnabled: v)),
                  ),
                  _SwitchTile(
                    icon: CupertinoIcons.eye_slash_fill,
                    iconBg: const Color(0xFF636366),
                    title: 'إخفاء الأرصدة افتراضياً (****)',
                    subtitle: 'لحماية الخصوصية في الأماكن العامة',
                    value: s.privacyMaskDefault,
                    onChanged: (v) => notifier
                        .updateSettings(s.copyWith(privacyMaskDefault: v)),
                  ),
                ],
              ),

              // 3. المساعد الصوتي والذكاء الاصطناعي
              const _SectionTitle('3. المساعد الصوتي والويدجت'),
              _SettingsGroup(
                children: [
                  _SettingsTile(
                    icon: CupertinoIcons.globe,
                    iconBg: const Color(0xFF5856D6),
                    title: 'اللهجة ولغة التفاعل',
                    subtitle: s.voiceDialect,
                    onTap: () => _selectVoiceDialect(context, ref),
                  ),
                  _SwitchTile(
                    icon: CupertinoIcons.speaker_2_fill,
                    iconBg: const Color(0xFF4F46E5),
                    title: 'قراءة الردود صوتياً (TTS)',
                    subtitle: s.voiceReplyTtsEnabled
                        ? 'مفعل — قراءة ردود فكرة بالصوت تلقائياً'
                        : 'معطل — عرض الردود كنص فقط',
                    value: s.voiceReplyTtsEnabled,
                    onChanged: (v) => notifier
                        .updateSettings(s.copyWith(voiceReplyTtsEnabled: v)),
                  ),
                  _SwitchTile(
                    icon: CupertinoIcons.waveform,
                    iconBg: const Color(0xFFFF2D55),
                    title: 'الصوت التفاعلي والاهتزاز (Haptic)',
                    value: s.voiceHaptic,
                    onChanged: (v) =>
                        notifier.updateSettings(s.copyWith(voiceHaptic: v)),
                  ),
                  _SettingsTile(
                    icon: CupertinoIcons.square_grid_2x2_fill,
                    iconBg: const Color(0xFF34C759),
                    title: 'تخصيص ويدجت الشاشة الرئيسية',
                    subtitle: 'أهم حاجة النهاردة، الميعاد القادم، فاضلك كام',
                    onTap: () => _configureWidgetDialog(context, ref),
                  ),
                ],
              ),

              // 4. الإشعارات والتنبيهات الذكية
              const _SectionTitle('4. الإشعارات والتنبيهات'),
              _SettingsGroup(
                children: [
                  _SwitchTile(
                    icon: CupertinoIcons.moon_zzz_fill,
                    iconBg: const Color(0xFF5856D6),
                    title: 'وضع التركيز وكتم إشعارات العمل',
                    subtitle:
                        'تأجيل الإشعارات غير العاجلة لما بعد العمل بـ 30 دقيقة',
                    value: s.workFocusMode,
                    onChanged: (v) =>
                        notifier.updateSettings(s.copyWith(workFocusMode: v)),
                  ),
                  _SwitchTile(
                    icon: CupertinoIcons.moon_stars_fill,
                    iconBg: const Color(0xFFFF9500),
                    title: 'التذكير الليلي لمراجعة اليوم',
                    subtitle:
                        'الساعة ${fmtHour12(s.nightlyHour)}: هل دي كل مصاريفك النهاردة؟',
                    value: s.nightlyCheckIn,
                    onChanged: (v) =>
                        notifier.updateSettings(s.copyWith(nightlyCheckIn: v)),
                  ),
                  _SwitchTile(
                    icon: CupertinoIcons.moon_zzz_fill,
                    iconBg: const Color(0xFF5856D6),
                    title: 'ساعات الهدوء',
                    subtitle: s.quietHoursEnabled
                        ? 'لا تنبيهات من ${fmtHour12(s.quietStartHour)} إلى ${fmtHour12(s.quietEndHour)}'
                        : 'إيقاف التنبيهات خلال فترة النوم',
                    value: s.quietHoursEnabled,
                    onChanged: (v) => notifier
                        .updateSettings(s.copyWith(quietHoursEnabled: v)),
                  ),
                  if (s.quietHoursEnabled)
                    _SettingsTile(
                      icon: CupertinoIcons.clock_fill,
                      iconBg: const Color(0xFF5856D6),
                      title: 'ضبط فترة الهدوء',
                      subtitle:
                          'من ${fmtHour12(s.quietStartHour)} إلى ${fmtHour12(s.quietEndHour)}',
                      onTap: () => _configureQuietHours(context, ref),
                    ),
                  _SwitchTile(
                    icon: CupertinoIcons.sparkles,
                    iconBg: const Color(0xFFFF9500),
                    title: 'اقتراح مواعيد من الفراغات',
                    subtitle: s.gapSuggestEnabled
                        ? 'الساعة ${fmtHour12(s.gapSuggestHour)}: نقترح جلسة في فراغ بكرة'
                        : 'مقفول: مفيش اقتراح بوقت فاضي',
                    value: s.gapSuggestEnabled,
                    onChanged: (v) => notifier
                        .updateSettings(s.copyWith(gapSuggestEnabled: v)),
                  ),
                  _SettingsTile(
                    icon: CupertinoIcons.bell_fill,
                    iconBg: const Color(0xFFFF3B30),
                    title: 'تنبيهات المواعيد والأقساط',
                    subtitle:
                        'قبل الميعاد بـ ${s.eventReminderMinutes} د، قبل القسط بـ ${s.dueReminderDays} يوم',
                    onTap: () => _configureRemindersDialog(context, ref),
                  ),
                  StatefulBuilder(
                    builder: (context, setLocalState) {
                      final isVoiceCall =
                          VoiceCallReminderService.isVoiceCallEnabled;
                      return Column(
                        children: [
                          _SwitchTile(
                            icon: CupertinoIcons.phone_fill,
                            iconBg: const Color(0xFF34C759),
                            title: 'تذكير كمكالمة صوتية (Voice Call)',
                            subtitle: s.isPro
                                ? 'رنين شاشة كاملة ونطق صوتي عربي للمواعيد والدروس الهامة'
                                : 'متاح في باقة فكرة Pro',
                            value: isVoiceCall && s.isPro,
                            onChanged: (v) async {
                              if (!s.isPro) {
                                context.push('/paywall');
                                return;
                              }
                              await VoiceCallReminderService
                                  .setVoiceCallEnabled(v);
                              if (v) {
                                await SmartReminderService
                                    .ensureExactAndFullScreenPermissions();
                              }
                              setLocalState(() {});
                            },
                          ),
                        ],
                      );
                    },
                  ),
                  _SettingsTile(
                    icon: CupertinoIcons.sun_max_fill,
                    iconBg: const Color(0xFFFF9500),
                    title: 'موجز فكرة الصباحي',
                    subtitle: s.dailyBriefEnabled
                        ? 'كل يوم الساعة ${fmtHour12(s.dailyBriefMinuteOfDay ~/ 60)}: مواعيدك وفلوسك ومذاكرتك وصلواتك'
                        : 'مقفول: مفيش موجز يومي',
                    onTap: () => _configureDailyBriefDialog(context, ref),
                  ),
                  _SettingsTile(
                    icon: CupertinoIcons.time,
                    iconBg: const Color(0xFF34C759),
                    title: 'مواعيد الأكل',
                    subtitle: s.mealsEnabled
                        ? 'فطار وسناك وغدا وعشا في مواعيدي، بأوقات محسوبة من يومك'
                        : 'مقفول: مفيش مواعيد أكل',
                    onTap: () => showMealTimesSheet(context, ref),
                  ),
                ],
              ),

              // 5. الأمان والخصوصية والخزنة السرية
              const _SectionTitle('5. الأمان والخزنة السرية'),
              _SettingsGroup(
                children: [
                  _SwitchTile(
                    icon: CupertinoIcons.lock_fill,
                    iconBg: const Color(0xFF1C1C1E),
                    title: 'قفل التطبيق',
                    subtitle: 'بصمة الهاتف أو رمز قفل الشاشة',
                    value: s.appLockEnabled,
                    onChanged: (v) => _toggleAppLock(context, ref, v),
                  ),
                  _SwitchTile(
                    icon: CupertinoIcons.shield_lefthalf_fill,
                    iconBg: const Color(0xFF007AFF),
                    title: 'الخزنة السرية والورثة الرقميين',
                    subtitle: vault.enabled
                        ? '${vault.trustedName}، بعد ${vault.inactivityDays} يوم'
                        : 'غير مفعلة',
                    value: vault.enabled,
                    onChanged: (v) =>
                        notifier.updateVault(vault.copyWith(enabled: v)),
                    onTap: () => _configureVaultDialog(context, ref),
                  ),
                ],
              ),

              // 6. المزامنة، النسخ الاحتياطي، وإدارة البيانات
              const _SectionTitle('6. المزامنة وبياناتك'),
              _SettingsGroup(
                children: [
                  _SettingsTile(
                    icon: CupertinoIcons.cloud_upload_fill,
                    iconBg: const Color(0xFF007AFF),
                    title: 'المزامنة السحابية الآن',
                    subtitle: 'آخر مزامنة: ${fmtTime12(s.lastSyncTime)}',
                    onTap: () async {
                      final ok = await notifier.syncNow();
                      if (!context.mounted) return;
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text(
                            ok
                                ? 'تمت المزامنة السحابية بنجاح'
                                : 'فشلت المزامنة. تأكد من تسجيل الدخول والاتصال بالإنترنت',
                          ),
                        ),
                      );
                    },
                  ),
                  _SwitchTile(
                    icon: CupertinoIcons.wifi,
                    iconBg: const Color(0xFF34C759),
                    title: 'المزامنة عبر الواي فاي فقط',
                    value: s.wifiOnlySync,
                    onChanged: (v) =>
                        notifier.updateSettings(s.copyWith(wifiOnlySync: v)),
                  ),
                  _SettingsTile(
                    icon: CupertinoIcons.link,
                    iconBg: const Color(0xFF5856D6),
                    title: 'ربط الحسابات (Google / Facebook / الهاتف)',
                    subtitle:
                        'Google: غير مربوط، الهاتف: ${_phoneLinked() ? "مربوط" : "غير مربوط"}',
                    onTap: () => _manageLinkedAccountsDialog(context, ref),
                  ),
                  _SettingsTile(
                    icon: CupertinoIcons.device_phone_portrait,
                    iconBg: const Color(0xFF30B0C7),
                    title: 'وقت استخدام الموبايل',
                    subtitle: 'خلّي فكرة تشوف وقتك على الموبايل (اختياري)',
                    onTap: () => context.push('/usage-access'),
                  ),
                  _SettingsTile(
                    icon: CupertinoIcons.share,
                    iconBg: const Color(0xFFFF9500),
                    title: 'تصدير البيانات (CSV)',
                    subtitle: 'استخراج نسخة كاملة من المعاملات والمواعيد',
                    onTap: () async {
                      final ok = await DataExport.exportAndShare(state);
                      if (!context.mounted || ok) return;
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text('التصدير بيشتغل على الهاتف فقط'),
                        ),
                      );
                    },
                  ),
                  _SettingsTile(
                    icon: CupertinoIcons.trash_fill,
                    iconBg: const Color(0xFFFF3B30),
                    title: 'إعادة ضبط البيانات',
                    subtitle: 'مسح المعاملات والبدء من جديد',
                    titleColor: const Color(0xFFFF3B30),
                    onTap: () => _confirmResetDialog(context, ref),
                  ),
                ],
              ),

              // 7. خدمة العملاء
              const _SectionTitle('خدمة العملاء'),
              _SettingsGroup(
                children: [
                  _SettingsTile(
                    icon: CupertinoIcons.chat_bubble_2_fill,
                    iconBg: const Color(0xFF25D366),
                    title: 'كلّمنا على واتساب',
                    subtitle: 'رسالة بتتفتح جاهزة بإصدار التطبيق ونوع الموبايل',
                    onTap: () => openSupportWhatsApp(),
                  ),
                  _SettingsTile(
                    icon: CupertinoIcons.question_circle_fill,
                    iconBg: const Color(0xFF007AFF),
                    title: 'أسئلة شائعة',
                    subtitle: 'الاشتراك، الأذان، النسخ الاحتياطي، وميرا',
                    onTap: () => context.push('/support'),
                  ),
                  _SettingsTile(
                    icon: CupertinoIcons.exclamationmark_bubble_fill,
                    iconBg: const Color(0xFFFF9500),
                    title: 'ابلغ عن مشكلة',
                    subtitle: 'بتوصل تذكرة لفريق فكرة',
                    onTap: () => ReportIssueSheet.show(context),
                  ),
                ],
              ),

              // 7. المظهر والدعم
              const _SectionTitle('7. الشكل والدعم'),
              _SettingsGroup(
                children: [
                  _SettingsTile(
                    icon: CupertinoIcons.paintbrush_fill,
                    iconBg: const Color(0xFFAF52DE),
                    title: 'مظهر التطبيق',
                    subtitle: s.themeMode == 'dark'
                        ? 'الوضع الداكن (Dark Mode)'
                        : s.themeMode == 'system'
                            ? 'اتباع نظام الهاتف'
                            : 'الوضع الفاتح (Soft UI)',
                    onTap: () => _selectThemeDialog(context, ref),
                  ),
                  _SettingsTile(
                    icon: CupertinoIcons.info_circle_fill,
                    iconBg: const Color(0xFF007AFF),
                    title: 'حول تطبيق فكرة وسياسة الخصوصية',
                    subtitle: 'الإصدار $kAppVersion',
                    onTap: () {
                      _handleVersionTap(context);
                      _aboutDialog(context);
                    },
                  ),
                  _SettingsTile(
                    icon: CupertinoIcons.doc_text_fill,
                    iconBg: const Color(0xFF5856D6),
                    title: 'سياسة الخصوصية',
                    subtitle: 'كيف نجمع بياناتك ونستخدمها',
                    onTap: () => context.push('/privacy'),
                  ),
                  _SettingsTile(
                    icon: CupertinoIcons.pause_circle_fill,
                    iconBg: const Color(0xFFFF9500),
                    title: 'إيقاف الحساب مؤقتاً',
                    subtitle: 'مش حذف — بياناتك بتفضل وترجع بنفس الإيميل',
                    onTap: () => confirmAndPauseAccount(context, ref),
                  ),
                  _SettingsTile(
                    icon: CupertinoIcons.delete_solid,
                    iconBg: const Color(0xFFFF3B30),
                    title: 'حذف الحساب',
                    subtitle: 'حذف نهائي للحساب وكل البيانات',
                    titleColor: const Color(0xFFFF3B30),
                    onTap: () => confirmAndDeleteAccount(context, ref),
                  ),
                  _SettingsTile(
                    icon: CupertinoIcons.square_arrow_left,
                    iconBg: const Color(0xFFFF3B30),
                    title: 'تسجيل الخروج',
                    titleColor: const Color(0xFFFF3B30),
                    onTap: () {
                      notifier.signOut();
                      context.go('/login');
                    },
                  ),
                ],
              ),

              // 8. إدارة الباقة والاشتراك (فكرة Pro)
              // باقة Pro مش بتشوف شاشة الخطط: مفيش حاجة تشتريها. بتشوف سطر
              // واحد يقول اشتراكها شغال لحد امتى.
              if (s.isPro) const _SectionTitle('8. اشتراكك'),
              if (s.isPro)
                _SettingsGroup(
                  children: [
                    _SettingsTile(
                      icon: CupertinoIcons.checkmark_seal_fill,
                      iconBg: const Color(0xFF34C759),
                      title: 'باقة فكرة Pro مفعّلة',
                      subtitle: _proRenewalLine(s.proExpiresAt),
                      onTap: () => context.push('/paywall'),
                    ),
                  ],
                ),
              if (!s.isPro) const _SectionTitle('8. باقة فكرة Pro والاشتراك'),
              if (!s.isPro)
                _SettingsGroup(
                  children: [
                    _SettingsTile(
                      icon: CupertinoIcons.star_circle_fill,
                      iconBg: const Color(0xFFFF9500),
                      title: 'الترقية إلى باقة فكرة Pro',
                      subtitle:
                          'المجاني: 30 رسالة مساعد في الشهر. Pro: 200 رسالة ومكالمات تذكير.',
                      onTap: () => context.push('/paywall'),
                    ),
                  ],
                ),
              const SizedBox(height: 28),
              Center(
                child: GestureDetector(
                  onTap: () => _handleVersionTap(context),
                  behavior: HitTestBehavior.opaque,
                  child: Padding(
                    padding:
                        const EdgeInsets.symmetric(vertical: 8, horizontal: 16),
                    child: Text(
                      'الإصدار $kAppVersion',
                      style: TextStyle(
                        fontSize: 12,
                        color: Theme.of(context)
                            .colorScheme
                            .onSurfaceVariant
                            .withValues(alpha: 0.6),
                        fontFamily: 'Cairo',
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ---- Dialogs ----

  void _configureDailyBriefDialog(BuildContext context, WidgetRef ref) {
    final s = ref.read(fekraProvider).settings;
    var enabled = s.dailyBriefEnabled;
    var minuteOfDay = s.dailyBriefMinuteOfDay;

    showCupertinoDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setLocal) => CupertinoAlertDialog(
          title: const Text('موجز فكرة الصباحي'),
          content: Material(
            color: Colors.transparent,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const SizedBox(height: 8),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text('موجز كل يوم', style: TextStyle(fontSize: 13)),
                    CupertinoSwitch(
                      value: enabled,
                      onChanged: (v) => setLocal(() => enabled = v),
                    ),
                  ],
                ),
                if (enabled)
                  SizedBox(
                    height: 120,
                    child: CupertinoDatePicker(
                      mode: CupertinoDatePickerMode.time,
                      use24hFormat: false,
                      initialDateTime: DateTime(
                        2000,
                        1,
                        1,
                        minuteOfDay ~/ 60,
                        minuteOfDay % 60,
                      ),
                      onDateTimeChanged: (d) =>
                          setLocal(() => minuteOfDay = d.hour * 60 + d.minute),
                    ),
                  ),
              ],
            ),
          ),
          actions: [
            CupertinoDialogAction(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('إلغاء')),
            CupertinoDialogAction(
              isDefaultAction: true,
              onPressed: () {
                Navigator.pop(ctx);
                ref.read(fekraProvider.notifier).updateSettings(
                      s.copyWith(
                        dailyBriefEnabled: enabled,
                        dailyBriefMinuteOfDay: minuteOfDay,
                      ),
                    );
                final state = ref.read(fekraProvider);
                final brief = DailyBrief.build(
                  state: state,
                  now: DateTime.now(),
                  muslimSettings: ref.read(muslimSettingsProvider),
                  stage: educationStageFrom(state.profile.educationStage),
                );
                DailyBriefScheduler.apply(
                  enabled: enabled,
                  hour: minuteOfDay ~/ 60,
                  minute: minuteOfDay % 60,
                  preview: brief.notificationPreview,
                );
              },
              child: const Text('حفظ'),
            ),
          ],
        ),
      ),
    );
  }

  void _editProfileDialog(BuildContext context, WidgetRef ref) {
    final p = ref.read(fekraProvider).profile;
    final nameCtrl = TextEditingController(text: p.fullName);
    final profCtrl = TextEditingController(text: p.profession);
    String currency = p.currency;
    var stage = educationStageFrom(p.educationStage);
    const currencies = [
      'ج.م',
      'ر.س',
      'د.إ',
      'د.ك',
      'ر.ق',
      'د.ب',
      'ر.ع',
      'د.أ',
      '\$',
      '€',
      '£'
    ];

    showCupertinoDialog(
      barrierDismissible: true,
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setState) => CupertinoAlertDialog(
          title: const Text('تعديل الملف الشخصي'),
          content: Material(
            color: Colors.transparent,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const SizedBox(height: 10),
                CupertinoTextField(
                    controller: nameCtrl, placeholder: 'الاسم بالكامل'),
                const SizedBox(height: 8),
                CupertinoTextField(
                    controller: profCtrl, placeholder: 'المسمى الوظيفي'),
                const SizedBox(height: 10),
                CupertinoSlidingSegmentedControl<EducationStage>(
                  groupValue: stage,
                  children: const {
                    EducationStage.school:
                        Text('مدرسة', style: TextStyle(fontSize: 11)),
                    EducationStage.university:
                        Text('جامعة', style: TextStyle(fontSize: 11)),
                    EducationStage.graduate:
                        Text('خريج', style: TextStyle(fontSize: 11)),
                  },
                  onValueChanged: (v) => setState(() => stage = v ?? stage),
                ),
                const SizedBox(height: 10),
                SizedBox(
                  height: 120,
                  child: CupertinoPicker(
                    itemExtent: 32,
                    scrollController: FixedExtentScrollController(
                      initialItem: currencies.contains(currency)
                          ? currencies.indexOf(currency)
                          : 0,
                    ),
                    onSelectedItemChanged: (i) =>
                        setState(() => currency = currencies[i]),
                    children: const [
                      Text('EGP ج.م'),
                      Text('SAR ر.س'),
                      Text('AED د.إ'),
                      Text('KWD د.ك'),
                      Text('QAR ر.ق'),
                      Text('BHD د.ب'),
                      Text('OMR ر.ع'),
                      Text('JOD د.أ'),
                      Text('USD \$'),
                      Text('EUR €'),
                      Text('GBP £'),
                    ],
                  ),
                ),
              ],
            ),
          ),
          actions: [
            CupertinoDialogAction(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('إلغاء')),
            CupertinoDialogAction(
              isDefaultAction: true,
              onPressed: () {
                ref.read(fekraProvider.notifier).updateProfile(
                      p.copyWith(
                        fullName: nameCtrl.text.trim(),
                        profession: profCtrl.text.trim(),
                        currency: currency,
                        educationStage: stage.storageValue,
                      ),
                    );
                Navigator.pop(ctx);
              },
              child: const Text('حفظ'),
            ),
          ],
        ),
      ),
    );
  }

  void _configureIncomeDialog(BuildContext context, WidgetRef ref) {
    final p = ref.read(fekraProvider).profile;
    final s = ref.read(fekraProvider).settings;
    final salCtrl =
        TextEditingController(text: p.monthlySalary.toStringAsFixed(0));
    int day = p.salaryDay;
    bool freelance = p.isFreelance;
    bool autoAdd = s.autoSalaryEnabled;

    showCupertinoDialog(
      barrierDismissible: true,
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setState) => CupertinoAlertDialog(
          title: const Text('إعدادات الدخل والراتب'),
          content: Material(
            color: Colors.transparent,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const SizedBox(height: 10),
                CupertinoTextField(
                  controller: salCtrl,
                  keyboardType: TextInputType.number,
                  placeholder: 'قيمة الراتب الشهري',
                ),
                const SizedBox(height: 8),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text('عمل حر / دخل غير ثابت',
                        style: TextStyle(fontSize: 12)),
                    CupertinoSwitch(
                        value: freelance,
                        onChanged: (v) => setState(() => freelance = v)),
                  ],
                ),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text('نزول تلقائي للراتب',
                        style: TextStyle(fontSize: 12)),
                    CupertinoSwitch(
                        value: autoAdd,
                        onChanged: (v) => setState(() => autoAdd = v)),
                  ],
                ),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text('يوم الراتب:', style: TextStyle(fontSize: 12)),
                    DropdownButton<int>(
                      value: day,
                      items: List.generate(31, (i) => i + 1)
                          .map((d) =>
                              DropdownMenuItem(value: d, child: Text('يوم $d')))
                          .toList(),
                      onChanged: (v) => setState(() => day = v ?? 28),
                    ),
                  ],
                ),
              ],
            ),
          ),
          actions: [
            CupertinoDialogAction(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('إلغاء')),
            CupertinoDialogAction(
              isDefaultAction: true,
              onPressed: () {
                ref.read(fekraProvider.notifier).updateProfile(
                      p.copyWith(
                        monthlySalary:
                            double.tryParse(salCtrl.text) ?? p.monthlySalary,
                        salaryDay: day,
                        isFreelance: freelance,
                      ),
                    );
                ref
                    .read(fekraProvider.notifier)
                    .updateSettings(s.copyWith(autoSalaryEnabled: autoAdd));
                Navigator.pop(ctx);
              },
              child: const Text('حفظ'),
            ),
          ],
        ),
      ),
    );
  }

  void _configureWorkScheduleDialog(BuildContext context, WidgetRef ref) {
    final p = ref.read(fekraProvider).profile;
    int startH = p.workStartHour;
    int endH = p.workEndHour;

    showCupertinoDialog(
      barrierDismissible: true,
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setState) => CupertinoAlertDialog(
          title: const Text('جدول العمل الرسمي'),
          content: Material(
            color: Colors.transparent,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const SizedBox(height: 8),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text('من الساعة:', style: TextStyle(fontSize: 13)),
                    Time12Field(
                      hour24: startH,
                      showMinutes: false,
                      requireExplicitPeriod: true,
                      onChanged: (h, _) => setState(() {
                        startH = h;
                        if (endH <= startH) endH = (startH + 1).clamp(1, 23);
                      }),
                    ),
                  ],
                ),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text('إلى الساعة:', style: TextStyle(fontSize: 13)),
                    Time12Field(
                      hour24: endH,
                      showMinutes: false,
                      requireExplicitPeriod: true,
                      onChanged: (h, _) => setState(() {
                        // ما ينفعش الساعة تتجاهل اختياره فيفضل شايف القديم
                        // ويحس إن القيمة رجعت. لو اختار حاجة قبل البداية،
                        // بناخد أقرب ساعة بعدها.
                        endH = h > startH ? h : (startH + 1).clamp(1, 23);
                      }),
                    ),
                  ],
                ),
              ],
            ),
          ),
          actions: [
            CupertinoDialogAction(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('إلغاء')),
            CupertinoDialogAction(
              isDefaultAction: true,
              onPressed: () {
                ref.read(fekraProvider.notifier).updateProfile(
                      p.copyWith(workStartHour: startH, workEndHour: endH),
                    );
                Navigator.pop(ctx);
              },
              child: const Text('حفظ'),
            ),
          ],
        ),
      ),
    );
  }

  void _configureSkillDialog(BuildContext context, WidgetRef ref) {
    final p = ref.read(fekraProvider).profile;
    final skillCtrl = TextEditingController(text: p.targetSkill);
    int mins = p.vacationStudyMinutes;

    showCupertinoDialog(
      barrierDismissible: true,
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setState) => CupertinoAlertDialog(
          title: const Text('تطوير الذات'),
          content: Material(
            color: Colors.transparent,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const SizedBox(height: 10),
                CupertinoTextField(
                    controller: skillCtrl, placeholder: 'المهارة المستهدفة'),
                const SizedBox(height: 10),
                Text(
                    'المدة اليومية في الإجازة: $mins دقيقة (الحد الأقصى 240 د)'),
                CupertinoSlider(
                  value: mins.toDouble().clamp(30, 240),
                  min: 30,
                  max: 240,
                  divisions: 7,
                  onChanged: (v) => setState(() => mins = v.round()),
                ),
              ],
            ),
          ),
          actions: [
            CupertinoDialogAction(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('إلغاء')),
            CupertinoDialogAction(
              isDefaultAction: true,
              onPressed: () {
                ref.read(fekraProvider.notifier).updateProfile(
                      p.copyWith(
                          targetSkill: skillCtrl.text.trim(),
                          vacationStudyMinutes: mins),
                    );
                Navigator.pop(ctx);
              },
              child: const Text('حفظ'),
            ),
          ],
        ),
      ),
    );
  }

  void _editBudgetLimitDialog(BuildContext context, WidgetRef ref) {
    final s = ref.read(fekraProvider).settings;
    final ctrl =
        TextEditingController(text: s.monthlyBudgetLimit.toStringAsFixed(0));
    showCupertinoDialog(
      barrierDismissible: true,
      context: context,
      builder: (ctx) => CupertinoAlertDialog(
        title: const Text('سقف الميزانية الشهرية'),
        content: Material(
          color: Colors.transparent,
          child: Padding(
            padding: const EdgeInsets.only(top: 10),
            child: CupertinoTextField(
                controller: ctrl, keyboardType: TextInputType.number),
          ),
        ),
        actions: [
          CupertinoDialogAction(
              onPressed: () => Navigator.pop(ctx), child: const Text('إلغاء')),
          CupertinoDialogAction(
            isDefaultAction: true,
            onPressed: () {
              final v = double.tryParse(ctrl.text);
              if (v != null && v > 0) {
                ref
                    .read(fekraProvider.notifier)
                    .updateSettings(s.copyWith(monthlyBudgetLimit: v));
              }
              Navigator.pop(ctx);
            },
            child: const Text('حفظ'),
          ),
        ],
      ),
    );
  }

  void _manageCategoriesDialog(BuildContext context, WidgetRef ref) {
    final ctrl = TextEditingController();
    showCupertinoDialog(
      barrierDismissible: true,
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setState) {
          final cats = ref.watch(fekraProvider).settings.categories;
          return CupertinoAlertDialog(
            title: const Text('إدارة التصنيفات'),
            content: Material(
              color: Colors.transparent,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: cats
                        .map(
                          (c) => Chip(
                            label:
                                Text(c, style: const TextStyle(fontSize: 11)),
                            onDeleted: () {
                              ref
                                  .read(fekraProvider.notifier)
                                  .removeCategory(c);
                              setState(() {});
                            },
                          ),
                        )
                        .toList(),
                  ),
                  const SizedBox(height: 8),
                  CupertinoTextField(
                      controller: ctrl, placeholder: 'تصنيف جديد...'),
                ],
              ),
            ),
            actions: [
              CupertinoDialogAction(
                  onPressed: () => Navigator.pop(ctx),
                  child: const Text('إغلاق')),
              CupertinoDialogAction(
                isDefaultAction: true,
                onPressed: () {
                  ref.read(fekraProvider.notifier).addCategory(ctrl.text);
                  ctrl.clear();
                  setState(() {});
                },
                child: const Text('إضافة'),
              ),
            ],
          );
        },
      ),
    );
  }

  void _selectBanksDialog(BuildContext context, WidgetRef ref) {
    const banks = [
      'إنستاباي',
      'فودافون كاش',
      'البنك الأهلي',
      'بنك CIB',
      'بنك مصر',
      'فوري'
    ];
    showCupertinoDialog(
      barrierDismissible: true,
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setState) {
          final allowed = ref.watch(fekraProvider).settings.allowedBanks;
          return CupertinoAlertDialog(
            title: const Text('البنوك والمحافظ المسموحة'),
            content: Material(
              color: Colors.transparent,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: banks.map((b) {
                  return CheckboxListTile(
                    dense: true,
                    title: Text(b, style: const TextStyle(fontSize: 13)),
                    value: allowed.contains(b),
                    onChanged: (_) {
                      ref.read(fekraProvider.notifier).toggleBank(b);
                      final now = ref.read(fekraProvider).settings;
                      if (now.smsAutoSync) {
                        BankNotificationService.syncWatchedPackages(
                            now.allowedBanks);
                      }
                      setState(() {});
                    },
                  );
                }).toList(),
              ),
            ),
            actions: [
              CupertinoDialogAction(
                  onPressed: () => Navigator.pop(ctx), child: const Text('تم')),
            ],
          );
        },
      ),
    );
  }

  void _configureQuietHours(BuildContext context, WidgetRef ref) {
    final s = ref.read(fekraProvider).settings;
    int start = s.quietStartHour;
    int end = s.quietEndHour;
    showCupertinoModalPopup(
      context: context,
      builder: (ctx) => Container(
        height: 300,
        color: Theme.of(context).scaffoldBackgroundColor,
        child: Material(
          color: Colors.transparent,
          child: Column(
            children: [
              const Padding(
                padding: EdgeInsets.all(12),
                child: Text('ساعات الهدوء',
                    style: TextStyle(fontWeight: FontWeight.w700)),
              ),
              Expanded(
                child: StatefulBuilder(
                  builder: (c, setSt) => Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text('من:'),
                          Time12Field(
                              hour24: start,
                              showMinutes: false,
                              onChanged: (h, _) => setSt(() => start = h)),
                        ],
                      ),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text('إلى:'),
                          Time12Field(
                              hour24: end,
                              showMinutes: false,
                              onChanged: (h, _) => setSt(() => end = h)),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              CupertinoButton(
                onPressed: () {
                  ref.read(fekraProvider.notifier).updateSettings(
                      s.copyWith(quietStartHour: start, quietEndHour: end));
                  Navigator.pop(ctx);
                },
                child: const Text('حفظ'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _selectVoiceDialect(BuildContext context, WidgetRef ref) {
    final s = ref.read(fekraProvider).settings;
    showCupertinoModalPopup(
      context: context,
      builder: (ctx) => CupertinoActionSheet(
        title: const Text('اختيار لهجة المساعد الصوتي'),
        actions: [
          'تلقائي (حسب كلامك)',
          'عامية مصرية',
          'عربية فصحى',
          'لهجة خليجية'
        ].map((d) {
          return CupertinoActionSheetAction(
            onPressed: () {
              ref
                  .read(fekraProvider.notifier)
                  .updateSettings(s.copyWith(voiceDialect: d));
              Navigator.pop(ctx);
            },
            child: Text(d),
          );
        }).toList(),
        cancelButton: CupertinoActionSheetAction(
          onPressed: () => Navigator.pop(ctx),
          child: const Text('إلغاء'),
        ),
      ),
    );
  }

  void _configureWidgetDialog(BuildContext context, WidgetRef ref) {
    showCupertinoDialog(
      barrierDismissible: true,
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setState) {
          final s = ref.watch(fekraProvider).settings;
          final n = ref.read(fekraProvider.notifier);
          return CupertinoAlertDialog(
            title: const Text('تخصيص الويدجت'),
            content: Material(
              color: Colors.transparent,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  SwitchListTile(
                    dense: true,
                    title: const Text('إظهار المتاح للصرف',
                        style: TextStyle(fontSize: 12)),
                    value: s.widgetShowBalance,
                    onChanged: (v) {
                      n.updateSettings(s.copyWith(widgetShowBalance: v));
                      setState(() {});
                    },
                  ),
                  SwitchListTile(
                    dense: true,
                    title: const Text('إظهار الميعاد القادم',
                        style: TextStyle(fontSize: 12)),
                    value: s.widgetShowNextEvent,
                    onChanged: (v) {
                      n.updateSettings(s.copyWith(widgetShowNextEvent: v));
                      setState(() {});
                    },
                  ),
                  SwitchListTile(
                    dense: true,
                    title: const Text('أزرار الاختصار السريع',
                        style: TextStyle(fontSize: 12)),
                    value: s.widgetShowQuickActions,
                    onChanged: (v) {
                      n.updateSettings(s.copyWith(widgetShowQuickActions: v));
                      setState(() {});
                    },
                  ),
                ],
              ),
            ),
            actions: [
              CupertinoDialogAction(
                onPressed: () async {
                  await _addBriefWidgetToHome(ctx);
                  if (ctx.mounted) Navigator.pop(ctx);
                },
                child: const Text('حط الويدجت'),
              ),
              CupertinoDialogAction(
                  onPressed: () => Navigator.pop(ctx), child: const Text('تم')),
            ],
          );
        },
      ),
    );
  }

  /// بيطلب من الأندرويد يحط الويدجت على الشاشة الرئيسية. لو الجهاز مش
  /// بيدعم الطلب، بنقوله يعمله بنفسه من قائمة الودجات.
  Future<void> _addBriefWidgetToHome(BuildContext context) async {
    if (kIsWeb) return;
    try {
      final supported = await HomeWidget.isRequestPinWidgetSupported() ?? false;
      if (supported) {
        await HomeWidget.requestPinWidget(
          androidName: 'FekraBriefWidget',
          qualifiedAndroidName: 'com.fekra.app.FekraBriefWidget',
        );
        return;
      }
    } catch (e) {
      debugPrint('requestPinWidget failed: $e');
    }
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text(
            'اضغط مطول على الشاشة الرئيسية ← الودجات ← فكرة - موجز النهاردة'),
      ),
    );
  }

  void _configureRemindersDialog(BuildContext context, WidgetRef ref) {
    final s = ref.read(fekraProvider).settings;
    int evMins = s.eventReminderMinutes;
    int dueDays = s.dueReminderDays;

    showCupertinoDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setState) => CupertinoAlertDialog(
          title: const Text('توقيت التنبيهات'),
          content: Material(
            color: Colors.transparent,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const SizedBox(height: 8),
                const Text('التذكير قبل الميعاد:',
                    style: TextStyle(fontSize: 12)),
                CupertinoSlidingSegmentedControl<int>(
                  groupValue: evMins,
                  children: const {
                    15: Text('15 د'),
                    30: Text('30 د'),
                    60: Text('60 د')
                  },
                  onValueChanged: (v) => setState(() => evMins = v ?? 30),
                ),
                const SizedBox(height: 10),
                const Text('التذكير قبل الأقساط والجمعيات:',
                    style: TextStyle(fontSize: 12)),
                CupertinoSlidingSegmentedControl<int>(
                  groupValue: dueDays,
                  children: const {1: Text('قبل بيوم'), 2: Text('قبل بيومين')},
                  onValueChanged: (v) => setState(() => dueDays = v ?? 2),
                ),
              ],
            ),
          ),
          actions: [
            CupertinoDialogAction(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('إلغاء')),
            CupertinoDialogAction(
              isDefaultAction: true,
              onPressed: () {
                ref.read(fekraProvider.notifier).updateSettings(
                      s.copyWith(
                          eventReminderMinutes: evMins,
                          dueReminderDays: dueDays),
                    );
                Navigator.pop(ctx);
              },
              child: const Text('حفظ'),
            ),
          ],
        ),
      ),
    );
  }

  /// App lock follows the phone itself: fingerprint or face when available,
  /// with the device PIN/pattern/password as fallback. Enabling requires the
  /// phone to actually have a screen lock and one successful unlock.
  Future<void> _toggleAppLock(
      BuildContext context, WidgetRef ref, bool enable) async {
    final notifier = ref.read(fekraProvider.notifier);
    final s = ref.read(fekraProvider).settings;
    if (!enable) {
      notifier.updateSettings(s.copyWith(appLockEnabled: false));
      return;
    }
    if (kIsWeb) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('قفل التطبيق بيشتغل على الهاتف فقط')),
        );
      }
      return;
    }
    final canLock = await AppLockService.deviceCanLock();
    if (!context.mounted) return;
    if (!canLock) {
      showCupertinoDialog(
        context: context,
        builder: (ctx) => CupertinoAlertDialog(
          title: const Text('مفيش قفل شاشة على الهاتف'),
          content: const Text(
            'فكرة بيستخدم قفل الهاتف نفسه. فعّل بصمة أو رمز قفل شاشة من إعدادات الهاتف الأول، وبعدين ارجع فعّل قفل التطبيق.',
          ),
          actions: [
            CupertinoDialogAction(
              child: const Text('إلغاء'),
              onPressed: () => Navigator.pop(ctx),
            ),
            CupertinoDialogAction(
              isDefaultAction: true,
              child: const Text('فتح إعدادات الهاتف'),
              onPressed: () async {
                Navigator.pop(ctx);
                await PlatformSettings.openSecuritySettings();
              },
            ),
          ],
        ),
      );
      return;
    }
    // Prove the unlock works before turning the lock on.
    final ok = await AppLockService.unlock();
    if (!context.mounted) return;
    if (ok) {
      notifier.updateSettings(s.copyWith(appLockEnabled: true));
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('لم يتم تفعيل القفل')),
      );
    }
  }

  void _configureVaultDialog(BuildContext context, WidgetRef ref) {
    final v = ref.read(fekraProvider).vault;
    final nameCtrl = TextEditingController(text: v.trustedName);
    final phoneCtrl = TextEditingController(text: v.trustedPhone);
    final emailCtrl = TextEditingController(text: v.trustedEmail);
    int days = v.inactivityDays;

    showCupertinoDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setState) => CupertinoAlertDialog(
          title: const Text('بيانات الشخص الموثوق'),
          content: Material(
            color: Colors.transparent,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const SizedBox(height: 8),
                CupertinoTextField(controller: nameCtrl, placeholder: 'الاسم'),
                const SizedBox(height: 6),
                CupertinoTextField(
                    controller: phoneCtrl, placeholder: 'رقم الهاتف / واتساب'),
                const SizedBox(height: 6),
                CupertinoTextField(
                    controller: emailCtrl, placeholder: 'البريد الإلكتروني'),
                const SizedBox(height: 10),
                CupertinoSlidingSegmentedControl<int>(
                  groupValue: days,
                  children: const {
                    30: Text('30 يوم'),
                    60: Text('60 يوم'),
                    90: Text('90 يوم')
                  },
                  onValueChanged: (val) => setState(() => days = val ?? 60),
                ),
              ],
            ),
          ),
          actions: [
            CupertinoDialogAction(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('إلغاء')),
            CupertinoDialogAction(
              isDefaultAction: true,
              onPressed: () {
                ref.read(fekraProvider.notifier).updateVault(
                      v.copyWith(
                        trustedName: nameCtrl.text.trim(),
                        trustedPhone: phoneCtrl.text.trim(),
                        trustedEmail: emailCtrl.text.trim(),
                        inactivityDays: days,
                      ),
                    );
                Navigator.pop(ctx);
              },
              child: const Text('حفظ'),
            ),
          ],
        ),
      ),
    );
  }

  void _manageLinkedAccountsDialog(BuildContext context, WidgetRef ref) {
    showCupertinoDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setState) {
          final phoneLinked =
              (Supabase.instance.client.auth.currentUser?.phone ?? '')
                  .isNotEmpty;
          return CupertinoAlertDialog(
            title: const Text('ربط الحسابات'),
            content: Material(
              color: Colors.transparent,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  ListTile(
                    dense: true,
                    title: const Text('Google', style: TextStyle(fontSize: 13)),
                    subtitle: const Text(
                      'غير مربوط — بيحتاج تفعيل من إعدادات حساب المطوّر',
                      style: TextStyle(fontSize: 11),
                    ),
                    trailing: const Icon(CupertinoIcons.link, size: 16),
                    onTap: () {
                      Navigator.pop(ctx);
                      showCupertinoDialog(
                        context: context,
                        builder: (d) => CupertinoAlertDialog(
                          title: const Text('ربط Google'),
                          content: const Text(
                            'ربط Google و Facebook محتاج إعداد حسابات المطوّر (Google Cloud و Meta) الأول، وبعدها هيشتغل الربط من هنا مباشرة.',
                          ),
                          actions: [
                            CupertinoDialogAction(
                              onPressed: () => Navigator.pop(d),
                              child: const Text('حسنًا'),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
                  ListTile(
                    dense: true,
                    title:
                        const Text('Facebook', style: TextStyle(fontSize: 13)),
                    subtitle: const Text(
                      'غير مربوط — بيحتاج تفعيل من إعدادات حساب المطوّر',
                      style: TextStyle(fontSize: 11),
                    ),
                    trailing: const Icon(CupertinoIcons.link, size: 16),
                    onTap: () {
                      Navigator.pop(ctx);
                      showCupertinoDialog(
                        context: context,
                        builder: (d) => CupertinoAlertDialog(
                          title: const Text('ربط Facebook'),
                          content: const Text(
                            'ربط Google و Facebook محتاج إعداد حسابات المطوّر (Google Cloud و Meta) الأول، وبعدها هيشتغل الربط من هنا مباشرة.',
                          ),
                          actions: [
                            CupertinoDialogAction(
                              onPressed: () => Navigator.pop(d),
                              child: const Text('حسنًا'),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
                  ListTile(
                    dense: true,
                    title: const Text('رقم الهاتف (OTP)',
                        style: TextStyle(fontSize: 13)),
                    subtitle: Text(
                      phoneLinked
                          ? 'مربوط مع حسابك الحالي'
                          : 'بيترابط تلقائيًا لما تسجل دخولك برقم تليفونك',
                      style: const TextStyle(fontSize: 11),
                    ),
                    trailing: Icon(
                      phoneLinked
                          ? CupertinoIcons.checkmark_circle_fill
                          : CupertinoIcons.circle,
                      size: 18,
                      color:
                          phoneLinked ? const Color(0xFF34C759) : Colors.grey,
                    ),
                  ),
                ],
              ),
            ),
            actions: [
              CupertinoDialogAction(
                  onPressed: () => Navigator.pop(ctx), child: const Text('تم')),
            ],
          );
        },
      ),
    );
  }

  void _confirmResetDialog(BuildContext context, WidgetRef ref) {
    showCupertinoDialog(
      context: context,
      builder: (ctx) => CupertinoAlertDialog(
        title: const Text('تأكيد مسح البيانات'),
        content: const Text(
            'هل أنت متأكد من مسح كافة المعاملات والمواعيد والبدء من جديد؟'),
        actions: [
          CupertinoDialogAction(
              onPressed: () => Navigator.pop(ctx), child: const Text('إلغاء')),
          CupertinoDialogAction(
            isDestructiveAction: true,
            onPressed: () {
              ref.read(fekraProvider.notifier).resetAppData();
              Navigator.pop(ctx);
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('تمت إعادة ضبط البيانات بنجاح')),
              );
            },
            child: const Text('مسح الكل'),
          ),
        ],
      ),
    );
  }

  void _selectThemeDialog(BuildContext context, WidgetRef ref) {
    final s = ref.read(fekraProvider).settings;
    showCupertinoModalPopup(
      context: context,
      builder: (ctx) => CupertinoActionSheet(
        title: const Text('اختر مظهر التطبيق'),
        actions: [
          CupertinoActionSheetAction(
            onPressed: () {
              ref
                  .read(fekraProvider.notifier)
                  .updateSettings(s.copyWith(themeMode: 'light'));
              Navigator.pop(ctx);
            },
            child: const Text('الوضع الفاتح (Soft UI)'),
          ),
          CupertinoActionSheetAction(
            onPressed: () {
              ref
                  .read(fekraProvider.notifier)
                  .updateSettings(s.copyWith(themeMode: 'dark'));
              Navigator.pop(ctx);
            },
            child: const Text('الوضع الداكن (Dark Mode)'),
          ),
          CupertinoActionSheetAction(
            onPressed: () {
              ref
                  .read(fekraProvider.notifier)
                  .updateSettings(s.copyWith(themeMode: 'system'));
              Navigator.pop(ctx);
            },
            child: const Text('اتباع نظام الهاتف'),
          ),
        ],
        cancelButton: CupertinoActionSheetAction(
          onPressed: () => Navigator.pop(ctx),
          child: const Text('إلغاء'),
        ),
      ),
    );
  }

  void _aboutDialog(BuildContext context) {
    showCupertinoDialog(
      barrierDismissible: true,
      context: context,
      builder: (ctx) => CupertinoAlertDialog(
        title: const Text('فكرة، Fekra OS'),
        content: Material(
          color: Colors.transparent,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const SizedBox(height: 8),
              GestureDetector(
                onTap: () {
                  _handleVersionTap(context);
                },
                behavior: HitTestBehavior.opaque,
                child: const Padding(
                  padding: EdgeInsets.all(4.0),
                  child: Text(
                    'الإصدار $kAppVersion',
                    style: TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 13,
                        fontFamily: 'Cairo'),
                  ),
                ),
              ),
              const SizedBox(height: 8),
              const Text(
                'سياسة الخصوصية: بياناتك المالية وإشعارات البنوك التي تختارها يتم تحليلها محلياً على جهازك، ولا يصل لخوادمنا سوى ما تزامنه أنت سحابياً.',
                style: TextStyle(fontSize: 12, fontFamily: 'Cairo'),
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
        actions: [
          CupertinoDialogAction(
            isDefaultAction: true,
            onPressed: () => Navigator.pop(ctx),
            child: const Text('حسناً'),
          ),
        ],
      ),
    );
  }

  void _billRoundingDialog(BuildContext context, WidgetRef ref) {
    final s = ref.read(fekraProvider).settings;
    int rounding = s.billSplitRounding;
    showCupertinoDialog(
      barrierDismissible: true,
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setState) => CupertinoAlertDialog(
          title: const Text('تقريب تقسيم الفواتير'),
          content: Material(
            color: Colors.transparent,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const SizedBox(height: 8),
                const Text(
                  'تسهيل المحاسبة مع الأصدقاء بتقريب الكسور (مثلاً 133.33 إلى 135):',
                  style: TextStyle(fontSize: 12),
                ),
                const SizedBox(height: 10),
                CupertinoSlidingSegmentedControl<int>(
                  groupValue: rounding,
                  children: const {
                    0: Text('بدون'),
                    5: Text('أقرب 5'),
                    10: Text('أقرب 10'),
                  },
                  onValueChanged: (v) => setState(() => rounding = v ?? 5),
                ),
              ],
            ),
          ),
          actions: [
            CupertinoDialogAction(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('إلغاء')),
            CupertinoDialogAction(
              isDefaultAction: true,
              onPressed: () {
                ref
                    .read(fekraProvider.notifier)
                    .updateSettings(s.copyWith(billSplitRounding: rounding));
                Navigator.pop(ctx);
              },
              child: const Text('حفظ'),
            ),
          ],
        ),
      ),
    );
  }

  /// Enable/disable the bank notification reader. Enabling shows the
  /// prominent disclosure (required by Play) and opens the system's
  /// notification-access screen when the listener is not granted yet.
  Future<void> _toggleBankReader(
      BuildContext context, WidgetRef ref, bool enable) async {
    final notifier = ref.read(fekraProvider.notifier);
    final s = ref.read(fekraProvider).settings;
    if (!enable) {
      notifier.updateSettings(s.copyWith(smsAutoSync: false));
      await BankNotificationService.syncWatchedPackages(const []);
      return;
    }
    showCupertinoDialog(
      context: context,
      builder: (ctx) => CupertinoAlertDialog(
        title: const Text('قارئ إشعارات البنك والمحافظ'),
        content: const Text(
          'فكرة هيقرأ إشعارات تطبيقات البنوك والمحافظ اللي بتختارها بس، وهيحللها على جهازك محلياً عشان يقترح عليك تسجيل العمليات. النص الخام مش بيطلع من تليفونك أبداً، ومفيش عملية بتتسجل غير بعد ما تؤكدها بنفسك.',
        ),
        actions: [
          CupertinoDialogAction(
            child: const Text('إلغاء'),
            onPressed: () => Navigator.pop(ctx),
          ),
          CupertinoDialogAction(
            isDefaultAction: true,
            child: const Text('موافق'),
            onPressed: () async {
              Navigator.pop(ctx);
              notifier.updateSettings(s.copyWith(smsAutoSync: true));
              await BankNotificationService.syncWatchedPackages(s.allowedBanks);
              final granted = await BankNotificationService.isListenerEnabled();
              if (!granted) {
                await BankNotificationService.openListenerSettings();
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text(
                          'فعّل فكرة من قائمة الوصول للإشعارات اللي هتفتح دلوقتي'),
                    ),
                  );
                }
              }
            },
          ),
        ],
      ),
    );
  }

  void _smsDiagnosticsDialog(BuildContext context, WidgetRef ref) {
    final pasteCtrl = TextEditingController();
    bool? listenerOn;
    var requested = false;
    showCupertinoDialog(
      barrierDismissible: true,
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setState) {
          if (!requested) {
            requested = true;
            BankNotificationService.isListenerEnabled().then((v) {
              if (ctx.mounted) setState(() => listenerOn = v);
            });
          }
          final s = ref.watch(fekraProvider).settings;
          return CupertinoAlertDialog(
            title: const Text('تشخيص قارئ الإشعارات'),
            content: Material(
              color: Colors.transparent,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    listenerOn == null
                        ? 'بيفحص حالة الإذن...'
                        : listenerOn == true
                            ? 'إذن الوصول للإشعارات: مفعّل ✅\nالبنوك المختارة: ${s.allowedBanks.join("، ")}'
                            : 'إذن الوصول للإشعارات: غير مفعّل ⚠️\nافتح إعدادات الهاتف وفعّل فكرة من قائمة الوصول للإشعارات.',
                    style: const TextStyle(fontSize: 13, height: 1.5),
                  ),
                  const SizedBox(height: 10),
                  CupertinoTextField(
                    controller: pasteCtrl,
                    placeholder: 'الصق نص إشعار بنكي هنا للتجربة',
                    maxLines: 3,
                  ),
                ],
              ),
            ),
            actions: [
              if (listenerOn == false)
                CupertinoDialogAction(
                  onPressed: () async {
                    await BankNotificationService.openListenerSettings();
                  },
                  child: const Text('فتح إعدادات الإشعارات'),
                ),
              CupertinoDialogAction(
                onPressed: () {
                  final parsed = BankNotificationService.parse(pasteCtrl.text);
                  if (parsed == null) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                          content: Text('النص ده مش شبه إشعار عملية بنكية')),
                    );
                  } else {
                    Navigator.pop(ctx);
                    BankTxConfirmSheet.show(context, parsed,
                        sourceApp: 'نص ملصوق');
                  }
                },
                child: const Text('تحليل النص'),
              ),
              CupertinoDialogAction(
                isDefaultAction: true,
                onPressed: () => Navigator.pop(ctx),
                child: const Text('إغلاق'),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  final String text;
  const _SectionTitle(this.text);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 18, 8, 6),
      child: Text(
        text,
        style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w700,
            color: Theme.of(context).colorScheme.onSurfaceVariant),
      ),
    );
  }
}

class _SettingsGroup extends StatelessWidget {
  final List<Widget> children;
  const _SettingsGroup({required this.children});

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        children: [
          for (int i = 0; i < children.length; i++) ...[
            if (i > 0)
              Divider(
                  height: 1,
                  indent: 56,
                  color: Theme.of(context).colorScheme.outlineVariant),
            children[i],
          ],
        ],
      ),
    );
  }
}

class _SettingsTile extends StatelessWidget {
  final IconData icon;
  final Color iconBg;
  final String title;
  final String? subtitle;
  final Color? titleColor;
  final VoidCallback onTap;

  const _SettingsTile({
    required this.icon,
    required this.iconBg,
    required this.title,
    this.subtitle,
    this.titleColor,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(18),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        child: Row(
          children: [
            Container(
              width: 32,
              height: 32,
              decoration: BoxDecoration(
                  color: iconBg, borderRadius: BorderRadius.circular(8)),
              child: Icon(icon, color: Colors.white, size: 17),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: TextStyle(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w600,
                        color: titleColor ?? theme.colorScheme.onSurface),
                  ),
                  if (subtitle != null)
                    Text(
                      subtitle!,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                          fontSize: 11.5,
                          color: theme.colorScheme.onSurfaceVariant),
                    ),
                ],
              ),
            ),
            Icon(CupertinoIcons.chevron_back,
                size: 16, color: theme.colorScheme.onSurfaceVariant),
          ],
        ),
      ),
    );
  }
}

class _SwitchTile extends StatelessWidget {
  final IconData icon;
  final Color iconBg;
  final String title;
  final String? subtitle;
  final bool value;
  final ValueChanged<bool> onChanged;
  final VoidCallback? onTap;

  const _SwitchTile({
    required this.icon,
    required this.iconBg,
    required this.title,
    this.subtitle,
    required this.value,
    required this.onChanged,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return InkWell(
      onTap: onTap ?? () => onChanged(!value),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        child: Row(
          children: [
            Container(
              width: 32,
              height: 32,
              decoration: BoxDecoration(
                  color: iconBg, borderRadius: BorderRadius.circular(8)),
              child: Icon(icon, color: Colors.white, size: 17),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title,
                      style: TextStyle(
                          fontSize: 14.5,
                          fontWeight: FontWeight.w600,
                          color: theme.colorScheme.onSurface)),
                  if (subtitle != null)
                    Text(
                      subtitle!,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                          fontSize: 11.5,
                          color: theme.colorScheme.onSurfaceVariant),
                    ),
                ],
              ),
            ),
            CupertinoSwitch(
              value: value,
              activeTrackColor: const Color(0xFF34C759),
              onChanged: onChanged,
            ),
          ],
        ),
      ),
    );
  }
}

class _FloatingAvatarSwitch extends StatefulWidget {
  const _FloatingAvatarSwitch();

  @override
  State<_FloatingAvatarSwitch> createState() => _FloatingAvatarSwitchState();
}

class _FloatingAvatarSwitchState extends State<_FloatingAvatarSwitch> {
  bool _on = false;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    FloatingAvatarService.isEnabled().then((v) {
      if (mounted) setState(() => _on = v);
    });
  }

  Future<void> _toggle(bool v) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      if (v) {
        final ok = await showDialog<bool>(
          context: context,
          builder: (ctx) => AlertDialog(
            title: const Text('الأفاتار العائم'),
            content: const Text(
              'هتظهر فقاعة فيها الأفاتار فوق أي تطبيق، تدوس عليها وتدردش مع المساعد من غير ما تفتح التطبيق.\n\n'
              'محتاج إذن الظهور فوق التطبيقات من إعدادات الموبايل. هنفتحهالك دلوقتي.',
            ),
            actions: [
              TextButton(
                  onPressed: () => Navigator.pop(ctx, false),
                  child: const Text('لاحقًا')),
              FilledButton(
                  onPressed: () => Navigator.pop(ctx, true),
                  child: const Text('تمام، كمّل')),
            ],
          ),
        );
        if (ok != true) return;
        final r = await FloatingAvatarService.enable();
        if (!mounted) return;
        if (r == FloatingEnableResult.enabled) {
          setState(() => _on = true);
          final state = ProviderScope.containerOf(context).read(fekraProvider);
          await FloatingAvatarService.syncContext(state);
          if (!mounted) return;
          await _batteryHelp();
        } else {
          ScaffoldMessenger.of(context).showSnackBar(SnackBar(
            content: Text(r == FloatingEnableResult.permissionDenied
                ? 'من غير إذن الظهور فوق التطبيقات الفقاعة مش هتشتغل.'
                : 'معرفتش أشغّل الفقاعة. جرّب تاني.'),
          ));
        }
      } else {
        await FloatingAvatarService.disable();
        if (mounted) setState(() => _on = false);
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _batteryHelp() async {
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('عشان الفقاعة متختفيش'),
        content: const Text(
          'موبايلات Infinix وأمثالها بتقفل التطبيقات في الخلفية. عشان الفقاعة تفضل شغالة:\n'
          '١. استثني التطبيق من توفير البطارية (الزرار تحت).\n'
          '٢. فعّل التشغيل التلقائي / Autostart للتطبيق من إدارة الهاتف.\n'
          '٣. اقفل التطبيق في قائمة الأخيرة بقفل 🔒 لو متاح.',
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx), child: const Text('تمام')),
          FilledButton(
            onPressed: () async {
              Navigator.pop(ctx);
              await PlatformSettings.openBatterySettings();
            },
            child: const Text('افتح إعدادات البطارية'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return _SwitchTile(
      icon: CupertinoIcons.sparkles,
      iconBg: const Color(0xFF8B5CF6),
      title: 'الأفاتار العائم',
      subtitle: 'فقاعة فوق أي تطبيق للدردشة مع المساعد',
      value: _on,
      onChanged: _toggle,
      onTap: _on ? _batteryHelp : null,
    );
  }
}

/// الشيت المخفي اللي بيفتح بـ7 ضغطات على سطر الإصدار، وللمالك بس.
class HiddenToolsSheet extends StatelessWidget {
  const HiddenToolsSheet({
    super.key,
    required this.onNotificationDiagnostics,
    required this.onReaderDiagnostics,
    required this.onOwnerPanel,
  });

  final VoidCallback onNotificationDiagnostics;
  final VoidCallback onReaderDiagnostics;
  final VoidCallback onOwnerPanel;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Padding(
            padding: EdgeInsets.fromLTRB(20, 4, 20, 10),
            child: Text(
              'أدوات المالك',
              style: TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.bold,
                  fontFamily: 'Cairo'),
            ),
          ),
          _SettingsTile(
            icon: CupertinoIcons.bell_fill,
            iconBg: const Color(0xFF8E8E93),
            title: 'تشخيص التنبيهات',
            subtitle: 'ليه التنبيهات مش بتوصل؟ كل حاجة على شاشة واحدة',
            onTap: onNotificationDiagnostics,
          ),
          _SettingsTile(
            icon: CupertinoIcons.checkmark_shield_fill,
            iconBg: const Color(0xFF34C759),
            title: 'تشخيص قارئ الإشعارات',
            subtitle: 'فحص إذن الوصول للإشعارات وتجربة التحليل بلصق نص',
            onTap: onReaderDiagnostics,
          ),
          _SettingsTile(
            icon: CupertinoIcons.person_badge_plus,
            iconBg: const Color(0xFF5856D6),
            title: 'لوحة المالك',
            subtitle: 'المستخدمين والاشتراكات وتذاكر الدعم',
            onTap: onOwnerPanel,
          ),
          const SizedBox(height: 8),
          Text(
            'الإصدار $kAppVersion (Build $kBuildLabel)',
            style: TextStyle(
              fontSize: 11,
              fontFamily: 'Cairo',
              color: theme.colorScheme.onSurfaceVariant.withValues(alpha: 0.6),
            ),
          ),
          const SizedBox(height: 12),
        ],
      ),
    );
  }
}
