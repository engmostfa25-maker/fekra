import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart' hide TextDirection;
import '../models/parsed_command_models.dart';

class CategorizedConfirmationSheet extends StatefulWidget {
  final ParsedCommandResponse initialResponse;
  final Function(ParsedCommandResponse modifiedResponse) onConfirm;
  final VoidCallback onCancel;

  const CategorizedConfirmationSheet({
    Key? key,
    required this.initialResponse,
    required this.onConfirm,
    required this.onCancel,
  }) : super(key: key);

  static Future<bool?> show(
    BuildContext context, {
    required ParsedCommandResponse response,
    required Function(ParsedCommandResponse) onConfirm,
  }) {
    return showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => CategorizedConfirmationSheet(
        initialResponse: response,
        onConfirm: (mod) {
          Navigator.of(ctx).pop(true);
          onConfirm(mod);
        },
        onCancel: () => Navigator.of(ctx).pop(false),
      ),
    );
  }

  @override
  State<CategorizedConfirmationSheet> createState() => _CategorizedConfirmationSheetState();
}

class _CategorizedConfirmationSheetState extends State<CategorizedConfirmationSheet> {
  late List<ParsedEventItem> _events;
  late List<ParsedTransactionItem> _transactions;
  late List<ParsedDebtItem> _debts;
  late List<ParsedCommitmentItem> _commitments;
  late List<ParsedProjectItem> _projects;

  /// زرار الحفظ بيتقفل بعد أول دوسة، عشان دبل تاتش ميعملش عمليتين.
  bool _submitting = false;

  @override
  void initState() {
    super.initState();
    _events = List.from(widget.initialResponse.events);
    _transactions = List.from(widget.initialResponse.transactions);
    _debts = List.from(widget.initialResponse.debts);
    _commitments = List.from(widget.initialResponse.commitments);
    _projects = List.from(widget.initialResponse.projects);
  }

  int get _totalCount => _events.length + _transactions.length + _debts.length + _commitments.length + _projects.length;

