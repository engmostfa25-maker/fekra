import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fekra/widgets/aurora_avatar.dart';

void main() {
  testWidgets('render avatar states', (tester) async {
    tester.view.physicalSize = const Size(1600, 520);
    tester.view.devicePixelRatio = 1;
    await tester.pumpWidget(MaterialApp(
      debugShowCheckedModeBanner: false,
      home: Scaffold(
        backgroundColor: const Color(0xFF0F1115),
        body: Center(
          child: RepaintBoundary(
            key: const Key('sheet'),
            child: Container(
              color: const Color(0xFF0F1115),
              padding: const EdgeInsets.all(16),
              child: Wrap(
                spacing: 8,
                children: [
                  for (final s in AvatarState.values) AuroraAvatar(state: s, size: 200, animate: false),
                ],
              ),
            ),
          ),
        ),
      ),
    ));
    await tester.pump(const Duration(seconds: 1));
    await expectLater(find.byKey(const Key('sheet')), matchesGoldenFile('avatar_states.png'));
  });
}
