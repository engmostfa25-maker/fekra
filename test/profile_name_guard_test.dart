import 'package:fekra/features/sync/state_merge.dart';
import 'package:fekra/models/fekra_models.dart';
import 'package:fekra/providers/fekra_provider.dart';
import 'package:fekra/services/auth_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Map<String, dynamic> snap(Map<String, dynamic> profile) => {
        'profile': profile,
        'events': [],
        'transactions': [],
        'people': [],
        'commitments': [],
        'goals': [],
        'projects': [],
      };

  test('بروفايل فيه اسم جوجل بس بيتعامل كفاضي في بوابة الكتابة', () {
    final local = snap({'fullName': 'Mr Mostafa', 'profession': '', 'monthlySalary': 0});
    final remote = snap({
      'fullName': 'مصطفي ابو الدهب',
      'profession': 'مبرمج',
      'specialization': 'مبرمج',
      'monthlySalary': 12000,
    });
    expect(isBlankProfile(local), isTrue, reason: 'الاسم لوحده مش بروفايل');
    expect(wouldWipeProfile(local, remote), isTrue, reason: 'الكتابة لازم تتوقف');
    expect(isBlankProfile(remote), isFalse);
  });

  test('دخول جوجل ما بيكتبش اسم العرض فوق الاسم الحقيقي', () async {
    SharedPreferences.setMockInitialValues({});
    final n = FekraNotifier();
    await n.hydrateFromLocalAndDb();
    n.updateProfile(n.state.profile.copyWith(fullName: 'مصطفي ابو الدهب'));

    n.completeAuth(const AuthResult(userId: 'u1', provider: 'google', displayName: 'Mr Mostafa'));
    expect(n.state.profile.fullName, 'مصطفي ابو الدهب');
  });

  test('لو البروفايل مفيهوش اسم، اسم جوجل بيملاه', () async {
    SharedPreferences.setMockInitialValues({});
    final n = FekraNotifier();
    await n.hydrateFromLocalAndDb();
    n.completeAuth(const AuthResult(userId: 'u1', provider: 'google', displayName: 'Mr Mostafa'));
    expect(n.state.profile.fullName, 'Mr Mostafa');
  });
}

// ignore: unused_element
void _bulkDeleteGuards() {}
