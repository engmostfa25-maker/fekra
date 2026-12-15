// أول تجربة: الشاشة فاضية، ولازم يبقى فيه طريقة يضيف عادة منها.
import 'package:fekra/features/ideas/ideas_logic.dart';
import 'package:fekra/features/ideas/ideas_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('من غير عادات: زرار «أضف أول عادة» بيضيف العادة', (tester) async {
    String? added;
    await tester.pumpWidget(MaterialApp(
      home: Directionality(
        textDirection: TextDirection.rtl,
        child: Scaffold(
          body: HabitsCard(
            habits: const [],
            today: DateTime(2026, 12, 15),
            onAdd: (t) => added = t,
          ),
        ),
      ),
    ));
    expect(find.text('أضف أول عادة'), findsOneWidget);
    await tester.tap(find.text('أضف أول عادة'));
    await tester.pumpAndSettle();
    expect(find.text('عادة جديدة'), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'قراية ١٠ صفحات');
    await tester.tap(find.text('أضف'));
    await tester.pumpAndSettle();
    expect(added, 'قراية ١٠ صفحات');
  });

  testWidgets('دوسة طويلة على العادة بتسأل قبل المسح', (tester) async {
    Habit? removed;
    final habit = Habit(id: 'h1', title: 'مشي', done: {DateTime(2026, 12, 15)});
    await tester.pumpWidget(MaterialApp(
      home: Directionality(
        textDirection: TextDirection.rtl,
        child: Scaffold(
          body: HabitsCard(
            habits: [habit],
            today: DateTime(2026, 12, 15),
            onRemove: (h) => removed = h,
          ),
        ),
      ),
    ));
    await tester.longPress(find.text('مشي'));
    await tester.pumpAndSettle();
    expect(find.text('تشيل «مشي»؟'), findsOneWidget);
    await tester.tap(find.text('شيلها'));
    await tester.pumpAndSettle();
    expect(removed?.id, 'h1');
  });
}
