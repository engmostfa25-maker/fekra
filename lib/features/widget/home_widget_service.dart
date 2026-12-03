import 'package:flutter/foundation.dart';
import 'package:home_widget/home_widget.dart';

import '../../models/fekra_models.dart';
import '../../providers/fekra_provider.dart';

/// Pushes balance + today's spend to the Android home screen widget.
class HomeWidgetService {
  HomeWidgetService._();

  static Future<void> update(FekraState s) async {
    // Android widget only. iOS needs a WidgetKit extension (Xcode work, not yet built).
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return;
    try {
      final now = DateTime.now();
      final todaySpend = s.transactions
          .where((t) =>
              t.type == TransactionType.expense &&
              t.date.year == now.year &&
              t.date.month == now.month &&
              t.date.day == now.day)
          .fold<double>(0, (sum, t) => sum + t.amount);
      final cur = s.profile.currency;
      // Respect the privacy mask on the home screen too.
      await HomeWidget.saveWidgetData<String>(
        'widget_balance',
        s.hideBalances ? 'الرصيد: •••' : 'الرصيد: ${s.availableBalance.toStringAsFixed(0)} $cur',
      );
      await HomeWidget.saveWidgetData<String>(
        'widget_today',
        s.hideBalances
            ? 'مصاريف النهاردة: •••'
            : 'مصاريف النهاردة: ${todaySpend.toStringAsFixed(0)} $cur',
      );
      await HomeWidget.updateWidget(androidName: 'FekraBalanceWidget');
    } catch (e) {
      debugPrint('HomeWidgetService.update failed: $e');
    }
  }
}
