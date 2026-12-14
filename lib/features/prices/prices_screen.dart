import 'package:flutter/material.dart';

import 'prices_api.dart';
import 'prices_models.dart';

/// الذهب والدولار: الأسعار بتتسحب مرة كل يوم على السيرفر وتتخزّن لكل الناس.
class PricesScreen extends StatefulWidget {
  const PricesScreen({super.key, this.api});

  /// للاختبار: مصدر وهمي بدل Supabase.
  final PricesApi? api;

  @override
  State<PricesScreen> createState() => _PricesScreenState();
}

class _PricesScreenState extends State<PricesScreen> {
  PriceSnapshot? _snapshot;
  bool _loading = true;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _failed = false;
    });
    try {
      final api = widget.api ?? SupabasePricesApi();
      final snapshot = await api.latest();
      if (!mounted) return;
      setState(() {
        _snapshot = snapshot;
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _failed = true;
      });
    }
  }

  static const List<String> _months = [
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
    'ديسمبر',
  ];

  String _stamp(DateTime at) {
    final h = at.hour.toString().padLeft(2, '0');
    final m = at.minute.toString().padLeft(2, '0');
    return '${at.day} ${_months[at.month - 1]} $h:$m';
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    Widget card({required Widget child}) => Container(
          margin: const EdgeInsets.only(bottom: 12),
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: theme.colorScheme.surface,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: theme.colorScheme.outlineVariant),
          ),
          child: child,
        );

    Widget priceRow(String label, String value) => Padding(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Row(
            children: [
              Expanded(child: Text(label, style: const TextStyle(fontSize: 14))),
              Text(value,
                  style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
            ],
          ),
        );

    final snapshot = _snapshot;

    return Scaffold(
      appBar: AppBar(
        title: const Text('الذهب والدولار'),
        actions: [
          IconButton(
            tooltip: 'تحديث',
            onPressed: _loading ? null : _load,
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
              children: [
                if (_failed || snapshot == null)
                  card(
                    child: Text(
                      _failed
                          ? 'مش قادر أجيب الأسعار دلوقتي. جرّب تحديث لما النت يرجع.'
                          : 'لسه مفيش أسعار مسجلة. الأسعار بتتسحب مرة كل يوم الصبح.',
                      style: TextStyle(
                          fontSize: 13, color: theme.colorScheme.onSurfaceVariant, height: 1.6),
                    ),
                  )
                else ...[
                  card(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          children: [
                            const Expanded(
                              child: Text('الذهب للجرام',
                                  style:
                                      TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                            ),
                            Text('جنيه مصري',
                                style: TextStyle(
                                    fontSize: 12,
                                    color: theme.colorScheme.onSurfaceVariant)),
                          ],
                        ),
                        const SizedBox(height: 8),
                        priceRow('عيار 24', PriceSnapshot.thousands(snapshot.gram24)),
                        priceRow('عيار 21', PriceSnapshot.thousands(snapshot.gram21)),
                        priceRow('عيار 18', PriceSnapshot.thousands(snapshot.gram18)),
                        const SizedBox(height: 6),
                        Text('الأونصة العالمية ${PriceSnapshot.thousands(snapshot.goldUsdOz)} دولار',
                            style: TextStyle(
                                fontSize: 12, color: theme.colorScheme.onSurfaceVariant)),
                      ],
                    ),
                  ),
                  card(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        const Text('الدولار',
                            style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                        const SizedBox(height: 8),
                        priceRow('الدولار الواحد', '${snapshot.dollarLabel} جنيه'),
                      ],
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    child: Text(
                      'آخر تحديث ${_stamp(snapshot.fetchedAt)}. ده السعر العالمي محوّل للجنيه، والسوق المصري بيزود عليه.',
                      style: TextStyle(
                          fontSize: 12,
                          color: theme.colorScheme.onSurfaceVariant,
                          height: 1.6),
                    ),
                  ),
                  const SizedBox(height: 6),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    child: Text(
                      'أسعار العملة من exchangerate-api.com',
                      style: TextStyle(
                          fontSize: 11,
                          color: theme.colorScheme.onSurfaceVariant,
                          // اسم الموقع لاتيني، والخط عربي.
                          fontFamilyFallback: const ['Roboto']),
                    ),
                  ),
                ],
              ],
            ),
    );
  }
}
