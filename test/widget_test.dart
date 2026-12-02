import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:fekra/main.dart';

void main() {
  testWidgets('Smoke test', (WidgetTester tester) async {
    await tester.pumpWidget(const ProviderScope(child: FekraApp()));
    expect(find.byType(FekraApp), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 700));
  });
}
