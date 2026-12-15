import 'package:flutter/foundation.dart';
import 'package:workmanager/workmanager.dart';

import '../../database/app_database.dart';
import '../ai_router/services/smart_reminder_service.dart';

/// تسليح التنبيهات من غير ما المستخدم يفتح التطبيق.
///
/// المشكلة اللي بيحلها: التنبيهات بتتسلح لعدد أيام محدود، وبتتجدد أول ما
/// التطبيق يفتح. لو العميل قفل التطبيق أسبوع، الأيام اللي بعده بتعدي من غير
/// تنبيه — وده أول شكوى من العملاء.
///
/// الحل: مهمة دورية من WorkManager (النظام بيشغّلها بنفسه) بتقرا المواعيد من
/// قاعدة البيانات المحلية وتعيد تسليحها. مفيش شبكة، ومفيش فتح للتطبيق، والشغل
/// نفسه أجزاء من الثانية.
const String kRearmTask = 'fekra.rearm_reminders';
const String kRearmUniqueName = 'fekra-rearm-reminders';

/// كل ١٢ ساعة: أقل من كده مفيش فايدة (التنبيهات بتتسلح لأيام مش لساعات)،
/// وأكتر من كده بيخلّي الفجوة كبيرة لو الجهاز كان مقفول.
const Duration kRearmFrequency = Duration(hours: 12);

/// نقطة الدخول اللي WorkManager بينادي عليها في isolate لوحده.
@pragma('vm:entry-point')
void backgroundRearmDispatcher() {
  Workmanager().executeTask((task, inputData) async {
    if (task != kRearmTask) return true;
    return runRearmTask();
  });
}

/// الشغل نفسه، مفصول عن الـdispatcher عشان يتختبر من غير WorkManager.
Future<bool> runRearmTask() async {
  AppDatabase? db;
  try {
    await SmartReminderService.initialize();
    db = AppDatabase();
    final armed = await SmartReminderService.rescheduleUpcomingEvents(db);
    debugPrint('Background rearm: $armed reminder(s) armed');
    return true;
  } catch (e) {
    debugPrint('Background rearm failed: $e');
    return false;
  } finally {
    try {
      await db?.close();
    } catch (_) {}
  }
}

/// بيسجّل المهمة الدورية. آمن إنه يتنادى كل مرة التطبيق يفتح:
/// [ExistingPeriodicWorkPolicy.keep] مابيعملش مهمة جديدة لو موجودة.
Future<void> registerBackgroundRearm() async {
  if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return;
  try {
    await Workmanager().initialize(backgroundRearmDispatcher);
    await Workmanager().registerPeriodicTask(
      kRearmUniqueName,
      kRearmTask,
      frequency: kRearmFrequency,
      // قراءة محلية بس: مفيش نت مطلوب، ومفيش شحن مطلوب.
      constraints: Constraints(networkType: NetworkType.notRequired),
      existingWorkPolicy: ExistingPeriodicWorkPolicy.keep,
      backoffPolicy: BackoffPolicy.linear,
      backoffPolicyDelay: const Duration(minutes: 30),
    );
  } catch (e) {
    debugPrint('Background rearm registration failed: $e');
  }
}

/// بعد ما إذن التنبيهات الدقيقة يتفعّل، التنبيهات اللي اتسلحت تقريبية بتبقى
/// محتاجة إعادة تسليح دقيقة. بيرجّع عدد اللي اتسلح.
Future<int> rearmAfterExactPermission() async {
  AppDatabase? db;
  try {
    db = AppDatabase();
    return await SmartReminderService.rescheduleUpcomingEvents(db);
  } catch (e) {
    debugPrint('Rearm after exact permission failed: $e');
    return 0;
  } finally {
    try {
      await db?.close();
    } catch (_) {}
  }
}
