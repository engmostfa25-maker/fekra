import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fekra/features/ai_companion/widgets/live_avatar_stage.dart';
import 'package:fekra/features/voice_call/services/gemini_tts_service.dart';
import 'package:fekra/features/ai_companion/widgets/brand_mark_avatar.dart';
import 'package:fekra/widgets/aurora_avatar.dart' show AvatarState;

Uint8List _wav(List<int> samples, {int rate = 24000}) {
  final data = ByteData(samples.length * 2);
  for (var i = 0; i < samples.length; i++) {
    data.setInt16(i * 2, samples[i], Endian.little);
  }
  final h = ByteData(44);
  void tag(int o, String t) {
    for (var i = 0; i < 4; i++) {
      h.setUint8(o + i, t.codeUnitAt(i));
    }
  }

  tag(0, 'RIFF');
  h.setUint32(4, 36 + data.lengthInBytes, Endian.little);
  tag(8, 'WAVE');
  tag(12, 'fmt ');
  h.setUint32(16, 16, Endian.little);
  h.setUint16(20, 1, Endian.little);
  h.setUint16(22, 1, Endian.little);
  h.setUint32(24, rate, Endian.little);
  h.setUint32(28, rate * 2, Endian.little);
  h.setUint16(32, 2, Endian.little);
  h.setUint16(34, 16, Endian.little);
  tag(36, 'data');
  h.setUint32(40, data.lengthInBytes, Endian.little);
  return Uint8List.fromList(
      [...h.buffer.asUint8List(), ...data.buffer.asUint8List()]);
}

void main() {
  test('envelope follows loud and quiet parts of a wav', () {
    final loud = [
      for (var i = 0; i < 24000; i++) (20000 * math.sin(i * 0.2)).round()
    ];
    final quiet = List<int>.filled(24000, 0);
    final env = GeminiTtsService.envelope(_wav([...loud, ...quiet]));
    expect(env.length, 50);
    expect(env.first, greaterThan(0.9));
    expect(env.last, lessThan(0.05));
  });

  test('envelope is empty for junk', () {
    expect(GeminiTtsService.envelope(Uint8List(10)), isEmpty);
  });

  testWidgets('live stage shows caption and reacts to taps for each state',
      (tester) async {
    var taps = 0;
    final level = ValueNotifier<double>(0.5);
    for (final st in [
      AvatarState.listening,
      AvatarState.thinking,
      AvatarState.speaking,
      AvatarState.idle
    ]) {
      await tester.pumpWidget(MaterialApp(
        home: Scaffold(
          body: LiveAvatarStage(
              state: st,
              level: level,
              caption: 'أهلا $st',
              hint: 'x',
              onAvatarTap: () => taps++),
        ),
      ));
      await tester.pump(const Duration(milliseconds: 100));
      level.value = 0.9;
      await tester.pump(const Duration(milliseconds: 50));
      expect(find.text('أهلا $st'), findsOneWidget);
    }
    await tester.tap(find.byType(BrandMarkAvatar));
    expect(taps, 1);
  });
}
