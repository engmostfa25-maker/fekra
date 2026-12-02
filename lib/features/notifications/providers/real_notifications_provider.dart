import 'package:drift/drift.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../../../database/app_database.dart';
import '../../../models/fekra_models.dart';
import '../../../providers/fekra_provider.dart';
import '../models/real_notification_model.dart';

final realNotificationsProvider = Provider<List<FekraRealNotification>>((ref) {
  final fekraState = ref.watch(fekraProvider);
  final items = <FekraRealNotification>[];
  final now = DateTime.now();

  // 1. Genuine Events due today (uncompleted)
  final todayStart = DateTime(now.year, now.month, now.day);
  final todayEnd = todayStart.add(const Duration(days: 1, hours: 2));

  for (final ev in fekraState.events) {
    if (!ev.isCompleted) {
      if (ev.startTime.isAfter(todayStart.subtract(const Duration(hours: 3))) &&
          ev.startTime.isBefore(todayEnd)) {
        final timeStr = DateFormat('h:mm a', 'ar').format(ev.startTime);
        items.add(
          FekraRealNotification(
            id: 'event_${ev.id}',
            title: ev.title,
            body: 'ميعاد مسجل اليوم الساعة $timeStr',
            type: RealNotificationType.event,
            icon: CupertinoIcons.calendar_today,
            color: const Color(0xFF2563EB),
            relatedId: ev.id,
            confirmLabel: 'تم الإنجاز',
            dismissLabel: 'عرض',
            onConfirm: () async {
              ref.read(fekraProvider.notifier).toggleEventCompleted(ev.id);
              try {
                final db = ref.read(appDatabaseProvider);
                await (db.update(db.eventsTable)..where((t) => t.id.equals(ev.id))).write(
                  const EventsTableCompanion(isCompleted: Value(true)),
                );
              } catch (_) {}
            },
          ),
        );
      }
    }
  }

  // 2. Genuine People Balances & Debts
  for (final p in fekraState.people) {
    if (p.netBalance < -0.01) {
      items.add(
        FekraRealNotification(
          id: 'debt_owe_${p.id}',
          title: 'دين مستحق عليك لـ ${p.name}',
          body: 'المبلغ المطلوب سداده: ${p.netBalance.abs().toStringAsFixed(0)} ${fekraState.profile.currency}',
          type: RealNotificationType.debt,
          icon: CupertinoIcons.exclamationmark_circle_fill,
          color: const Color(0xFFEF4444),
          relatedId: p.id,
          confirmLabel: 'سداد كامل',
          dismissLabel: 'تعديل',
          onConfirm: () async {
            ref.read(fekraProvider.notifier).updatePersonBalance(p.id, p.netBalance.abs(), 'سداد دين بالكامل');
          },
        ),
      );
    } else if (p.netBalance > 0.01) {
      items.add(
        FekraRealNotification(
          id: 'debt_collect_${p.id}',
          title: 'مستحقات لك عند ${p.name}',
          body: 'المبلغ المطلوب تحصيله: ${p.netBalance.toStringAsFixed(0)} ${fekraState.profile.currency}',
          type: RealNotificationType.debt,
          icon: CupertinoIcons.arrow_down_left_circle_fill,
          color: const Color(0xFF10B981),
          relatedId: p.id,
          confirmLabel: 'تم التحصيل',
          dismissLabel: 'تذكير',
          onConfirm: () async {
            ref.read(fekraProvider.notifier).updatePersonBalance(p.id, -p.netBalance, 'تحصيل دين بالكامل');
          },
        ),
      );
    }
  }

  // 3. Genuine Payday Alert (ONLY if today is payday and not logged yet)
  final profile = fekraState.profile;
  if (profile.monthlySalary > 0 && now.day == profile.salaryDay) {
    final alreadyAdded = fekraState.transactions.any((tx) =>
        tx.type == TransactionType.income &&
        tx.category == 'الراتب' &&
        tx.date.year == now.year &&
        tx.date.month == now.month &&
        tx.date.day == now.day);
    if (!alreadyAdded) {
      items.add(
        FekraRealNotification(
          id: 'salary_${now.year}_${now.month}',
          title: 'تأكيد نزول الراتب الشهري',
          body: 'اليوم موعد راتبك (${profile.monthlySalary.toStringAsFixed(0)} ${profile.currency}). هل تم استلامه في حسابك؟',
          type: RealNotificationType.salary,
          icon: CupertinoIcons.money_dollar_circle_fill,
          color: const Color(0xFF059669),
          confirmLabel: 'تأكيد الإيداع',
          dismissLabel: 'تأجيل',
          onConfirm: () async {
            ref.read(fekraProvider.notifier).addTransaction(
                  type: TransactionType.income,
                  amount: profile.monthlySalary,
                  category: 'الراتب',
                  description: 'نزول الراتب الشهري',
                );
          },
        ),
      );
    }
  }

  // 4. Nightly Review (ONLY if night 21:00+ and user enabled nightly check-in)
  final settings = fekraState.settings;
  if (settings.nightlyCheckIn && now.hour >= settings.nightlyHour) {
    items.add(
      FekraRealNotification(
        id: 'nightly_${now.year}_${now.month}_${now.day}',
        title: 'المراجعة المسائية للمصاريف',
        body: 'سجلت حتى الآن ${fekraState.totalExpenses.toStringAsFixed(0)} ${profile.currency} اليوم. هل توجد مصاريف إضافية لم تُسجل؟',
        type: RealNotificationType.nightlyReview,
        icon: CupertinoIcons.moon_stars_fill,
        color: const Color(0xFF8B5CF6),
        confirmLabel: 'إغلاق مراجعة اليوم',
        dismissLabel: 'إضافة الآن',
        onConfirm: () async {},
      ),
    );
  }

  return items;
});

final realNotificationCountProvider = Provider<int>((ref) {
  return ref.watch(realNotificationsProvider).length;
});
