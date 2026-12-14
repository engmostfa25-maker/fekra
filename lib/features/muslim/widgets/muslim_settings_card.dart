import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart' hide TextDirection;
import '../models/muslim_settings_model.dart';
import '../providers/muslim_provider.dart';
import 'location_confirm.dart';
import '../services/adhan_service.dart';

class MuslimSettingsCard extends ConsumerStatefulWidget {
  const MuslimSettingsCard({Key? key}) : super(key: key);

  @override
  ConsumerState<MuslimSettingsCard> createState() => _MuslimSettingsCardState();
}

class _MuslimSettingsCardState extends ConsumerState<MuslimSettingsCard> {
  bool _isLocating = false;

  /// القسم مطوي افتراضيًا في كل مرة تفتح فيها الإعدادات (مش بنحفظ الحالة).
  bool _expanded = false;

  @override
  Widget build(BuildContext context) {
    final settings = ref.watch(muslimSettingsProvider);
    final notifier = ref.read(muslimSettingsProvider.notifier);
    final todayPrayers = ref.watch(todayPrayersProvider);
    final nextPrayer = ref.watch(nextPrayerProvider);
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(
          color: settings.isEnabled ? const Color(0xFF10B981).withValues(alpha: 0.35) : theme.colorScheme.outlineVariant,
          width: settings.isEnabled ? 1.5 : 1.0,
        ),
        boxShadow: [
          BoxShadow(
            color: settings.isEnabled
                ? const Color(0xFF10B981).withValues(alpha: 0.08)
                : Colors.black.withValues(alpha: isDark ? 0.2 : 0.03),
            blurRadius: 14,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(22),
        // خط احتياطي لاتيني لكل نصوص الكارت: أسماء المدن فيها أقواس، وفيه
        // أزرار بحروف إنجليزية، والخط العربي مش لازم يكون فيه الحروف دي.
        child: DefaultTextStyle.merge(
          style: const TextStyle(fontFamilyFallback: ['Roboto']),
          child: Column(
          children: [
            // Master Header Switch
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
              color: settings.isEnabled
                  ? (isDark ? const Color(0xFF142921) : const Color(0xFFF0FDF4))
                  : theme.colorScheme.surface,
              child: Row(
                children: [
                  // الدوسة على الهيدر (غير السويتش) بتفتح وتقفل.
                  Expanded(
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: settings.isEnabled
                          ? () => setState(() => _expanded = !_expanded)
                          : null,
                      child: Row(
                        children: [
                  Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: settings.isEnabled ? const Color(0xFF10B981) : theme.colorScheme.surfaceContainerHighest,
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      CupertinoIcons.moon_fill,
                      color: settings.isEnabled ? Colors.white : theme.colorScheme.onSurfaceVariant,
                      size: 22,
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Flexible(
                              child: Text(
                                'المسلم',
                                style: TextStyle(
                                  fontFamily: 'Cairo',
                                  fontWeight: FontWeight.w800,
                                  fontSize: 15.5,
                                  color: theme.colorScheme.onSurface,
                                ),
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            const SizedBox(width: 8),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                              decoration: BoxDecoration(
                                color: settings.isEnabled
                                    ? const Color(0xFF10B981).withValues(alpha: 0.15)
                                    : theme.colorScheme.surfaceContainerHighest,
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Text(
                                settings.isEnabled ? 'مفعل' : 'مقفول',
                                style: TextStyle(
                                  color: settings.isEnabled
                                      ? const Color(0xFF047857)
                                      : theme.colorScheme.onSurfaceVariant,
                                  fontSize: 11,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'حساب مواقيت الصلاة بدون إنترنت وجدولة اليوم حولها',
                          style: TextStyle(fontSize: 11.5, color: theme.colorScheme.onSurfaceVariant),
                        ),
                      ],
                    ),
                  ),
                        ],
                      ),
                    ),
                  ),
                  if (settings.isEnabled)
                    Padding(
                      padding: const EdgeInsets.only(right: 4),
                      child: GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: () => setState(() => _expanded = !_expanded),
                        child: AnimatedRotation(
                          turns: _expanded ? 0.5 : 0,
                          duration: const Duration(milliseconds: 180),
                          child: Icon(
                            CupertinoIcons.chevron_down,
                            size: 16,
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ),
                    ),
                  const SizedBox(width: 6),
                  CupertinoSwitch(
                    value: settings.isEnabled,
                    activeTrackColor: const Color(0xFF10B981),
                    onChanged: (val) async {
                      await notifier.toggleMuslimMode(val);
                      if (val && mounted && !settings.locationConfirmed) {
                        await showLocationConfirm(context, notifier);
                      }
                      if (val && mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text('تم تفعيل وضع المسلم ومواقيت الصلاة الفلكية بنجاح'),
                            duration: Duration(seconds: 2),
                          ),
                        );
                      }
                    },
                  ),
                ],
              ),
            ),

            // التفاصيل مخفية لحد ما المستخدم يفتح القسم.
            if (settings.isEnabled && _expanded) ...[
              Divider(height: 1, color: theme.colorScheme.outlineVariant),
              Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // Location & City Selector Row
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: theme.colorScheme.surfaceContainerHighest,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: theme.colorScheme.outlineVariant),
                      ),
                      child: Column(
                        children: [
                          Row(
                            children: [
                              const Icon(CupertinoIcons.location_solid, color: Color(0xFF10B981), size: 20),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text('المدينة والموقع المعتمد:', style: TextStyle(fontSize: 11, color: theme.colorScheme.onSurfaceVariant)),
                                    Text(
                                      settings.cityName,
                                      style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13.5, color: theme.colorScheme.onSurface),
                                    ),
                                    Text(
                                      !settings.locationConfirmed
                                          ? 'لسه ما أكدتش موقعك: المستخدم دلوقتي هو الافتراضي'
                                          : (settings.locationSource == 'manual'
                                              ? 'مدينة اخترتها بإيدك'
                                              : 'من موقع الموبايل (GPS)'),
                                      style: TextStyle(
                                        fontSize: 10.5,
                                        color: settings.locationConfirmed
                                            ? theme.colorScheme.onSurfaceVariant
                                            : const Color(0xFFB45309),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              // GPS button
                              CupertinoButton(
                                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                                color: isDark ? const Color(0xFF1F4436) : const Color(0xFFE8F5E9),
                                borderRadius: BorderRadius.circular(12),
                                minSize: 0,
                                onPressed: _isLocating
                                    ? null
                                    : () async {
                                        setState(() => _isLocating = true);
                                        final success = await notifier.detectAndApplyLocation();
                                        if (success) await notifier.confirmLocation();
                                        if (mounted) {
                                          setState(() => _isLocating = false);
                                          ScaffoldMessenger.of(context).showSnackBar(
                                            SnackBar(
                                              content: Text(success ? 'تم تحديد موقعك بدقة بنجاح' : 'تعذر الوصول للموقع، تم الإبقاء على المدينة المحددة.'),
                                            ),
                                          );
                                        }
                                      },
                                // أيقونة بس من غير كلمة GPS: الكلمة كانت بتطلع
                                // مستطيل أخضر فاضي لأن خط الواجهة مش فيه حروفها.
                                child: _isLocating
                                    ? const SizedBox(
                                        width: 16,
                                        height: 16,
                                        child: CircularProgressIndicator(strokeWidth: 2))
                                    : Tooltip(
                                        message: 'حدّد موقعي بالـGPS',
                                        child: Icon(
                                          CupertinoIcons.location_fill,
                                          size: 16,
                                          color: isDark
                                              ? const Color(0xFF34D399)
                                              : const Color(0xFF047857),
                                        ),
                                      ),
                              ),
                              const SizedBox(width: 6),
                              // City Picker button
                              CupertinoButton(
                                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                                color: theme.colorScheme.surface,
                                borderRadius: BorderRadius.circular(12),
                                minSize: 0,
                                onPressed: () => _showCityPicker(context, notifier),
                                child: Text(
                                  'تغيير',
                                  style: TextStyle(
                                      color: theme.colorScheme.onSurface,
                                      fontSize: 11,
                                      fontWeight: FontWeight.w600,
                                      fontFamily: 'Cairo',
                                      fontFamilyFallback: const ['Roboto']),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),

                    // Calculation Method Selector
                    GestureDetector(
                      onTap: () => _showCalculationMethodPicker(context, settings, notifier),
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                        decoration: BoxDecoration(
                          color: theme.colorScheme.surfaceContainerHighest,
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(color: theme.colorScheme.outlineVariant),
                        ),
                        child: Row(
                          children: [
                            const Icon(CupertinoIcons.waveform_path, color: Color(0xFF6366F1), size: 20),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text('طريقة الحساب الفلكية:', style: TextStyle(fontSize: 11, color: theme.colorScheme.onSurfaceVariant)),
                                  Text(
                                    CalculationMethodOption.getByKey(settings.calculationMethodKey).arabicName,
                                    style: TextStyle(fontWeight: FontWeight.w600, fontSize: 12.5, color: theme.colorScheme.onSurface),
                                  ),
                                ],
                              ),
                            ),
                            Icon(CupertinoIcons.chevron_down, size: 16, color: theme.colorScheme.onSurfaceVariant),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 14),

                    // Sub-toggles
                    _buildSubToggle(
                      title: 'إظهار الصلوات الخمس في مواعيدي',
                      subtitle: 'تثبيت مواقيت الصلاة كفواصل زمنية هادئة تقسم اليوم',
                      value: settings.showPrayersOnTimeline,
                      onChanged: (v) => notifier.updateSettings(settings.copyWith(showPrayersOnTimeline: v)),
                    ),
                    _buildSubToggle(
                      title: 'تنبيهات وإشعارات الأذان',
                      subtitle: 'إشعار وتنبيه هادئ عند حلول موعد كل صلاة',
                      value: settings.enablePrayerNotifications,
                      onChanged: (v) => notifier.updateSettings(settings.copyWith(enablePrayerNotifications: v)),
                    ),
                    _buildSubToggle(
                      title: 'الأذان صوت كامل وقت الصلاة',
                      subtitle: 'بيشتغل والتطبيق مقفول والموبايل مقفول، وشاشة فيها زرار وقف الأذان',
                      value: settings.enableAdhanSound,
                      onChanged: (v) => notifier.updateSettings(settings.copyWith(enableAdhanSound: v)),
                    ),
                    if (settings.enableAdhanSound) ...[
                      _buildSubToggle(
                        title: 'الأذان يحترم وضع السايلنت',
                        subtitle: 'مقفول = الأذان بيشتغل حتى لو الموبايل سايلنت، زي معظم تطبيقات الأذان',
                        value: settings.adhanRespectSilent,
                        onChanged: (v) {
                          notifier.updateSettings(settings.copyWith(adhanRespectSilent: v));
                          AdhanAudioService.setRespectSilent(v);
                        },
                      ),
                      Align(
                        alignment: AlignmentDirectional.centerStart,
                        child: CupertinoButton(
                          padding: EdgeInsets.zero,
                          minSize: 0,
                          onPressed: () => AdhanAudioService.preview(prayerName: 'الأذان'),
                          child: const Text(
                            'اسمع الأذان دلوقتي',
                            style: TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w700,
                                fontFamily: 'Cairo',
                                fontFamilyFallback: const ['Roboto']),
                          ),
                        ),
                      ),
                    ],
                    const SizedBox(height: 10),
                    const AdhanHealthCard(),
                    _buildSubToggle(
                      title: 'حماية المواعيد من التعارض مع الصلاة (15 دقيقة)',
                      subtitle: 'تنبيهك قبل جدولة أي حصة أو ميعاد يتداخل مع وقت الفريضة',
                      value: settings.enableConflictProtection,
                      onChanged: (v) => notifier.updateSettings(settings.copyWith(enableConflictProtection: v)),
                    ),
                    const SizedBox(height: 14),

                    // Live Today's Prayers Card
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        gradient: isDark
                            ? const LinearGradient(
                                colors: [Color(0xFF0F291E), Color(0xFF143D2D)],
                                begin: Alignment.topLeft,
                                end: Alignment.bottomRight,
                              )
                            : const LinearGradient(
                                colors: [Color(0xFFE8F5E9), Color(0xFFC8E6C9)],
                                begin: Alignment.topLeft,
                                end: Alignment.bottomRight,
                              ),
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(color: isDark ? const Color(0xFF1F5C43) : const Color(0xFFA5D6A7)),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Row(
                                children: [
                                  Icon(CupertinoIcons.clock_fill, color: isDark ? const Color(0xFF34D399) : const Color(0xFF2E7D32), size: 18),
                                  const SizedBox(width: 6),
                                  Text(
                                    'مواقيت صلوات اليوم',
                                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13.5, color: isDark ? const Color(0xFF34D399) : const Color(0xFF1B5E20)),
                                  ),
                                ],
                              ),
                              if (nextPrayer != null)
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                  decoration: BoxDecoration(
                                    color: const Color(0xFF1B5E20),
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  child: Text(
                                    'القادمة: ${nextPrayer.arabicName}',
                                    style: const TextStyle(color: Colors.white, fontSize: 10.5, fontWeight: FontWeight.bold),
                                  ),
                                ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: todayPrayers.mandatoryPrayers.map((p) {
                              final isNext = nextPrayer?.key == p.key;
                              return Expanded(
                                child: Container(
                                  margin: const EdgeInsets.symmetric(horizontal: 2),
                                  padding: const EdgeInsets.symmetric(vertical: 8),
                                  decoration: BoxDecoration(
                                    color: isNext
                                        ? (isDark ? const Color(0xFF1F5C43) : Colors.white)
                                        : (isDark ? theme.colorScheme.surface : Colors.white.withValues(alpha: 0.6)),
                                    borderRadius: BorderRadius.circular(12),
                                    border: isNext ? Border.all(color: isDark ? const Color(0xFF34D399) : const Color(0xFF2E7D32), width: 1.5) : null,
                                  ),
                                  child: Column(
                                    children: [
                                      Text(
                                        p.arabicName.replaceAll('صلاة ', ''),
                                        style: TextStyle(
                                          fontSize: 11,
                                          fontWeight: isNext ? FontWeight.bold : FontWeight.w600,
                                          color: isNext
                                              ? (isDark ? Colors.white : const Color(0xFF1B5E20))
                                              : theme.colorScheme.onSurface,
                                        ),
                                      ),
                                      const SizedBox(height: 4),
                                      Text(
                                        p.formattedHourMinute,
                                        style: TextStyle(
                                          fontSize: 12,
                                          fontWeight: FontWeight.bold,
                                          color: isNext
                                              ? (isDark ? const Color(0xFF34D399) : const Color(0xFF1B5E20))
                                              : theme.colorScheme.onSurface,
                                        ),
                                      ),
                                      Text(
                                        p.formattedPeriod,
                                        style: TextStyle(
                                          fontSize: 9.5,
                                          color: isNext
                                              ? (isDark ? const Color(0xFF6EE7B7) : const Color(0xFF2E7D32))
                                              : theme.colorScheme.onSurfaceVariant,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              );
                            }).toList(),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ],
          ),
        ),
      ),
    );
  }

  Widget _buildSubToggle({
    required String title,
    required String subtitle,
    required bool value,
    required ValueChanged<bool> onChanged,
  }) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13, color: theme.colorScheme.onSurface),
                ),
                Text(
                  subtitle,
                  style: TextStyle(fontSize: 11, color: theme.colorScheme.onSurfaceVariant),
                ),
              ],
            ),
          ),
          CupertinoSwitch(
            value: value,
            activeTrackColor: const Color(0xFF10B981),
            onChanged: onChanged,
          ),
        ],
      ),
    );
  }

  void _showCityPicker(BuildContext context, MuslimNotifier notifier) {
    showCityPickerSheet(context, notifier);
  }

  void _showCalculationMethodPicker(BuildContext context, MuslimSettings settings, MuslimNotifier notifier) {
    final theme = Theme.of(context);
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        return Directionality(
          textDirection: TextDirection.rtl,
          child: Container(
            padding: const EdgeInsets.fromLTRB(18, 12, 18, 24),
            decoration: BoxDecoration(
              color: theme.colorScheme.surface,
              borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: theme.colorScheme.outlineVariant,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                Text(
                  'اختر طريقة الحساب الفلكية المعتمدة:',
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16, color: theme.colorScheme.onSurface),
                ),
                const SizedBox(height: 12),
                ...CalculationMethodOption.supportedMethods.map((m) {
                  final isSelected = m.key == settings.calculationMethodKey;
                  return ListTile(
                    trailing: isSelected ? const Icon(CupertinoIcons.checkmark_circle_fill, color: Color(0xFF10B981)) : null,
                    title: Text(
                      m.arabicName,
                      style: TextStyle(
                        fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
                        color: isSelected ? const Color(0xFF10B981) : theme.colorScheme.onSurface,
                      ),
                    ),
                    onTap: () {
                      notifier.updateSettings(settings.copyWith(calculationMethodKey: m.key));
                      Navigator.pop(ctx);
                    },
                  );
                }),
              ],
            ),
          ),
        );
      },
    );
  }
}

