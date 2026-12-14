// ميرا بتسأل «إزاي ده حصل؟» مرة واحدة بس، ومعاها الحلين.
import 'package:fekra/features/wallet/widgets/negative_balance_ask_card.dart';
import 'package:fekra/models/fekra_models.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

final _tx = FekraTransaction(
  id: 'tx-1',
  type: TransactionType.expense,
  amount: 5000,
  category: 'بنك',
  description: 'خصم بنك',
  date: DateTime(2026, 12, 15),
);

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  testWidgets('السؤال بيظهر مرة واحدة ومعاه الحلين', (tester) async {
    var edited = false;
    String? reasonSaved;
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: NegativeBalanceAskCard(
          tx: _tx,
          currency: 'ج.م',
          onEdit: () => edited = true,
          onSaveReason: (r) => reasonSaved = r,
          onRecordIncome: (a, r) {},
        ),
      ),
    ));
    await tester.pumpAndSettle();
    expect(find.text('ميرا: إزاي ده حصل؟'), findsOneWidget);
    expect(find.text('سجّل دخل'), findsOneWidget);
    expect(find.text('عدّل الحركة'), findsOneWidget);

    await tester.enterText(find.byType(TextField), 'سحب على الماكينة');
    await tester.tap(find.text('عدّل الحركة'));
    await tester.pumpAndSettle();
    expect(edited, isTrue);
    expect(reasonSaved, 'سحب على الماكينة');
    // اختفت بعد ما اتسألت
    expect(find.text('ميرا: إزاي ده حصل؟'), findsNothing);

    // ومابتظهرش تاني لنفس الحركة
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: NegativeBalanceAskCard(
          tx: _tx,
          currency: 'ج.م',
          onEdit: () {},
          onSaveReason: (_) {},
          onRecordIncome: (_, __) {},
        ),
      ),
    ));
    await tester.pumpAndSettle();
    expect(find.text('ميرا: إزاي ده حصل؟'), findsNothing);
  });
}
