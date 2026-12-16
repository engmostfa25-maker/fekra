import 'package:flutter/cupertino.dart';
import '../features/wallet/widgets/negative_balance_notice.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../models/fekra_models.dart';
import '../providers/fekra_provider.dart';
import '../core/content/stage_vocabulary.dart';
import '../features/profile/profile_completion.dart';
import '../features/profile/profile_intro.dart';
import '../features/profile/widgets/profile_completion_card.dart';
import '../features/profile/widgets/profile_intro_sheet.dart';
import '../features/templates/template_models.dart';
import '../features/templates/widgets/templates_row.dart';
import '../features/templates/widgets/save_template_sheet.dart';
import '../features/ideas/ideas_entry.dart';
import '../features/notifications/notification_gate.dart';
import '../widgets/fekra_shell.dart';
import '../core/format/signed_money.dart';

class DashboardScreen extends ConsumerStatefulWidget {
  /// مدخل شاشة الأفكار: مفيش، كارت، أو زرار في الشريط (للمعاينة والاختيار).
  final IdeasEntry ideasEntry;

  const DashboardScreen({Key? key, this.ideasEntry = IdeasEntry.card})
      : super(key: key);

  @override
  ConsumerState<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends ConsumerState<DashboardScreen> {
  /// الكارت اتقفل في الفتحة دي بس؛ بيرجع تاني لحد ما البروفايل يوصل ١٠٠٪.
  bool _completionDismissed = false;

  @override
  void initState() {
    super.initState();
    // التنبيهات اللي مش هتوصل والتطبيق مقفول: بنوري المستخدم ناقص إيه
    // وبنوديه على إعدادات النظام بنفسه، مش نسيبها عليه.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      maybeShowNotificationGate(context);
    });
    WidgetsBinding.instance.addPostFrameCallback((_) => _maybeShowIntro());
  }

  /// خطوة "خلّي ميرا تعرفك": مرة واحدة بعد التسجيل، ولو التخصص لسه فاضي.
  ///
  /// مش بتظهر للأدمن، وبتستنى نسخة الحساب توصل الأول: على تثبيت جديد الذاكرة
  /// المحلية فاضية، فمن غير الانتظار الشيت كان بيفتح على بروفايل فاضي ويقول
  /// للمستخدم إن بروفايله 0%.
  Future<void> _maybeShowIntro() async {
    if (!mounted) return;
    final notifier = ref.read(fekraProvider.notifier);
    final isAdmin = await notifier.ensureAdminChecked();
    await notifier.waitForProfileReady();
    if (!mounted) return;
    final s = ref.read(fekraProvider);
    if (!shouldShowProfileIntro(
      isAdmin: isAdmin,
      seen: s.settings.profileIntroSeen,
      specialization: s.profile.specialization,
    )) {
      return;
    }
    await ProfileIntroSheet.show(context);
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(fekraProvider);
    final notifier = ref.read(fekraProvider.notifier);
    final vocab = StageVocabulary.of(state.profile);
    final completion = ProfileCompletion.of(state.profile);
    final profileReady = state.dataReady;
    final cur = state.profile.currency;

    // قبل ما نسخة الحساب توصل مفيش أرقام نعرضها: "0 ج.م" غلط وبيتقري كإن
    // الرصيد خلص.
    String fmt(double v) => !state.dataReady
        ? '…'
        : (state.hideBalances ? '•••••' : '${formatAmount(v)} $cur');

    final theme = Theme.of(context);

    return Scaffold(
      extendBody: true,
      backgroundColor: theme.scaffoldBackgroundColor,
      body: SafeArea(
        bottom: false,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 680),
            child: ListView(
              physics: const BouncingScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 100),
              children: [
                const FekraTopHeader(),
                const SizedBox(height: 14),
                // قبل ما نسخة الحساب توصل مفيش نسبة نعرضها: بنعرض حالة تحميل
                // بدل ما نقول 0% وهي مش 0%.
                if (!_completionDismissed && !profileReady) ...[
                  const ProfileCompletionCard.loading(),
                  const SizedBox(height: 14),
                ] else if (!_completionDismissed && !completion.isComplete) ...[
                  ProfileCompletionCard(
                    completion: completion,
                    onDismiss: () => setState(() => _completionDismissed = true),
                  ),
                  const SizedBox(height: 14),
                ],

                if (widget.ideasEntry == IdeasEntry.card) ...[
                  const IdeasEntryCard(),
                  const SizedBox(height: 14),
                ],

                // Personal voice companion
                GestureDetector(
                  onTap: () => context.push('/companion'),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
                    decoration: BoxDecoration(
                      color: theme.colorScheme.surface,
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(
                        color: theme.brightness == Brightness.dark
                            ? const Color(0xFF2E333D)
                            : const Color(0xFFE5E7EB),
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: theme.brightness == Brightness.dark ? 0.2 : 0.03),
                          blurRadius: 10,
                          offset: const Offset(0, 3),
                        ),
                      ],
                    ),
                    child: Row(
                      children: [
                        Container(
                          width: 36,
                          height: 36,
                          decoration: const BoxDecoration(
                            gradient: LinearGradient(
                              colors: [Color(0xFF007AFF), Color(0xFF5856D6)],
                            ),
                            shape: BoxShape.circle,
                          ),
                          // نفس علامة ميرا بالظبط، بنسبة ٢٤/٤٦ من قطر الدايرة.
                          child: Center(
                            child: Image.asset(
                              'assets/brand/logo_white.png',
                              height: 19,
                              filterQuality: FilterQuality.high,
                            ),
                          ),
                        ),
                        const SizedBox(width: 11),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'احكي يومك لميرا...',
                                style: TextStyle(
                                  color: theme.colorScheme.onSurfaceVariant,
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                'يومياتك • أهدافك • خطوتك الجاية',
                                style: TextStyle(
                                  color: const Color(0xFF007AFF).withValues(alpha: 0.85),
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
                          decoration: BoxDecoration(
                            color: theme.colorScheme.surfaceContainerHighest,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: const Icon(CupertinoIcons.arrow_left, size: 13, color: Color(0xFF007AFF)),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 14),

                // Stitched Leather Pocket Card (Left Reference Screen)
                StitchedLeatherWalletCard(
                  title: 'الرصيد المتاح للصرف',
                  amountText: fmt(state.availableForDisplay),
                  subLabel: !state.dataReady
                      ? 'لحظة واحدة، بنجيب رصيدك من حسابك…'
                      : (state.hideBalances
                          ? '•••••'
                          : 'متاح لك تصرف النهاردة: ${state.safeDailySpend.toStringAsFixed(0)} $cur (باقي ${state.daysUntilNextSalary} يوم للراتب)'),
                  cardLabel: 'محفظة فكرة',
                  // رقم ديكور ثابت في التصميم، مقنّع عشان مايتلبسش على بطاقة
                  // حقيقية لو حد شاف الشاشة.
                  cardNumber: '**** **** **** 3960',
                  hideBalance: state.hideBalances,
                  onToggleHide: notifier.toggleHideBalances,
                ),
                if (state.overReserveForDisplay > 0) ...[
                  const SizedBox(height: 10),
                  NegativeBalanceNotice(
                    over: state.overReserveForDisplay,
                    lockedText: fmt(state.totalLockedInGoals),
                    moneyText: fmt(state.totalMoney),
                    overText: fmt(state.overReserveForDisplay),
                    fromGoalReserve: state.totalLockedInGoals > 0,
                  ),
                ],
                const SizedBox(height: 14),

                // قسم الأولاد ودروسهم
                GestureDetector(
                  onTap: () => context.push('/kids'),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        colors: [Color(0xFF4F46E5), Color(0xFF7C3AED)],
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      ),
                      borderRadius: BorderRadius.circular(20),
                      boxShadow: [
                        BoxShadow(
                          color: const Color(0xFF4F46E5).withValues(alpha: 0.25),
                          blurRadius: 12,
                          offset: const Offset(0, 4),
                        ),
                      ],
                    ),
                    child: Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.2),
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(CupertinoIcons.person_2_fill,
                              color: Colors.white, size: 22),
                        ),
                        const SizedBox(width: 12),
                        const Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'الأولاد ودروسهم',
                                style: TextStyle(
                                    color: Colors.white,
                                    fontWeight: FontWeight.bold,
                                    fontSize: 13.5),
                              ),
                              SizedBox(height: 2),
                              Text(
                                'دروس كل ولد لوحده، وبتتنزل في مواعيدي لوحدها',
                                style: TextStyle(color: Colors.white70, fontSize: 11),
                              ),
                            ],
                          ),
                        ),
                        CupertinoButton(
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(16),
                          onPressed: () => context.push('/kids'),
                          child: const Text(
                            'افتح',
                            style: TextStyle(
                                color: Color(0xFF4F46E5),
                                fontWeight: FontWeight.bold,
                                fontSize: 12),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 14),

                // الخزنة: باسوردات وإيميلات، على الموبايل بس
                GestureDetector(
                  onTap: () => context.push('/vault'),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                    decoration: BoxDecoration(
                      color: const Color(0xFF1F2937),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.12),
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(Icons.lock_outline, color: Colors.white, size: 22),
                        ),
                        const SizedBox(width: 12),
                        const Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'الخزنة',
                                style: TextStyle(
                                    color: Colors.white,
                                    fontWeight: FontWeight.bold,
                                    fontSize: 13.5),
                              ),
                              SizedBox(height: 2),
                              Text(
                                'باسورداتك وإيميلاتك، مشفرة على الموبايل بس',
                                style: TextStyle(color: Colors.white70, fontSize: 11),
                              ),
                            ],
                          ),
                        ),
                        CupertinoButton(
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(16),
                          onPressed: () => context.push('/vault'),
                          child: const Text(
                            'افتح',
                            style: TextStyle(
                                color: Color(0xFF1F2937),
                                fontWeight: FontWeight.bold,
                                fontSize: 12),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 14),

                // Student & Study Scheduler Banner
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      colors: [Color(0xFF4F46E5), Color(0xFF7C3AED)],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    borderRadius: BorderRadius.circular(20),
                    boxShadow: [
                      BoxShadow(
                        color: const Color(0xFF4F46E5).withValues(alpha: 0.25),
                        blurRadius: 12,
                        offset: const Offset(0, 4),
                      ),
                    ],
                  ),
                  child: Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.2),
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(CupertinoIcons.book_fill, color: Colors.white, size: 22),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'منظم الطلاب و${vocab.sessions} والمذاكرة',
                              style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 13.5),
                            ),
                            const SizedBox(height: 2),
                            const Text(
                              'جدولة ذكية مع تذكيرات قبل الميعاد بنصف ساعة',
                              style: TextStyle(color: Colors.white70, fontSize: 11),
                            ),
                          ],
                        ),
                      ),
                      CupertinoButton(
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(16),
                        onPressed: () => context.push('/student-hub'),
                        child: const Text(
                          'دخول',
                          style: TextStyle(color: Color(0xFF4F46E5), fontWeight: FontWeight.bold, fontSize: 12),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),

                // 3 Soft White Action Cards
                Row(
                  children: [
                    Expanded(
                      child: _SoftActionCard(
                        icon: CupertinoIcons.minus_square_fill,
                        label: '+ مصروف',
                        onTap: () => _showQuickTxSheet(context, ref, TransactionType.expense),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _SoftActionCard(
                        icon: CupertinoIcons.plus_square_fill,
                        label: '+ إيراد',
                        onTap: () => _showQuickTxSheet(context, ref, TransactionType.income),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _SoftActionCard(
                        icon: CupertinoIcons.ellipsis_circle,
                        label: 'الأهداف',
                        onTap: () => context.push('/goals'),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),

                // Striped Goal Progress Card
                if (state.goals.isNotEmpty)
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: theme.colorScheme.surface,
                      borderRadius: BorderRadius.circular(22),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: theme.brightness == Brightness.dark ? 0.2 : 0.03),
                          blurRadius: 12,
                          offset: const Offset(0, 4),
                        ),
                      ],
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              state.goals.first.title,
                              style: TextStyle(
                                fontWeight: FontWeight.w700,
                                fontSize: 15,
                                color: theme.colorScheme.onSurface,
                              ),
                            ),
                            GestureDetector(
                              onTap: () => context.push('/goals'),
                              child: const Text(
                                'كل الأهداف ←',
                                style: TextStyle(fontSize: 12, color: Color(0xFF007AFF), fontWeight: FontWeight.w600),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        StripedProgressBar(progress: state.goals.first.progress),
                        const SizedBox(height: 8),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              'المدخر حتى الآن',
                              style: TextStyle(fontSize: 12, color: theme.colorScheme.onSurfaceVariant),
                            ),
                            Text(
                              '${fmt(state.goals.first.savedAmount)} / ${fmt(state.goals.first.targetAmount)}',
                              style: TextStyle(
                                fontWeight: FontWeight.w700,
                                fontSize: 13,
                                color: theme.colorScheme.onSurface,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                const SizedBox(height: 16),

                // Payment & Activity History Container (matching reference bottom section)
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: theme.colorScheme.surface,
                    borderRadius: BorderRadius.circular(24),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: theme.brightness == Brightness.dark ? 0.2 : 0.03),
                        blurRadius: 12,
                        offset: const Offset(0, 4),
                      ),
                    ],
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Flexible(
                            child: Text(
                              'سجل المدفوعات والمواعيد',
                              style: TextStyle(
                                fontSize: 17,
                                fontWeight: FontWeight.w700,
                                color: theme.colorScheme.onSurface,
                              ),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          GestureDetector(
                            onTap: () => context.go('/wallet'),
                            child: const Text(
                              'المزيد',
                              style: TextStyle(fontSize: 13, color: Color(0xFF007AFF)),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      if (state.transactions.isEmpty)
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 20, horizontal: 8),
                          child: Center(
                            child: Column(
                              children: [
                                Icon(
                                  CupertinoIcons.tray,
                                  size: 34,
                                  color: theme.colorScheme.onSurfaceVariant.withValues(alpha: 0.5),
                                ),
                                const SizedBox(height: 8),
                                Text(
                                  'لسه مفيش عمليات مسجلة',
                                  style: TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w600,
                                    color: theme.colorScheme.onSurface,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  'دوس على + إيراد أو + مصروف تسجّل أول عملية',
                                  style: TextStyle(fontSize: 12, color: theme.colorScheme.onSurfaceVariant),
                                  textAlign: TextAlign.center,
                                ),
                              ],
                            ),
                          ),
                        )
                      else
                        ...state.transactions.take(3).map((tx) {
                        final isIncome = tx.type == TransactionType.income;
                        return Container(
                          margin: const EdgeInsets.only(bottom: 10),
                          decoration: BoxDecoration(
                            color: theme.colorScheme.surfaceContainerHighest,
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(color: theme.colorScheme.outlineVariant),
                          ),
                          child: Column(
                            children: [
                              Padding(
                                padding: const EdgeInsets.all(12),
                                child: Row(
                                  children: [
                                    Container(
                                      width: 42,
                                      height: 42,
                                      decoration: BoxDecoration(
                                        color: theme.colorScheme.surface,
                                        borderRadius: BorderRadius.circular(12),
                                      ),
                                      child: Icon(
                                        isIncome ? CupertinoIcons.arrow_down_left : CupertinoIcons.bag_fill,
                                        color: isIncome ? const Color(0xFF34C759) : const Color(0xFF1C1C1E),
                                        size: 20,
                                      ),
                                    ),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            tx.description,
                                            style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
                                          ),
                                          Text(
                                            tx.category,
                                            style: const TextStyle(fontSize: 12, color: Color(0xFF8E8E93)),
                                          ),
                                        ],
                                      ),
                                    ),
                                    Column(
                                      crossAxisAlignment: CrossAxisAlignment.end,
                                      children: [
                                        Text(
                                          '${isIncome ? '+' : '-'}${tx.amount.toStringAsFixed(0)} $cur',
                                          style: TextStyle(
                                            fontWeight: FontWeight.w700,
                                            fontSize: 14,
                                            color: isIncome ? const Color(0xFF34C759) : theme.colorScheme.onSurface,
                                          ),
                                        ),
                                        Text(
                                          '${tx.date.day}/${tx.date.month}/${tx.date.year}',
                                          style: const TextStyle(fontSize: 11, color: Color(0xFF8E8E93)),
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                                decoration: BoxDecoration(
                                  color: theme.colorScheme.surface,
                                  borderRadius: const BorderRadius.vertical(bottom: Radius.circular(16)),
                                ),
                                child: Row(
                                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                  children: [
                                    Text(
                                      tx.isRecurringSub ? 'اشتراك متكرر' : 'عملية مسجلة',
                                      style: const TextStyle(fontSize: 11.5, color: Color(0xFF6B7280)),
                                    ),
                                    Text(
                                      isIncome ? 'تم الإيداع بنجاح' : 'تم الخصم بنجاح',
                                      style: const TextStyle(
                                        fontSize: 11.5,
                                        color: Color(0xFF007AFF),
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        );
                      }),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
      bottomNavigationBar: const FekraBottomNav(currentIndex: 0),
    );
  }

  void _showQuickTxSheet(BuildContext context, WidgetRef ref, TransactionType type) {
    final amountCtrl = TextEditingController();
    final descCtrl = TextEditingController();
    var category = type == TransactionType.income ? 'عمل حر' : 'طعام';

    showCupertinoModalPopup(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setLocal) {
          final theme = Theme.of(ctx);
          return Material(
            color: Colors.transparent,
            child: Padding(
              padding: EdgeInsets.only(bottom: MediaQuery.of(ctx).viewInsets.bottom),
              child: Container(
                padding: const EdgeInsets.fromLTRB(20, 14, 20, 24),
                decoration: BoxDecoration(
                  color: theme.scaffoldBackgroundColor,
                  borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Center(
                      child: Container(
                        width: 36,
                        height: 5,
                        margin: const EdgeInsets.only(bottom: 12),
                        decoration: BoxDecoration(
                          color: const Color(0xFFC7C7CC),
                          borderRadius: BorderRadius.circular(3),
                        ),
                      ),
                    ),
                    Text(
                      type == TransactionType.income ? 'إضافة إيراد سريع' : 'إضافة مصروف سريع',
                      style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w700,
                        color: theme.colorScheme.onSurface,
                      ),
                    ),
                    const SizedBox(height: 14),
                    TemplatesRow(
                      kind: TemplateKind.transaction,
                      onPick: (t) {
                        final v = t.values;
                        amountCtrl.text =
                            templateAmountText(v[TxTemplateValues.amount]);
                        descCtrl.text =
                            (v[TxTemplateValues.description] as String?) ?? '';
                        setLocal(() {
                          category =
                              (v[TxTemplateValues.category] as String?) ?? category;
                        });
                      },
                    ),
                    CupertinoTextField(
                      controller: amountCtrl,
                      keyboardType: TextInputType.number,
                      placeholder: 'المبلغ (ج.م)',
                      padding: const EdgeInsets.all(14),
                      style: TextStyle(color: theme.colorScheme.onSurface, fontFamily: 'Cairo'),
                      decoration: BoxDecoration(
                        color: theme.colorScheme.surface,
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    const SizedBox(height: 10),
                    CupertinoTextField(
                      controller: descCtrl,
                      placeholder: 'الوصف (مثال: غداء / بونص)',
                      padding: const EdgeInsets.all(14),
                      style: TextStyle(color: theme.colorScheme.onSurface, fontFamily: 'Cairo'),
                      decoration: BoxDecoration(
                        color: theme.colorScheme.surface,
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    const SizedBox(height: 16),
                    CupertinoButton(
                      color: const Color(0xFF007AFF),
                      borderRadius: BorderRadius.circular(14),
                      onPressed: () {
                        final amount = double.tryParse(amountCtrl.text) ?? 0;
                        if (amount <= 0) return;
                        final err = ref.read(fekraProvider.notifier).addTransaction(
                              type: type,
                              amount: amount,
                              category: category,
                              description: descCtrl.text.trim().isEmpty
                                  ? (type == TransactionType.income ? 'إيراد' : 'مصروف')
                                  : descCtrl.text.trim(),
                            );
                        if (err != null) {
                          // مفيش «تم» قبل ما العملية تتحفظ فعلًا.
                          Navigator.pop(ctx);
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(content: Text(err)),
                          );
                          return;
                        }
                        Navigator.pop(ctx);
                      },
                      child: const Text('حفظ الآن', style: TextStyle(fontFamily: 'Cairo', fontWeight: FontWeight.w600, color: Colors.white, fontSize: 16)),
                    ),
                    CupertinoButton(
                      padding: const EdgeInsets.only(top: 10),
                      onPressed: () async {
                        final desc = descCtrl.text.trim();
                        final amount = double.tryParse(amountCtrl.text) ?? 0;
                        if (desc.isEmpty && amount <= 0) return;
                        final name = await showSaveTemplateSheet(
                          ctx,
                          defaultName: desc.isEmpty ? category : desc,
                        );
                        if (name == null) return;
                        ref.read(fekraProvider.notifier).saveTemplate(
                              ItemTemplate(
                                id: DateTime.now()
                                    .microsecondsSinceEpoch
                                    .toString(),
                                kind: TemplateKind.transaction,
                                name: name,
                                values: {
                                  TxTemplateValues.type: type == TransactionType.income
                                      ? 'income'
                                      : 'expense',
                                  TxTemplateValues.amount: amount,
                                  TxTemplateValues.description: desc,
                                  TxTemplateValues.category: category,
                                },
                                createdAt: DateTime.now(),
                              ),
                            );
                      },
                      child: Text(
                        'احفظ كقالب',
                        style: TextStyle(
                          fontFamily: 'Cairo',
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

class _SoftActionCard extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  const _SoftActionCard({required this.icon, required this.label, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 14),
        decoration: BoxDecoration(
          color: theme.colorScheme.surface,
          borderRadius: BorderRadius.circular(18),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: theme.brightness == Brightness.dark ? 0.2 : 0.03),
              blurRadius: 10,
              offset: const Offset(0, 3),
            ),
          ],
        ),
        child: Column(
          children: [
            Icon(icon, color: theme.colorScheme.onSurface, size: 22),
            const SizedBox(height: 6),
            Text(
              label,
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
                color: theme.colorScheme.onSurface,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