  Future<void> _saveChanges() async {
    if (_submitting) return;
    final missingTime = _events.where((e) => e.timeNeedsConfirm).toList();
    if (missingTime.isNotEmpty) {
      // وقت غلط أوحش من وقت ناقص: مفيش حفظ غير لما الوقت يتحدد.
      showCupertinoDialog<void>(
        context: context,
        builder: (c) => CupertinoAlertDialog(
          title: const Text('ناقص وقت', style: TextStyle(fontFamily: 'Cairo')),
          content: Text(
            'حدد وقت ${missingTime.map((e) => e.title).join(' و ')} الأول، عشان التنبيه يضرب في معاده.',
            textAlign: TextAlign.right,
            style: const TextStyle(fontFamily: 'Cairo'),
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
      return;
    }
    final missingDuration = _events.where((e) => e.durationNeedsConfirm).toList();
    if (missingDuration.isNotEmpty) {
      // مدة مخترعة أوحش من مدة ناقصة: مفيش حفظ غير لما هو يحددها.
      showCupertinoDialog<void>(
        context: context,
        builder: (c) => CupertinoAlertDialog(
          title: const Text('ناقص مدة', style: TextStyle(fontFamily: 'Cairo')),
          content: Text(
            'حدد مدة ${missingDuration.map((e) => e.title).join(' و ')} الأول.',
            textAlign: TextAlign.right,
            style: const TextStyle(fontFamily: 'Cairo'),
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
      return;
    }
    final missingAmount = _transactions.where((t) => t.amountNeedsConfirm).toList();
    if (missingAmount.isNotEmpty) {
      // مبلغ مخترع أوحش من مبلغ ناقص: مفيش حفظ ومعاملة من غير رقم.
      showCupertinoDialog<void>(
        context: context,
        builder: (c) => CupertinoAlertDialog(
          title: const Text('ناقص مبلغ', style: TextStyle(fontFamily: 'Cairo')),
          content: Text(
            'اكتب مبلغ ${missingAmount.map((t) => t.note.isNotEmpty ? t.note : 'المعاملة').join(' و ')} الأول.',
            textAlign: TextAlign.right,
            style: const TextStyle(fontFamily: 'Cairo'),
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
      return;
    }
    final missingTxDate = _transactions.where((t) => t.dateNeedsConfirm).toList();
    if (missingTxDate.isNotEmpty) {
      // تاريخ الفلوس بالسكوت أوحش من تاريخ ناقص: بنسأل قبل الحفظ.
      showCupertinoDialog<void>(
        context: context,
        builder: (c) => CupertinoAlertDialog(
          title: const Text('ناقص تاريخ', style: TextStyle(fontFamily: 'Cairo')),
          content: Text(
            'حدد تاريخ ${missingTxDate.map((t) => t.note.isNotEmpty ? t.note : 'المعاملة').join(' و ')} الأول.',
            textAlign: TextAlign.right,
            style: const TextStyle(fontFamily: 'Cairo'),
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
      return;
    }
    final missingMonths = _commitments.where((c) => c.needsMonths).toList();
    if (missingMonths.isNotEmpty) {
      // عدد الشهور مش في كلامه: بنسأل "على كام شهر؟" بدل ما نفترض 12.
      await _pickCommitmentMonths(_commitments.indexOf(missingMonths.first));
      if (!mounted) return;
      if (_commitments.any((c) => c.needsMonths)) return;
    }
    setState(() => _submitting = true);
    final modified = ParsedCommandResponse(
      transcribedText: widget.initialResponse.transcribedText,
      events: _events,
      transactions: _transactions,
      debts: _debts,
      commitments: _commitments,
      projects: _projects,
    );
    widget.onConfirm(modified);
  }

  /// المستخدم بيختار وقت الميعاد اللي الجملة سابته غامض. التاريخ بيفضل زي
  /// ما هو، ولو الوقت اللي اختاره عدّى النهاردة بنقله لبكرة.
  Future<void> _pickEventTime(int index) async {
    final event = _events[index];
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(event.startTime),
      helpText: 'وقت ${event.title}',
      cancelText: 'إلغاء',
      confirmText: 'تمام',
      builder: (c, child) => MediaQuery(
        data: MediaQuery.of(c).copyWith(alwaysUse24HourFormat: false),
        child: child!,
      ),
    );
    if (picked == null || !mounted) return;
    final base = event.startTime;
    var next = DateTime(base.year, base.month, base.day, picked.hour, picked.minute);
    if (next.isBefore(DateTime.now())) {
      next = next.add(const Duration(days: 1));
    }
    setState(() {
      _events[index] = event.copyWith(startTime: next, timeNeedsConfirm: false);
    });
  }

  /// المدة اللي المستخدم مقلش عنها حاجة: بنسأله بدل ما نحط 45 أو 60 من عندنا.
  Future<void> _pickEventDuration(int index) async {
    final event = _events[index];
    const options = <int>[15, 30, 45, 60, 90, 120];
    final picked = await showCupertinoModalPopup<int>(
      context: context,
      builder: (c) => CupertinoActionSheet(
        title: Text('مدة ${event.title}', style: const TextStyle(fontFamily: 'Cairo')),
        actions: [
          for (final m in options)
            CupertinoActionSheetAction(
              onPressed: () => Navigator.pop(c, m),
              child: Text(m < 60 ? '$m دقيقة' : '${m ~/ 60} ساعة${m % 60 == 0 ? '' : ' و${m % 60} دقيقة'}',
                  style: const TextStyle(fontFamily: 'Cairo')),
            ),
        ],
        cancelButton: CupertinoActionSheetAction(
          onPressed: () => Navigator.pop(c),
          child: const Text('إلغاء', style: TextStyle(fontFamily: 'Cairo')),
        ),
      ),
    );
    if (picked == null || !mounted) return;
    setState(() {
      _events[index] = event.copyWith(durationMinutes: picked, durationNeedsConfirm: false);
    });
  }

  /// اللي ناقص في المعاملة: المبلغ الأول (لو مش معروف)، وبعدين التاريخ.
  Future<void> _fixTransaction(int index) async {
    if (_transactions[index].amountNeedsConfirm) {
      await _pickTransactionAmount(index);
      if (!mounted) return;
      if (_transactions[index].amountNeedsConfirm) return;
    }
    if (index < _transactions.length && _transactions[index].dateNeedsConfirm) {
      await _pickTransactionDate(index);
    }
  }

  /// عدد الشهور اللي محدش قاله: بنسأله، ومش بنفترض 12.
  Future<void> _pickCommitmentMonths(int index) async {
    final c = _commitments[index];
    final controller = TextEditingController();
    final value = await showCupertinoDialog<int>(
      context: context,
      builder: (dialogContext) => CupertinoAlertDialog(
        title: const Text('على كام شهر؟', style: TextStyle(fontFamily: 'Cairo')),
        content: Padding(
          padding: const EdgeInsets.only(top: 10),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                '${_money(c.totalAmount)} على كام شهر؟',
                textAlign: TextAlign.right,
                style: const TextStyle(fontFamily: 'Cairo', fontSize: 13),
              ),
              const SizedBox(height: 8),
              CupertinoTextField(
                controller: controller,
                autofocus: true,
                keyboardType: TextInputType.number,
                placeholder: 'عدد الشهور',
                textAlign: TextAlign.center,
                style: const TextStyle(fontFamily: 'Cairo'),
              ),
            ],
          ),
        ),
        actions: [
          CupertinoDialogAction(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('إلغاء', style: TextStyle(fontFamily: 'Cairo')),
          ),
          CupertinoDialogAction(
            isDefaultAction: true,
            onPressed: () {
              final n = int.tryParse(controller.text.trim());
              Navigator.pop(dialogContext, n);
            },
            child: const Text('تمام', style: TextStyle(fontFamily: 'Cairo')),
          ),
        ],
      ),
    );
    if (value == null || value < 1 || !mounted) return;
    setState(() => _commitments[index] = c.withMonths(value));
  }

  /// رقم بجنيه، من غير كسور لما مفيش كسور.
  String _money(double v) => v.toStringAsFixed(v == v.roundToDouble() ? 0 : 2);

  /// المبلغ اللي محدش قاله: بنسأله، ومش بنحط صفر مكانه.
  Future<void> _pickTransactionAmount(int index) async {
    final tx = _transactions[index];
    final controller = TextEditingController(
        text: tx.amountNeedsConfirm || tx.amount <= 0 ? '' : tx.amount.toStringAsFixed(0));
    final value = await showCupertinoDialog<double>(
      context: context,
      builder: (c) => CupertinoAlertDialog(
        title: const Text('مبلغ المعاملة', style: TextStyle(fontFamily: 'Cairo')),
        content: Padding(
          padding: const EdgeInsets.only(top: 10),
          child: CupertinoTextField(
            controller: controller,
            autofocus: true,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            placeholder: 'اكتب المبلغ',
            textAlign: TextAlign.center,
            style: const TextStyle(fontFamily: 'Cairo'),
          ),
        ),
        actions: [
          CupertinoDialogAction(
            onPressed: () => Navigator.pop(c),
            child: const Text('إلغاء', style: TextStyle(fontFamily: 'Cairo')),
          ),
          CupertinoDialogAction(
            isDefaultAction: true,
            onPressed: () {
              // أرقام عربية أو ٢٠٠.٥ لازم تتقرا زي 200.5.
              var raw = controller.text
                  .replaceAllMapped(RegExp('[٠-٩]'),
                      (m) => String.fromCharCode(m[0]!.codeUnitAt(0) - 0x0660 + 0x30))
                  .replaceAllMapped(RegExp('[۰-۹]'),
                      (m) => String.fromCharCode(m[0]!.codeUnitAt(0) - 0x06F0 + 0x30))
                  .replaceAll(',', '.')
                  .trim();
              Navigator.pop(c, double.tryParse(raw));
            },
            child: const Text('تمام', style: TextStyle(fontFamily: 'Cairo')),
          ),
        ],
      ),
    );
    if (value == null || value <= 0 || !mounted) return;
    setState(() {
      _transactions[index] =
          tx.copyWith(amount: value, amountNeedsConfirm: false);
    });
  }

  /// تاريخ المعاملة اللي مش واضح من الكلام: بنسأله، ومش بنحسب النهاردة.
  Future<void> _pickTransactionDate(int index) async {
    final tx = _transactions[index];
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: tx.transactionDate,
      firstDate: DateTime(now.year - 2),
      lastDate: DateTime(now.year + 1),
      helpText: 'تاريخ المعاملة',
      cancelText: 'إلغاء',
      confirmText: 'تمام',
    );
    if (picked == null || !mounted) return;
    setState(() {
      _transactions[index] = tx.copyWith(
        transactionDate: DateTime(
          picked.year,
          picked.month,
          picked.day,
          tx.transactionDate.hour,
          tx.transactionDate.minute,
        ),
        dateNeedsConfirm: false,
      );
    });
  }

  String _formatDateSafe(DateTime dt) {
    try {
      return DateFormat('EEEE d MMMM • h:mm a', 'ar').format(dt);
    } catch (_) {
      try {
        return DateFormat('yyyy/MM/dd • h:mm a').format(dt);
      } catch (_) {
        final hour = dt.hour > 12 ? dt.hour - 12 : (dt.hour == 0 ? 12 : dt.hour);
        final ampm = dt.hour >= 12 ? 'م' : 'ص';
        final minute = dt.minute.toString().padLeft(2, '0');
        return '${dt.day}/${dt.month} • $hour:$minute $ampm';
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Directionality(
      textDirection: TextDirection.rtl,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.of(context).size.height * 0.88,
        ),
        child: Material(
          color: theme.scaffoldBackgroundColor,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
          clipBehavior: Clip.antiAlias,
          child: SafeArea(
            top: false,
            child: Padding(
              padding: EdgeInsets.only(
                bottom: MediaQuery.of(context).viewInsets.bottom + 18,
                left: 20,
                right: 20,
                top: 14,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Handle Bar
                  Center(
                    child: Container(
                      width: 48,
                      height: 5,
                      decoration: BoxDecoration(
                        color: const Color(0xFFD1D5DB),
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),

                  // Header Title
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(9),
                        decoration: BoxDecoration(
                          color: const Color(0xFFEEF2FF),
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: const Icon(CupertinoIcons.sparkles, color: Color(0xFF4F46E5), size: 22),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'مراجعة وتأكيد العمليات الذكية',
                              style: TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.w800,
                                color: theme.colorScheme.onSurface,
                                fontFamily: 'Cairo',
                              ),
                            ),
                            Text(
                              'تم استخراج $_totalCount عناصر بنجاح • يمكنك التعديل أو الحذف بلمسة',
                              style: TextStyle(
                                fontSize: 12.5,
                                color: theme.colorScheme.onSurfaceVariant,
                                fontFamily: 'Cairo',
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),

                  // Transcribed Text Banner
                  if (widget.initialResponse.transcribedText.isNotEmpty)
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                      decoration: BoxDecoration(
                        color: theme.colorScheme.surface,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: theme.colorScheme.outlineVariant),
                      ),
                      child: Row(
                        children: [
                          Icon(CupertinoIcons.mic_fill, size: 16, color: theme.colorScheme.onSurfaceVariant),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              '"${widget.initialResponse.transcribedText}"',
                              style: TextStyle(
                                fontSize: 12.5,
                                fontStyle: FontStyle.italic,
                                color: theme.colorScheme.onSurfaceVariant,
                                fontFamily: 'Cairo',
                              ),
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ],
                      ),
                    ),
                  const SizedBox(height: 14),

                  // Scrollable Categorized Cards
                  Flexible(
                    fit: FlexFit.loose,
                    child: SingleChildScrollView(
                      physics: const BouncingScrollPhysics(),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          // 1. Events & Study Section
                          if (_events.isNotEmpty) ...[
                            _buildSectionHeader(
                              title: 'المواعيد والجلسات الدراسية',
                              count: _events.length,
                              icon: CupertinoIcons.calendar_badge_plus,
                              color: const Color(0xFF2563EB),
                            ),
                            ..._events.asMap().entries.map((entry) => _buildEventCard(entry.value, entry.key)),
                            const SizedBox(height: 12),
                          ],

                          // 2. Transactions Section
                          if (_transactions.isNotEmpty) ...[
                            _buildSectionHeader(
                              title: 'المعاملات المالية (المصاريف والإيرادات)',
                              count: _transactions.length,
                              icon: CupertinoIcons.money_dollar_circle,
                              color: const Color(0xFF059669),
                            ),
                            ..._transactions.asMap().entries.map((entry) => _buildTransactionCard(entry.value, entry.key)),
                            const SizedBox(height: 12),
                          ],

                          if (_projects.isNotEmpty) ...[
                            _buildSectionHeader(
                              title: 'مشروع فريلانس',
                              count: _projects.length,
                              icon: CupertinoIcons.briefcase_fill,
                              color: const Color(0xFF0EA5E9),
                            ),
                            ..._projects.asMap().entries.map((e) => _buildProjectCard(e.value, e.key)),
                            const SizedBox(height: 12),
                          ],

                          if (_commitments.isNotEmpty) ...[
                            _buildSectionHeader(
                              title: 'الالتزامات الشهرية (جمعية / قسط)',
                              count: _commitments.length,
                              icon: CupertinoIcons.arrow_2_circlepath,
                              color: const Color(0xFF7C3AED),
                            ),
                            ..._commitments.asMap().entries.map((e) => _buildCommitmentCard(e.value, e.key)),
                            const SizedBox(height: 12),
                          ],

                          // 3. Debts Section
                          if (_debts.isNotEmpty) ...[
                            _buildSectionHeader(
                              title: 'دفتر المعارف والديون',
                              count: _debts.length,
                              icon: CupertinoIcons.person_2_fill,
                              color: const Color(0xFFD97706),
                            ),
                            ..._debts.asMap().entries.map((entry) => _buildDebtCard(entry.value, entry.key)),
                            const SizedBox(height: 12),
                          ],

                          if (_totalCount == 0)
                            const Padding(
                              padding: EdgeInsets.symmetric(vertical: 36),
                              child: Center(
                                child: Text(
                                  'لم يتم العثور على عمليات في النص.\nيمكنك تجربة إملاء ميعاد أو مصروف بصوتك.',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(color: Color(0xFF9CA3AF), fontFamily: 'Cairo'),
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),

                  const SizedBox(height: 14),

            // Action Buttons
            Row(
              children: [
                Expanded(
                  child: CupertinoButton(
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    color: const Color(0xFF4F46E5),
                    borderRadius: BorderRadius.circular(16),
                    onPressed: _totalCount > 0 && !_submitting ? _saveChanges : null,
                    child: Text(
                      'تأكيد وحفظ الكل ($_totalCount)',
                      style: const TextStyle(
                        fontFamily: 'Cairo',
                        fontWeight: FontWeight.w700,
                        fontSize: 15,
                        color: Colors.white,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                CupertinoButton(
                  padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
                  color: const Color(0xFFE5E7EB),
                  borderRadius: BorderRadius.circular(16),
                  onPressed: widget.onCancel,
                  child: const Text(
                    'إلغاء',
                    style: TextStyle(
                      fontFamily: 'Cairo',
                      fontWeight: FontWeight.w600,
                      color: Color(0xFF374151),
                      fontSize: 14,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    ),
    ),
  ),
);
  }

  Widget _buildSectionHeader({
    required String title,
    required int count,
    required IconData icon,
    required Color color,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8, top: 4),
      child: Row(
        children: [
          Icon(icon, size: 17, color: color),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.w700,
                color: color,
                fontFamily: 'Cairo',
              ),
            ),
          ),
          const SizedBox(width: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
            decoration: BoxDecoration(
              color: color.withOpacity(0.12),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Text(
              '$count',
              style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: color),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildEventCard(ParsedEventItem event, int index) {
    final timeStr = _formatDateSafe(event.startTime);

    String categoryAr = 'ميعاد عام';
    Color catColor = const Color(0xFF6B7280);
    if (event.category == 'class_lesson') {
      categoryAr = 'حصة / درس';
      catColor = const Color(0xFF2563EB);
    } else if (event.category == 'study_session') {
      categoryAr = 'جلسة مذاكرة';
      catColor = const Color(0xFF7C3AED);
    } else if (event.category == 'career_skill') {
      categoryAr = 'مهارة وكورس';
      catColor = const Color(0xFF0284C7);
    } else if (event.category == 'appointment') {
      categoryAr = 'ميعاد خارجي';
      catColor = const Color(0xFFD97706);
    }

    final theme = Theme.of(context);
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: theme.colorScheme.outlineVariant),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(theme.brightness == Brightness.dark ? 0.2 : 0.02),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 4,
            height: 44,
            decoration: BoxDecoration(
              color: catColor,
              borderRadius: BorderRadius.circular(4),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        event.title,
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 14.5,
                          fontFamily: 'Cairo',
                          color: theme.colorScheme.onSurface,
                        ),
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                      decoration: BoxDecoration(
                        color: catColor.withOpacity(0.1),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        categoryAr,
                        style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w700, color: catColor, fontFamily: 'Cairo'),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Row(
                  children: [
                    Icon(
                      event.timeNeedsConfirm
                          ? CupertinoIcons.exclamationmark_circle
                          : CupertinoIcons.time,
                      size: 13,
                      color: event.timeNeedsConfirm
                          ? const Color(0xFFD97706)
                          : theme.colorScheme.onSurfaceVariant,
                    ),
                    const SizedBox(width: 5),
                    Flexible(
                      child: GestureDetector(
                        onTap: event.timeNeedsConfirm ? () => _pickEventTime(index) : null,
                        child: Text(
                          event.timeNeedsConfirm
                              ? 'الوقت مش واضح — اضغط تختار الوقت'
                              : timeStr,
                          style: TextStyle(
                            fontSize: 11.5,
                            color: event.timeNeedsConfirm
                                ? const Color(0xFFD97706)
                                : theme.colorScheme.onSurfaceVariant,
                            fontWeight: event.timeNeedsConfirm ? FontWeight.w700 : FontWeight.normal,
                            fontFamily: 'Cairo',
                          ),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    GestureDetector(
                      onTap: event.durationNeedsConfirm ? () => _pickEventDuration(index) : null,
                      child: Text(
                        event.durationNeedsConfirm
                            ? 'المدة: مش محددة'
                            : '(${event.durationMinutes} دقيقة)',
                        style: TextStyle(
                          fontSize: 11,
                          color: event.durationNeedsConfirm
                              ? const Color(0xFFD97706)
                              : theme.colorScheme.onSurfaceVariant,
                          fontWeight: event.durationNeedsConfirm ? FontWeight.w700 : FontWeight.normal,
                          fontFamily: 'Cairo',
                        ),
                      ),
                    ),
                  ],
                ),
                if (event.category == 'appointment' ||
                    event.category == 'class_lesson' ||
                    event.category == 'study_session') ...[
                  const SizedBox(height: 4),
                  Text(
                    '${event.subjectName != null ? "المادة: ${event.subjectName} " : ""}'
                    '${event.instructorOrPlace != null ? "• المكان/الأستاذ: ${event.instructorOrPlace}" : "• المكان: مش محدد"}',
                    style: TextStyle(
                      fontSize: 11.5,
                      color: event.instructorOrPlace == null
                          ? const Color(0xFF9CA3AF)
                          : const Color(0xFF4F46E5),
                      fontFamily: 'Cairo',
                    ),
                  ),
                ],
              ],
            ),
          ),
          IconButton(
            icon: const Icon(CupertinoIcons.trash, size: 17, color: Color(0xFFEF4444)),
            onPressed: () => setState(() => _events.removeAt(index)),
          ),
        ],
      ),
    );
  }

  Widget _buildTransactionCard(ParsedTransactionItem tx, int index) {
    final theme = Theme.of(context);
    final isIncome = tx.type == 'income';
    final color = isIncome ? const Color(0xFF10B981) : const Color(0xFFEF4444);
    final needsFix = tx.amountNeedsConfirm || tx.dateNeedsConfirm;
    final dateLabel = tx.dateNeedsConfirm
        ? 'التاريخ: مش محدد'
        : '${tx.transactionDate.day}/${tx.transactionDate.month}';
    final parts = <String>[
      'التصنيف: ${tx.category}',
      dateLabel,
      if (tx.amountNeedsConfirm) 'المبلغ: مش محدد',
    ];

    return GestureDetector(
      onTap: needsFix ? () => _fixTransaction(index) : null,
      child: Container(
        margin: const EdgeInsets.only(bottom: 8),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: theme.colorScheme.surface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: theme.colorScheme.outlineVariant),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(theme.brightness == Brightness.dark ? 0.2 : 0.02),
              blurRadius: 8,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Row(
          children: [
            CircleAvatar(
              radius: 18,
              backgroundColor: color.withOpacity(0.12),
              child: Icon(
                isIncome ? CupertinoIcons.arrow_down_left : CupertinoIcons.arrow_up_right,
                color: color,
                size: 16,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    tx.note.isNotEmpty ? tx.note : (isIncome ? 'إيراد مالي' : 'مصروف شخصي'),
                    style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5, fontFamily: 'Cairo', color: theme.colorScheme.onSurface),
                  ),
                  Text(
                    parts.join(' • '),
                    style: TextStyle(
                      fontSize: 11.5,
                      color: needsFix ? const Color(0xFFEF4444) : theme.colorScheme.onSurfaceVariant,
                      fontWeight: needsFix ? FontWeight.w700 : FontWeight.normal,
                      fontFamily: 'Cairo',
                    ),
                  ),
                ],
              ),
            ),
            Text(
              tx.amountNeedsConfirm
                  ? '؟'
                  : '${isIncome ? "+" : "-"}${tx.amount.toStringAsFixed(0)} ${tx.currency}',
              style: TextStyle(
                fontWeight: FontWeight.w800,
                fontSize: 14.5,
                color: tx.amountNeedsConfirm ? const Color(0xFFEF4444) : color,
                fontFamily: 'Cairo',
              ),
            ),
            IconButton(
              icon: const Icon(CupertinoIcons.trash, size: 17, color: Color(0xFFEF4444)),
              onPressed: () => setState(() => _transactions.removeAt(index)),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildProjectCard(ParsedProjectItem pr, int index) {
    final theme = Theme.of(context);
    String d(DateTime t) => '${t.day}/${t.month}';
    final remaining = pr.totalAmount > 0 ? (pr.totalAmount - pr.receivedAmount).clamp(0, double.infinity) : 0;
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: theme.colorScheme.outlineVariant),
      ),
      child: Row(
        children: [
          const CircleAvatar(
            radius: 18,
            backgroundColor: Color(0x1F0EA5E9),
            child: Icon(CupertinoIcons.briefcase_fill, color: Color(0xFF0EA5E9), size: 16),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(pr.title,
                    style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5, fontFamily: 'Cairo', color: theme.colorScheme.onSurface)),
                Text('العميل: ${pr.client.isEmpty ? 'غير محدد' : pr.client} • التسليم ${d(pr.dueDate)}',
                    style: TextStyle(fontSize: 11.5, color: theme.colorScheme.onSurfaceVariant, fontFamily: 'Cairo')),
                Text(
                  pr.totalAmount > 0
                      ? 'استلمت ${pr.receivedAmount.toStringAsFixed(0)} • المتبقي ${remaining.toStringAsFixed(0)} جنيه'
                      : 'استلمت ${pr.receivedAmount.toStringAsFixed(0)} جنيه (الإجمالي غير محدد)',
                  style: TextStyle(fontSize: 11.5, color: theme.colorScheme.onSurfaceVariant, fontFamily: 'Cairo'),
                ),
              ],
            ),
          ),
          IconButton(
            icon: const Icon(CupertinoIcons.trash, size: 17, color: Color(0xFFEF4444)),
            onPressed: () => setState(() => _projects.removeAt(index)),
          ),
        ],
      ),
    );
  }

  Widget _buildCommitmentCard(ParsedCommitmentItem c, int index) {
    final theme = Theme.of(context);
    const color = Color(0xFF7C3AED);
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: theme.colorScheme.outlineVariant),
      ),
      child: Row(
        children: [
          const CircleAvatar(
            radius: 18,
            backgroundColor: Color(0x1F7C3AED),
            child: Icon(CupertinoIcons.arrow_2_circlepath, color: color, size: 16),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(c.title,
                    style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5, fontFamily: 'Cairo', color: theme.colorScheme.onSurface)),
                if (c.needsMonths)
                  InkWell(
                    onTap: () => _pickCommitmentMonths(index),
                    child: Text(
                      '${_money(c.totalAmount)} على كام شهر؟ اضغط واكتب العدد',
                      style: const TextStyle(
                          fontSize: 12,
                          color: Color(0xFF7C3AED),
                          fontWeight: FontWeight.w700,
                          fontFamily: 'Cairo'),
                    ),
                  )
                else ...[
                  Text(
                    '${_money(c.monthlyAmount)} كل شهر • ${c.totalMonths} شهور • يوم ${c.dueDay}',
                    style: TextStyle(fontSize: 11.5, color: theme.colorScheme.onSurfaceVariant, fontFamily: 'Cairo'),
                  ),
                  Text(
                    'النهاردة بيتسجل مصروف ${_money(c.monthlyAmount)}، والباقي ${_money(c.monthlyAmount * (c.totalMonths - 1))} التزام عليك',
                    style: TextStyle(fontSize: 11.5, color: theme.colorScheme.onSurfaceVariant, fontFamily: 'Cairo'),
                  ),
                  if (c.totalAmount > 0 &&
                      (c.totalAmount - c.monthlyAmount * c.totalMonths).abs() >=
                          0.01)
                    Text(
                      'آخر دفعة ${_money(c.totalAmount - c.monthlyAmount * (c.totalMonths - 1))}، عشان المجموع يبقى ${_money(c.totalAmount)}',
                      style: TextStyle(fontSize: 11.5, color: theme.colorScheme.onSurfaceVariant, fontFamily: 'Cairo'),
                    ),
                ],
              ],
            ),
          ),
          IconButton(
            icon: const Icon(CupertinoIcons.trash, size: 17, color: Color(0xFFEF4444)),
            onPressed: () => setState(() => _commitments.removeAt(index)),
          ),
        ],
      ),
    );
  }

  Widget _buildDebtCard(ParsedDebtItem debt, int index) {
    final theme = Theme.of(context);
    String dirAr = 'لك عنده';
    Color dirColor = const Color(0xFF10B981);

    if (debt.direction == 'borrowed_from_them') {
      dirAr = 'عليك له';
      dirColor = const Color(0xFFEF4444);
    } else if (debt.direction == 'repayment_received') {
      dirAr = 'سداد مستلم';
      dirColor = const Color(0xFF059669);
    } else if (debt.direction == 'repayment_paid') {
      dirAr = 'سداد مدفوع';
      dirColor = const Color(0xFF2563EB);
    }

    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: theme.colorScheme.outlineVariant),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(theme.brightness == Brightness.dark ? 0.2 : 0.02),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Row(
        children: [
          CircleAvatar(
            radius: 18,
            backgroundColor: dirColor.withOpacity(0.12),
            child: Icon(CupertinoIcons.person_crop_circle, color: dirColor, size: 18),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        debt.personName,
                        style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5, fontFamily: 'Cairo', color: theme.colorScheme.onSurface),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    const SizedBox(width: 6),
                    Flexible(
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                        decoration: BoxDecoration(
                          color: dirColor.withOpacity(0.1),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          dirAr,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w700, color: dirColor, fontFamily: 'Cairo'),
                        ),
                      ),
                    ),
                  ],
                ),
                if (debt.note != null && debt.note!.isNotEmpty)
                  Text(
                    debt.note!,
                    style: TextStyle(fontSize: 11.5, color: theme.colorScheme.onSurfaceVariant, fontFamily: 'Cairo'),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
              ],
            ),
          ),
          Text(
            '${debt.amount.toStringAsFixed(0)} ج.م',
            style: TextStyle(
              fontWeight: FontWeight.w800,
              fontSize: 14.5,
              color: dirColor,
              fontFamily: 'Cairo',
            ),
          ),
          IconButton(
            icon: const Icon(CupertinoIcons.trash, size: 17, color: Color(0xFFEF4444)),
            onPressed: () => setState(() => _debts.removeAt(index)),
          ),
        ],
      ),
    );
  }
}
