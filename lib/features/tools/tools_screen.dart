import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../providers/fekra_provider.dart';
import '../azkar/azkar_screen.dart';
import '../cycle/cycle_screen.dart';
import '../daily_money/screens/daily_money_screen.dart';
import '../dated/dated_models.dart';
import '../dated/dated_screen.dart';
import '../fasting/fasting_screen.dart';
import '../health/health_models.dart';
import '../health/water_weight_screen.dart';
import '../medications/screens/medications_screen.dart';
import '../muslim/views/quran_wird_screen.dart';
import '../prices/prices_screen.dart';
import '../screen_time/screen_time_screen.dart';
import '../shared_list/shared_list_screen.dart';
import '../study_planner/study_today_screen.dart';

/// الأدوات: الـ١٤ شاشة في شبكة واحدة، بتتفتح بدوسة واحدة من الرئيسية.
class ToolsScreen extends ConsumerWidget {
  const ToolsScreen({super.key, this.clock});

  final DateTime Function()? clock;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final state = ref.watch(fekraProvider);
    final now = (clock ?? DateTime.now)();

    void open(Widget screen) => Navigator.of(context)
        .push(MaterialPageRoute(builder: (_) => screen));

    final tools = <_Tool>[
      _Tool(
        title: 'ورد القرآن',
        status: '${state.quranWird.pagesRead} من 604 صفحة',
        icon: CupertinoIcons.book_fill,
        color: const Color(0xFF30B0C7),
        onTap: () => open(const QuranWirdScreen()),
      ),
      _Tool(
        title: 'الدوا',
        status: state.medications.active.isEmpty
            ? 'مفيش دوا مسجل'
            : '${state.medications.active.length} دوا، ${state.medications.dosesOn(now).length} جرعة',
        icon: CupertinoIcons.bandage,
        color: const Color(0xFFFF3B30),
        onTap: () => open(const MedicationsScreen()),
      ),
      _Tool(
        title: 'فلوس النهاردة',
        status: '${DailyMoneyScreen.money(state.dailyMoneyPlan.perDay, state.profile.currency)} النهاردة',
        icon: CupertinoIcons.money_dollar_circle,
        color: const Color(0xFF34C759),
        onTap: () => open(const DailyMoneyScreen()),
      ),
      _Tool(
        title: 'مذاكرة النهاردة',
        status: state.exams.isEmpty
            ? 'مفيش امتحانات'
            : '${state.exams.length} امتحان',
        icon: CupertinoIcons.book,
        color: const Color(0xFF5856D6),
        onTap: () => open(const StudyTodayScreen()),
      ),
      // الدورة الشهرية مخفية لحد ما المستخدم يفعّلها من الإعدادات.
      if (state.settings.cycleTrackingEnabled)
        _Tool(
          title: 'الدورة الشهرية',
          status: state.cycle == null
              ? 'متابعة على الجهاز'
              : 'يوم ${state.cycle!.dayOfCycle(now)}',
          icon: CupertinoIcons.calendar,
          color: const Color(0xFFE91E63),
          onTap: () => open(const CycleScreen()),
        ),
      _Tool(
        title: 'الأذكار',
        status: 'الصباح والمساء',
        icon: CupertinoIcons.sun_max,
        color: const Color(0xFFFF9500),
        onTap: () => open(const AzkarScreen()),
      ),
      _Tool(
        title: 'وقت الشاشة',
        status: 'وقت الموبايل النهاردة',
        icon: CupertinoIcons.device_phone_portrait,
        color: const Color(0xFF8E8E93),
        onTap: () => open(const ScreenTimeScreen()),
      ),
      _Tool(
        title: 'المية والوزن',
        status:
            '${state.water.today(now)} من ${WaterLog.goalFor(state.weight.latest)} مل',
        icon: CupertinoIcons.drop,
        color: const Color(0xFF32ADE6),
        onTap: () => open(const WaterWeightScreen()),
      ),
      _Tool(
        title: 'الفواتير',
        status: '${state.dated.dueSoon(DatedKind.bill, now).length} مستحق الأسبوع ده',
        icon: CupertinoIcons.doc_text,
        color: const Color(0xFFFF9500),
        onTap: () => open(const DatedScreen(kind: DatedKind.bill)),
      ),
      _Tool(
        title: 'صلاحية الأوراق',
        status:
            '${state.dated.dueSoon(DatedKind.document, now, days: 60).length} ورق خلال شهرين',
        icon: CupertinoIcons.creditcard,
        color: const Color(0xFF5856D6),
        onTap: () => open(const DatedScreen(kind: DatedKind.document)),
      ),
      _Tool(
        title: 'المناسبات',
        status:
            '${state.dated.dueSoon(DatedKind.occasion, now, days: 30).length} مناسبة خلال شهر',
        icon: CupertinoIcons.gift,
        color: const Color(0xFFE91E63),
        onTap: () => open(const DatedScreen(kind: DatedKind.occasion)),
      ),
      _Tool(
        title: 'الصيام',
        status: state.fasting.qadaLeft > 0
            ? 'عليك ${state.fasting.qadaLeft} يوم قضاء'
            : 'الاثنين والخميس',
        icon: CupertinoIcons.moon_stars,
        color: const Color(0xFF5856D6),
        onTap: () => open(const FastingScreen()),
      ),
      _Tool(
        title: 'قايمة المشتريات',
        status: 'مشتركة بكود',
        icon: CupertinoIcons.cart,
        color: const Color(0xFF34C759),
        onTap: () => open(const SharedListScreen()),
      ),
      _Tool(
        title: 'الذهب والدولار',
        status: 'أسعار النهاردة',
        icon: CupertinoIcons.money_dollar_circle,
        color: const Color(0xFFFF9500),
        onTap: () => open(const PricesScreen()),
      ),
    ];

    return Scaffold(
      appBar: AppBar(
        title: const Text('الأدوات'),
        leadingWidth: 104,
        // زرار رجوع زي شاشة الإعدادات بالظبط.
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
          child: GridView.builder(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
            physics: const BouncingScrollPhysics(),
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 2,
              mainAxisSpacing: 12,
              crossAxisSpacing: 12,
              childAspectRatio: 1.45,
            ),
            itemCount: tools.length,
            itemBuilder: (context, i) => _ToolCard(tool: tools[i], theme: theme),
          ),
        ),
      ),
    );
  }
}

/// أداة واحدة: أيقونة بلونها، الاسم، وسطر حالة قصير.
class _Tool {
  final String title;
  final String status;
  final IconData icon;
  final Color color;
  final VoidCallback onTap;

  const _Tool({
    required this.title,
    required this.status,
    required this.icon,
    required this.color,
    required this.onTap,
  });
}

class _ToolCard extends StatelessWidget {
  const _ToolCard({required this.tool, required this.theme});

  final _Tool tool;
  final ThemeData theme;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: theme.colorScheme.surface,
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: tool.onTap,
        child: Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: theme.colorScheme.outlineVariant),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  color: tool.color,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(tool.icon, color: Colors.white, size: 19),
              ),
              const Spacer(),
              Text(
                tool.title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 2),
              Text(
                tool.status,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 11, color: theme.colorScheme.onSurfaceVariant),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
