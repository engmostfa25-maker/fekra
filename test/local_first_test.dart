import 'package:fekra/models/fekra_models.dart';
import 'package:fekra/providers/fekra_provider.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// أولوية الجهاز: أي كتابة بتتحفظ محليًا الأول، والنت مجرد إنه بيوصّلها.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('كتابة من غير نت بتتحفظ على الجهاز وبترجع بعد إعادة التشغيل', () async {
    SharedPreferences.setMockInitialValues({});
    final first = FekraNotifier();
    await first.hydrateFromLocalAndDb();
    first.updateProfile(first.state.profile.copyWith(
      fullName: 'مصطفي',
      specialization: 'مبرمج',
      profession: 'مبرمج',
    ));
    first.addTransaction(
      type: TransactionType.expense,
      amount: 75,
      category: 'طعام وشراب',
      description: 'أوفلاين',
    );

    // «إعادة تشغيل»: كائن جديد بيقرا من نفس التخزين المحلي، ومفيش أي شبكة.
    final second = FekraNotifier();
    await second.hydrateFromLocalAndDb();

    expect(second.state.profile.specialization, 'مبرمج');
    expect(second.state.profile.fullName, 'مصطفي');
    expect(second.state.transactions.any((t) => t.description == 'أوفلاين'), isTrue);
  });

  test('كل كتابة بتتسجل محليًا فورًا حتى لو المزامنة ما اشتغلتش', () async {
    SharedPreferences.setMockInitialValues({});
    final n = FekraNotifier();
    await n.hydrateFromLocalAndDb();
    final before = n.state.transactions.length;
    n.addTransaction(
      type: TransactionType.expense,
      amount: 40,
      category: 'مواصلات',
      description: 'تاكسي',
    );
    expect(n.state.transactions.length, before + 1);

    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString('fekra_app_state_v1') ?? '';
    expect(raw.contains('تاكسي'), isTrue, reason: 'الكتابة اتخزنت على الجهاز');
  });
}
