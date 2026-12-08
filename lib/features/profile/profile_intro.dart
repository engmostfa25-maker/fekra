/// قرار فتح شيت «خلّي ميرا تعرفك».
///
/// الشيت ده خطوة اختيارية بعد التسجيل، وبيتفتح مرة واحدة بس. حساب الأدمن
/// بيستخدم التطبيق كأداة إدارة، فمش محتاج الخطوة دي خالص، والبروفايل
/// المكتمل مش محتاجها كمان.
library;

bool shouldShowProfileIntro({
  required bool isAdmin,
  required bool seen,
  required String specialization,
}) {
  if (isAdmin) return false;
  if (seen) return false;
  return specialization.trim().isEmpty;
}
