import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../models/fekra_models.dart';
import '../../../providers/fekra_provider.dart';
import 'profile_restore.dart';

/// البروفايل فيه الحد الأدنى اللي الإعداد السريع بيجمعه؟
bool profileLooksComplete(UserProfile p) =>
    p.fullName.trim().isNotEmpty && p.monthlySalary > 0;

/// بعد تسجيل الدخول: بنقرا البروفايل الأول، وبعدها بنقرر.
///
/// المستخدم المسجل قبل كده وبروفايله كامل بيدخل التطبيق على طول ومش بيشوف
/// الإعداد السريع تاني. الإعداد السريع بيظهر بس لو فيه حاجة أساسية ناقصة.
Future<String> routeAfterAuth(WidgetRef ref) async {
  var ready = false;
  try {
    // سقف زمني: لو الفحص علّق لأي سبب، بنقرر من اللي على الجهاز بدل ما
    // المستخدم يقف على شاشة فاضية.
    ready = await ProfileRestore.alreadySetUp()
        .timeout(const Duration(seconds: 6), onTimeout: () => false);
  } catch (_) {
    // مفيش نت: بنقرر من اللي على الجهاز.
  }
  if (!ready) {
    try {
      ready = profileLooksComplete(ref.read(fekraProvider).profile);
    } catch (_) {}
  }
  return ready ? '/dashboard' : '/quick-setup';
}
