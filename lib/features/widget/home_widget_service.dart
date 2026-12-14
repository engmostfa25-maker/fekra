import 'package:flutter/foundation.dart';
import 'package:home_widget/home_widget.dart';

import '../../core/content/stage_vocabulary.dart';
import '../../models/fekra_models.dart';
import '../../providers/fekra_provider.dart';
import '../daily_brief/services/daily_brief_service.dart';

/// بيكتب اللي الويدجت بيعرضه على الشاشة الرئيسية.
///
/// الويدجت مالوش أي منطق خاص بيه: أهم حاجة النهاردة بتيجي من نفس دالة الموجز
/// ([DailyBrief.build])، عشان الويدجت والموجز ميختلفوش على الأولوية.
/// الكتابة بتحصل مع كل تغيير في الحالة (مصروف، موعد، إعداد)، فالأرقام مش
/// هتقدم؛ وأقرب ميعاد بيتحسب في الويدجت نفسه من قايمة المواعيد وقت الرسم.
class HomeWidgetService {
  HomeWidgetService._();

  /// نص الأولوية لما تكون الفلوس هي السبب، عشان إخفاء الأرصدة ميسربش رقم.
  static const _moneyRiskReason = 'الحد الشهري في خطر قبل آخر الشهر';

  static Future<void> update(FekraState s) async {
    // أندرويد بس. iOS محتاج WidgetKit extension، لسه مش مبني.
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return;
    try {
      final now = DateTime.now();

      final brief = DailyBrief.build(
        state: s,
        now: now,
        stage: educationStageFrom(s.profile.educationStage),
      );

      // الأولوية: لو الفلوس هي السبب والمستخدم مخبي الأرصدة، بنقوله السبب
      // من غير الرقم.
      final priority =
          s.hideBalances && brief.priorityReason == _moneyRiskReason
              ? 'قلل صرف النهاردة، الحد الشهري في خطر'
              : brief.priority;

      // المواعيد الجاية: الويدجت بيختار منها أول واحد لسه مجاش وقت الرسم،
      // فلو التطبيق مقفول ساعات ميعرضش ميعاد عدى.
      // نسخة للودجت، بس مولدة من نفس المصدر (eventsOn) وبتتحدث كل مرة
      // المصدر بيتغير — مش مكان تاني بيحسب لوحده.
      final upcoming = s
          .eventsBetween(now, now.add(const Duration(days: 14)))
          .where((e) => !e.isCompleted && e.startTime.isAfter(now))
          .toList()
        ..sort((a, b) => a.startTime.compareTo(b.startTime));
      final events = upcoming
          .take(8)
          .map((e) =>
              '${e.startTime.millisecondsSinceEpoch}|${e.title.replaceAll('|', '·')}')
          .join('\n');

      final budget = s.settings.monthlyBudgetLimit;
      final money = s.hideBalances
          ? 'فاضلك: •••'
          : 'فاضلك ${s.availableForDisplay.toStringAsFixed(0)} ${s.profile.currency}';
      final moneySub = s.hideBalances || budget <= 0
          ? ''
          : 'صرفت ${s.totalExpenses.toStringAsFixed(0)} من ${budget.toStringAsFixed(0)}';

      await HomeWidget.saveWidgetData<String>('widget_priority', priority);
      // وقت الميعاد اللي الأولوية اختارته، عشان الويدجت ميكررش نفس الميعاد
      // في سطر "أقرب ميعاد".
      await HomeWidget.saveWidgetData<String>(
        'widget_priority_epoch',
        (brief.priorityAt?.millisecondsSinceEpoch ?? 0).toString(),
      );
      await HomeWidget.saveWidgetData<String>('widget_events', events);
      await HomeWidget.saveWidgetData<String>('widget_money', money);
      await HomeWidget.saveWidgetData<String>('widget_money_sub', moneySub);
      await HomeWidget.saveWidgetData<bool>(
          'widget_show_balance', s.settings.widgetShowBalance);
      await HomeWidget.saveWidgetData<bool>(
          'widget_show_next', s.settings.widgetShowNextEvent);
      await HomeWidget.saveWidgetData<bool>(
          'widget_show_quick', s.settings.widgetShowQuickActions);

      // الويدجت القديم (الرصيد ومصاريف النهاردة) لسه شغال بنفس الداتا.
      final todaySpend = s.transactions
          .where((t) =>
              t.type == TransactionType.expense &&
              t.date.year == now.year &&
              t.date.month == now.month &&
              t.date.day == now.day)
          .fold<double>(0, (sum, t) => sum + t.amount);
      await HomeWidget.saveWidgetData<String>(
        'widget_balance',
        s.hideBalances
            ? 'الرصيد: •••'
            : 'الرصيد: ${s.availableForDisplay.toStringAsFixed(0)} ${s.profile.currency}',
      );
      await HomeWidget.saveWidgetData<String>(
        'widget_today',
        s.hideBalances
            ? 'مصاريف النهاردة: •••'
            : 'مصاريف النهاردة: ${todaySpend.toStringAsFixed(0)} ${s.profile.currency}',
      );

      await HomeWidget.updateWidget(androidName: 'FekraBriefWidget');
      await HomeWidget.updateWidget(androidName: 'FekraBalanceWidget');
    } catch (e) {
      debugPrint('HomeWidgetService.update failed: $e');
    }
  }
}
