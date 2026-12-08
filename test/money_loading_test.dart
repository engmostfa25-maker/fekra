import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:fekra/providers/fekra_provider.dart';
import 'package:fekra/screens/dashboard.dart';
import 'package:fekra/screens/wallet.dart';

/// حساب لسه ما وصلش: زي أول فريم على تثبيت جديد.
class _NotSynced extends FekraNotifier {}

/// نفس الحساب بعد ما نسخة السيرفر نزلت.
class _Synced extends FekraNotifier {
  _Synced() {
    state = state.copyWith(
      cloudSynced: true,
      profile: state.profile.copyWith(
        fullName: 'مصطفي ابو الدهب',
        profession: 'مبرمج',
        specialization: 'مبرمج',
        monthlySalary: 12000,
      ),
    );
  }
}

Widget _app(FekraNotifier notifier, Widget screen) => ProviderScope(
      overrides: [fekraProvider.overrideWith((ref) => notifier)],
      child: MaterialApp(
        home: Directionality(textDirection: TextDirection.rtl, child: screen),
      ),
    );

/// أي نص فيه «0 ج.م» كرقم لوحده. «12000 ج.م» مش داخل في الحسبة.
final _zeroMoney = RegExp(r'(^|\s)0(\.0+)?\s*ج\.م');

List<String> _texts(WidgetTester t) => t
    .widgetList<Text>(find.byType(Text))
    .map((w) => w.data ?? '')
    .where((s) => s.isNotEmpty)
    .toList();

void main() {
  testWidgets('الرئيسية: مفيش أي رقم فلوس بصفر قبل أول مزامنة', (t) async {
    await t.pumpWidget(_app(_NotSynced(), const DashboardScreen()));
    await t.pump(const Duration(milliseconds: 300));

    final texts = _texts(t);
    expect(texts.where(_zeroMoney.hasMatch), isEmpty,
        reason: 'قبل المزامنة مفيش صفر يتعرض');
    expect(texts.any((s) => s.contains('…')), isTrue,
        reason: 'المكان بيتشغل بعلامة تحميل');
    expect(texts.any((s) => s.contains('بنجيب رصيدك')), isTrue);
    // الشيت بيستنى المزامنة بمهلة 8 ثواني؛ بنسيبها تخلص عشان مفيش مؤقت عالق.
    await t.pump(const Duration(seconds: 9));
  });

  testWidgets('الرئيسية: بعد المزامنة الأرقام الحقيقية بتظهر', (t) async {
    await t.pumpWidget(_app(_Synced(), const DashboardScreen()));
    await t.pump(const Duration(milliseconds: 300));

    final texts = _texts(t);
    expect(texts.any((s) => s.contains('12000 ج.م')), isTrue);
    expect(texts.any((s) => s.contains('…')), isFalse);
    await t.pump(const Duration(seconds: 9));
  });

  testWidgets('المحفظة: مفيش أي رقم فلوس بصفر قبل أول مزامنة', (t) async {
    await t.pumpWidget(_app(_NotSynced(), const WalletScreen()));
    await t.pump(const Duration(milliseconds: 300));

    final texts = _texts(t);
    expect(texts.where(_zeroMoney.hasMatch), isEmpty);
    expect(texts.any((s) => s.contains('…')), isTrue);
  });

  testWidgets('المحفظة: بعد المزامنة الأرقام الحقيقية بتظهر', (t) async {
    await t.pumpWidget(_app(_Synced(), const WalletScreen()));
    await t.pump(const Duration(milliseconds: 300));

    final texts = _texts(t);
    expect(texts.any((s) => s.contains('12000 ج.م')), isTrue);
    expect(texts.any((s) => s.contains('…')), isFalse);
  });
}
