import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../models/fekra_models.dart';

/// سؤال ميرا الواحد بعد ما حركة برّه التطبيق تخلّي الرصيد بالسالب.
///
/// «إزاي ده حصل؟» — سؤال واحد، مرة واحدة، ومعاه حلين جاهزين: تعديل الحركة أو
/// تسجيل دخل. لو قال السبب بيتسجل في ملاحظة الحركة. ولو مردش أو قفل الشاشة،
/// مابنسألش تاني عن نفس الحركة (المعرّف بيتحفظ في التفضيلات).
class NegativeBalanceAskCard extends StatefulWidget {
  const NegativeBalanceAskCard({
    super.key,
    required this.tx,
    required this.currency,
    required this.onEdit,
    required this.onSaveReason,
    required this.onRecordIncome,
  });

  final FekraTransaction tx;
  final String currency;
  final VoidCallback onEdit;
  final void Function(String reason) onSaveReason;
  final void Function(double amount, String reason) onRecordIncome;

  static const _askedKey = 'fekra_negative_asked_v1';

  @override
  State<NegativeBalanceAskCard> createState() => _NegativeBalanceAskCardState();
}

class _NegativeBalanceAskCardState extends State<NegativeBalanceAskCard> {
  final _reason = TextEditingController();
  bool _checked = false;
  bool _hidden = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final p = await SharedPreferences.getInstance();
      final asked = p.getStringList(NegativeBalanceAskCard._askedKey) ?? const [];
      if (!mounted) return;
      setState(() {
        _hidden = asked.contains(widget.tx.id);
        _checked = true;
      });
    } catch (_) {
      if (mounted) setState(() => _checked = true);
    }
  }

  Future<void> _markAsked() async {
    try {
      final p = await SharedPreferences.getInstance();
      final asked = p.getStringList(NegativeBalanceAskCard._askedKey) ?? <String>[];
      if (!asked.contains(widget.tx.id)) {
        asked.add(widget.tx.id);
        // بنحتفظ بآخر ٥٠ معرّف بس.
        final kept = asked.length > 50 ? asked.sublist(asked.length - 50) : asked;
        await p.setStringList(NegativeBalanceAskCard._askedKey, kept);
      }
    } catch (_) {}
  }

  String get _reasonText => _reason.text.trim();

  Future<void> _answer({required bool edit}) async {
    final reason = _reasonText;
    if (reason.isNotEmpty) widget.onSaveReason(reason);
    await _markAsked();
    if (!mounted) return;
    setState(() => _hidden = true);
    if (edit) {
      widget.onEdit();
      return;
    }
    final amount = await _askAmount();
    if (amount != null && amount > 0) {
      widget.onRecordIncome(amount, reason);
    }
  }

  Future<double?> _askAmount() async {
    final ctrl = TextEditingController();
    return showDialog<double>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('تسجيل دخل', style: TextStyle(fontFamily: 'Cairo')),
        content: TextField(
          controller: ctrl,
          keyboardType: TextInputType.number,
          decoration: InputDecoration(
            labelText: 'المبلغ (${widget.currency})',
            labelStyle: const TextStyle(fontFamily: 'Cairo'),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('إلغاء', style: TextStyle(fontFamily: 'Cairo')),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, double.tryParse(ctrl.text.trim())),
            child: const Text('سجّل', style: TextStyle(fontFamily: 'Cairo')),
          ),
        ],
      ),
    );
  }

  @override
  void dispose() {
    _reason.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!_checked || _hidden) return const SizedBox.shrink();
    final theme = Theme.of(context);
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(top: 10),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('ميرا: إزاي ده حصل؟',
              style: TextStyle(
                  fontFamily: 'Cairo', fontSize: 13.5, fontWeight: FontWeight.w700)),
          const SizedBox(height: 8),
          TextField(
            controller: _reason,
            style: const TextStyle(fontFamily: 'Cairo', fontSize: 13),
            decoration: InputDecoration(
              isDense: true,
              hintText: 'اكتب السبب (اختياري)',
              hintStyle: const TextStyle(fontFamily: 'Cairo', fontSize: 12.5),
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
            ),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: FilledButton(
                  onPressed: () => _answer(edit: false),
                  child: const Text('سجّل دخل',
                      style: TextStyle(fontFamily: 'Cairo', fontSize: 12.5)),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: OutlinedButton(
                  onPressed: () => _answer(edit: true),
                  child: const Text('عدّل الحركة',
                      style: TextStyle(fontFamily: 'Cairo', fontSize: 12.5)),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