/// ليه الأذان ممكن مبيشتغلش على الموبايل: إذن المنبهات الدقيقة، إشعارات
/// التطبيق، توفير البطارية، وكام منبه متظبط فعلاً. كل سطر فيه زرار إصلاح.
class AdhanHealthCard extends StatefulWidget {
  const AdhanHealthCard({Key? key}) : super(key: key);

  @override
  State<AdhanHealthCard> createState() => _AdhanHealthCardState();
}

class _AdhanHealthCardState extends State<AdhanHealthCard> {
  AdhanHealth? _health;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final h = await AdhanAudioService.diagnose();
    if (!mounted) return;
    setState(() {
      _health = h;
      _loading = false;
    });
  }

  Future<void> _run(Future<void> Function() action) async {
    await action();
    await Future.delayed(const Duration(milliseconds: 900));
    await _load();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final h = _health;
    if (_loading) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 8),
        child: Text('بنتأكد إن الأذان متظبط...', style: TextStyle(fontSize: 12)),
      );
    }
    if (h == null) return const SizedBox.shrink();

    return Container(
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 6),
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerHighest.withValues(alpha: 0.4),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: h.isHealthy
              ? const Color(0xFF10B981).withValues(alpha: 0.35)
              : const Color(0xFFF59E0B).withValues(alpha: 0.5),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                h.isHealthy ? Icons.check_circle_outline : Icons.error_outline,
                size: 16,
                color: h.isHealthy ? const Color(0xFF10B981) : const Color(0xFFF59E0B),
              ),
              const SizedBox(width: 6),
              Text(
                h.isHealthy ? 'الأذان جاهز' : 'الأذان مش هيشتغل كده',
                style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800),
              ),
            ],
          ),
          const SizedBox(height: 4),
          _row(
            theme,
            ok: h.canExactAlarm,
            title: 'إذن المنبهات الدقيقة',
            okText: 'مسموح',
            badText: 'مقفول، والأذان مش هييجي في ميعاده',
            actionText: 'اسمح',
            onTap: () => _run(AdhanAudioService.requestExactAlarmPermission),
          ),
          _row(
            theme,
            ok: h.notificationsEnabled,
            title: 'إشعارات التطبيق',
            okText: 'شغالة',
            badText: 'مقفولة من إعدادات الموبايل',
            actionText: 'افتح',
            onTap: () => _run(AdhanAudioService.openNotificationSettings),
          ),
          _row(
            theme,
            ok: h.batteryIgnored,
            title: 'توفير البطارية',
            okText: 'مش مقيّد',
            badText: 'مقيّد، وممكن يوقف المنبه',
            actionText: 'اسمح',
            onTap: () => _run(AdhanAudioService.openBatterySettings),
          ),
          _row(
            theme,
            ok: h.armedCount > 0,
            title: 'أذان متظبط على الموبايل',
            okText: h.nextAlarmAt == null
                ? '${h.armedCount} منبه'
                : '${h.armedCount} منبه، أقربها ${DateFormat('d/M HH:mm').format(h.nextAlarmAt!)}',
            badText: 'مفيش ولا منبه متظبط',
            actionText: 'حدّث',
            onTap: _load,
          ),
        ],
      ),
    );
  }

  Widget _row(
    ThemeData theme, {
    required bool ok,
    required String title,
    required String okText,
    required String badText,
    required String actionText,
    required VoidCallback onTap,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Row(
        children: [
          Icon(
            ok ? Icons.check : Icons.close,
            size: 13,
            color: ok ? const Color(0xFF10B981) : const Color(0xFFEF4444),
          ),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              '$title: ${ok ? okText : badText}',
              style: TextStyle(
                fontSize: 11.5,
                color: theme.colorScheme.onSurface.withValues(alpha: 0.8),
              ),
            ),
          ),
          if (!ok)
            CupertinoButton(
              padding: const EdgeInsets.symmetric(horizontal: 6),
              minSize: 0,
              foregroundColor: theme.colorScheme.primary,
              onPressed: onTap,
              child: Text(
                actionText,
                style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700),
              ),
            ),
        ],
      ),
    );
  }
}
