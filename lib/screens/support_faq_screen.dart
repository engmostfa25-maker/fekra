import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import '../features/support/support_contact.dart';

/// أسئلة شائعة قصيرة: ستة أسئلة، كل إجابة بتقعد في شاشة واحدة.
class SupportFaqScreen extends StatelessWidget {
  const SupportFaqScreen({Key? key}) : super(key: key);

  static const _items = <({String q, String a})>[
    (
      q: 'الاشتراك بيتجدد لوحده؟ وإزاي ألغيه؟',
      a: 'اشتراك فكرة Pro بيتدفع من Google Play وبيتجدد تلقائي كل مدة.\n\n'
          'تلغيه من متجر Play: الحساب ← المدفوعات والاشتراكات ← الاشتراكات ← فكرة Pro ← إلغاء.\n\n'
          'الإلغاء بيوقف التجديد بس، وباقي الباقة شغال لحد آخر يوم دفعته.',
    ),
    (
      q: 'الأذان أو التنبيهات مش بتظهر؟',
      a: 'اتأكد من تلات حاجات:\n\n'
          '١. إذن التنبيهات مفتوح للتطبيق من إعدادات الموبايل.\n'
          '٢. صوت الأذان شغال من إعدادات فكرة ← الصلوات.\n'
          '٣. التطبيق مش متقيّد في البطارية (Battery optimization) عشان التنبيه ميوصلهوش تأخير.',
    ),
    (
      q: 'غيّرت الموبايل، بياناتي هترجع؟',
      a: 'سجّل دخول بنفس رقم الموبايل، وكل حاجة بترجع من حسابك: المواعيد، المصاريف، خطة المهارات، والصورة والـ CV اللي رفعتهم.\n\n'
          'لو نزّلت التطبيق جديد، سيب النت شغال أول دقيقة بعد الدخول لحد ما البيانات تنزل.',
    ),
    (
      q: 'ميرا ردت غلط أو فهمتني غلط؟',
      a: 'عدّل الجواب من الشاشة نفسها، أو قول لميرا "صحّح" واكتب الصح.\n\n'
          'ولو الحاجة اتكررت، ابعت "ابلغ عن مشكلة" من هنا بالنص اللي قلته، وإحنا نشوفها.',
    ),
    (
      q: 'بياناتي مين بيشوفها؟',
      a: 'بياناتك متشفرة على جهازك، وبتتزامن على حسابك انت بس.\n\n'
          'مفيش حد في الفريق بيقرأ ملفاتك أو رسايلك. وتقدر تحذف حسابك وكل حاجته من الإعدادات ← حذف الحساب.',
    ),
    (
      q: 'مش لاقي حاجة أو عندي اقتراح؟',
      a: 'كلّمنا على واتساب من زرار "كلّمنا على واتساب" فوق، والرسالة بتتفتح وفيها إصدار التطبيق ونوع الموبايل عشان نوصل للحل أسرع.',
    ),
  ];

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final onSurface = theme.colorScheme.onSurface;
    final muted = theme.colorScheme.onSurfaceVariant;
    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      appBar: AppBar(title: const Text('أسئلة شائعة')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
        children: [
          Text(
            'أكتر حاجة بتتسأل. لو سؤالك مش هنا، كلّمنا على واتساب.',
            style: TextStyle(fontSize: 12.5, height: 1.5, color: muted),
          ),
          const SizedBox(height: 14),
          for (final item in _items)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Material(
                color: theme.colorScheme.surface,
                clipBehavior: Clip.antiAlias,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                  side: BorderSide(color: onSurface.withValues(alpha: 0.08)),
                ),
                child: Theme(
                  data: theme.copyWith(dividerColor: Colors.transparent),
                  child: ExpansionTile(
                    tilePadding:
                        const EdgeInsets.symmetric(horizontal: 14, vertical: 2),
                    childrenPadding: const EdgeInsets.fromLTRB(14, 0, 14, 14),
                    iconColor: const Color(0xFF007AFF),
                    collapsedIconColor: muted,
                    title: Text(
                      item.q,
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        fontFamily: 'Cairo',
                        color: onSurface,
                      ),
                    ),
                    children: [
                      Align(
                        alignment: Alignment.centerRight,
                        child: Text(
                          item.a,
                          style: TextStyle(
                            fontSize: 12.5,
                            height: 1.7,
                            fontFamily: 'Cairo',
                            color: muted,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          const SizedBox(height: 6),
          Center(
            child: CupertinoButton(
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
              color: const Color(0xFF25D366),
              borderRadius: BorderRadius.circular(16),
              onPressed: () => openSupportWhatsApp(),
              child: const Text(
                'كلّمنا على واتساب',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  fontFamily: 'Cairo',
                  color: Colors.white,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
