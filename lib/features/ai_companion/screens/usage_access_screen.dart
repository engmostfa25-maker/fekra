import 'package:flutter/material.dart';
import '../services/usage_service.dart';

/// Explains what phone-usage reading does, asks for agreement, then sends the
/// user to the system Usage access screen. Nothing is read before both steps.
class UsageAccessScreen extends StatefulWidget {
  const UsageAccessScreen({super.key});

  @override
  State<UsageAccessScreen> createState() => _UsageAccessScreenState();
}

class _UsageAccessScreenState extends State<UsageAccessScreen> with WidgetsBindingObserver {
  bool _consent = false;
  bool _granted = false;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _refresh();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _refresh();
  }

  Future<void> _refresh() async {
    final consent = await UsageService.hasConsent();
    final granted = await UsageService.hasAccess();
    if (!mounted) return;
    setState(() {
      _consent = consent;
      _granted = granted;
      _loading = false;
    });
  }

  Future<void> _agree() async {
    await UsageService.setConsent(true);
    final granted = await UsageService.hasAccess();
    if (!granted) await UsageService.openSettings();
    await _refresh();
  }

  Future<void> _turnOff() async {
    await UsageService.setConsent(false);
    await _refresh();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final active = _consent && _granted;
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        appBar: AppBar(title: const Text('وقت استخدام الموبايل')),
        body: _loading
            ? const Center(child: CircularProgressIndicator())
            : ListView(
                padding: const EdgeInsets.all(20),
                children: [
                  Text(
                    active
                        ? 'شغّال. فكرة بتشوف وقتك على الموبايل النهارده.'
                        : 'خلّي فكرة تشوف وقتك على الموبايل',
                    style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    'عشان تساعدك تستغل يومك، فكرة تقدر تعرف إنت قضيت كام ساعة على الموبايل النهارده وأكتر تلات تطبيقات.',
                    style: theme.textTheme.bodyLarge,
                  ),
                  const SizedBox(height: 16),
                  _Block(
                    title: 'اللي بيتقري',
                    body: 'إجمالي وقت استخدام الموبايل النهارده، وأسماء أكتر تلات تطبيقات ووقت كل واحد.',
                  ),
                  _Block(
                    title: 'اللي مش بيتقري أبداً',
                    body: 'محتوى التطبيقات، الرسائل، المحادثات، الصور، أو المواقع اللي بتفتحها.',
                  ),
                  _Block(
                    title: 'فين بتروح الأرقام',
                    body: 'الحسابات بتتم على موبايلك. الأرقام دي (إجمالي الوقت وأكتر تلات تطبيقات) بتتبعت للمساعد وقت ما تتكلم معاه بس، عشان يرد عليك بيها، ومش بتتحفظ لوحدها.',
                  ),
                  _Block(
                    title: 'لازم إذنك مرتين',
                    body: 'موافقتك هنا، وبعدها تفعّل "الوصول لبيانات الاستخدام" لفكرة من إعدادات أندرويد. تقدر تقفلها في أي وقت من هنا أو من الإعدادات.',
                  ),
                  const SizedBox(height: 16),
                  if (_consent && !_granted)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: Text(
                        'وافقت، بس لسه الإذن مش مفعّل في إعدادات أندرويد. لحد ما تفعّله فكرة مش هتشوف وقت الاستخدام، وكل حاجة تانية شغالة عادي.',
                        style: theme.textTheme.bodyMedium?.copyWith(color: theme.colorScheme.error),
                      ),
                    ),
                  if (!active) ...[
                    FilledButton(
                      onPressed: _agree,
                      child: Text(_consent ? 'افتح إعدادات الإذن' : 'موافق، افتح الإعدادات'),
                    ),
                    const SizedBox(height: 8),
                    OutlinedButton(
                      onPressed: () => Navigator.of(context).maybePop(),
                      child: const Text('مش دلوقتي'),
                    ),
                  ] else
                    OutlinedButton(onPressed: _turnOff, child: const Text('اقفلها')),
                ],
              ),
      ),
    );
  }
}

class _Block extends StatelessWidget {
  final String title;
  final String body;
  const _Block({required this.title, required this.body});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700)),
          const SizedBox(height: 2),
          Text(body, style: theme.textTheme.bodyMedium),
        ],
      ),
    );
  }
}
