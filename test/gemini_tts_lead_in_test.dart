import 'dart:typed_data';

import 'package:fekra/features/voice_call/services/gemini_tts_service.dart';
import 'package:flutter_test/flutter_test.dart';

/// A 16-bit PCM WAV: [ms] of a rising tone at [rate], with an optional extra
/// chunk placed between the format and the audio, like the metadata Gemini
/// can put there.
Uint8List _wav({
  int rate = 24000,
  int ms = 500,
  int channels = 1,
  int amplitude = 8000,
  String? extraChunk,
  Uint8List? extraBody,
}) {
  final frames = rate * ms ~/ 1000;
  final blockAlign = channels * 2;
  final dataLen = frames * blockAlign;
  final extra = extraBody ?? Uint8List(0);
  final extraLen = extraChunk == null ? 0 : 8 + extra.length + (extra.length.isOdd ? 1 : 0);
  final total = 12 + 24 + extraLen + 8 + dataLen;
  final bytes = Uint8List(total);
  final bd = ByteData.sublistView(bytes);

  void ascii(int at, String s) {
    for (var i = 0; i < s.length; i++) {
      bytes[at + i] = s.codeUnitAt(i);
    }
  }

  ascii(0, 'RIFF');
  bd.setUint32(4, total - 8, Endian.little);
  ascii(8, 'WAVE');

  ascii(12, 'fmt ');
  bd.setUint32(16, 16, Endian.little);
  bd.setUint16(20, 1, Endian.little); // PCM
  bd.setUint16(22, channels, Endian.little);
  bd.setUint32(24, rate, Endian.little);
  bd.setUint32(28, rate * blockAlign, Endian.little);
  bd.setUint16(32, blockAlign, Endian.little);
  bd.setUint16(34, 16, Endian.little);

  var at = 36;
  if (extraChunk != null) {
    ascii(at, extraChunk);
    bd.setUint32(at + 4, extra.length, Endian.little);
    bytes.setRange(at + 8, at + 8 + extra.length, extra);
    at += 8 + extra.length + (extra.length.isOdd ? 1 : 0);
  }

  ascii(at, 'data');
  bd.setUint32(at + 4, dataLen, Endian.little);
  at += 8;
  for (var f = 0; f < frames; f++) {
    // A steady tone: every window of the audio is loud, so a window of silence
    // at the front can only be the lead-in.
    final v = (amplitude * (f % 24 < 12 ? 1 : -1));
    for (var c = 0; c < channels; c++) {
      bd.setInt16(at + (f * channels + c) * 2, v, Endian.little);
    }
  }
  return bytes;
}

int _dataStart(Uint8List wav) => GeminiTtsService.layout(wav)!.dataStart;

void main() {
  group('lead-in silence', () {
    test('the reply starts with silence and the first word follows it', () {
      final original = _wav(rate: 24000, ms: 500);
      final padded = GeminiTtsService.withLeadIn(original, ms: 300);

      // 300 ms at 24 kHz mono 16-bit is 7200 frames, 14400 bytes.
      const pad = 14400;
      expect(padded.length, original.length + pad);

      final start = _dataStart(padded);
      for (var i = 0; i < pad; i++) {
        expect(padded[start + i], 0, reason: 'byte $i of the lead-in is not silent');
      }
      // Every sample of the reply is still there, in order, right after it.
      expect(
        padded.sublist(start + pad),
        original.sublist(_dataStart(original)),
      );
    });

    test('the header still describes the file it belongs to', () {
      final original = _wav(rate: 24000, ms: 500);
      final padded = GeminiTtsService.withLeadIn(original, ms: 300);
      final bd = ByteData.sublistView(padded);

      expect(bd.getUint32(4, Endian.little), padded.length - 8,
          reason: 'RIFF size must cover the whole file');
      final layout = GeminiTtsService.layout(padded)!;
      expect(layout.dataSize, padded.length - layout.dataStart,
          reason: 'the data chunk must cover the lead-in and the reply');
      expect(layout.rate, 24000);
    });

    test('the default lead-in is the one the service plays', () {
      final original = _wav(rate: 24000, ms: 500);
      final padded = GeminiTtsService.withLeadIn(original);
      final expectedFrames = (24000 * GeminiTtsService.leadInMs / 1000).round();
      expect(padded.length, original.length + expectedFrames * 2);
      expect(GeminiTtsService.leadInMs, 300);
    });

    test('a stereo reply keeps both channels in step', () {
      final original = _wav(rate: 24000, ms: 200, channels: 2);
      final padded = GeminiTtsService.withLeadIn(original, ms: 100);
      const pad = 2400 * 4; // 100 ms of 2-channel 16-bit frames
      final start = _dataStart(padded);
      expect(padded.length, original.length + pad);
      expect(padded.sublist(start + pad), original.sublist(_dataStart(original)));
    });

    test('a metadata chunk before the audio survives', () {
      final original = _wav(
        rate: 24000,
        ms: 200,
        extraChunk: 'LIST',
        extraBody: Uint8List.fromList('INFOISFT'.codeUnits),
      );
      final padded = GeminiTtsService.withLeadIn(original, ms: 300);
      final originalStart = _dataStart(original);
      final start = _dataStart(padded);
      // Every chunk before the audio is copied as it was (the RIFF size at
      // bytes 4..8 is the one field that has to change).
      // (the data chunk's own size changes too, so compare up to its id)
      expect(padded.sublist(12, originalStart - 8),
          original.sublist(12, originalStart - 8));
      expect(String.fromCharCodes(padded.sublist(12, 16)), 'fmt ');
      // The silence goes where the audio was, so the audio moves by its length.
      expect(start, originalStart);
      expect(padded.sublist(start + 14400), original.sublist(originalStart));
    });

    test('an odd-sized chunk does not shift the audio', () {
      final original = _wav(
        rate: 24000,
        ms: 200,
        extraChunk: 'LIST',
        extraBody: Uint8List.fromList([1, 2, 3]), // odd, padded to 4 on disk
      );
      final padded = GeminiTtsService.withLeadIn(original, ms: 300);
      expect(
        padded.sublist(_dataStart(padded) + 14400),
        original.sublist(_dataStart(original)),
      );
    });

    test('audio that is not a PCM WAV is played as it arrived', () {
      final notWav = Uint8List.fromList(List<int>.generate(2048, (i) => i % 251));
      expect(GeminiTtsService.withLeadIn(notWav), same(notWav));
    });
  });

  group('the avatar follows the sound, not the play button', () {
    test('the lead-in reads as silence and the words still read as speech', () {
      final original = _wav(rate: 24000, ms: 1000);
      final padded = GeminiTtsService.withLeadIn(original, ms: 300);

      final before = GeminiTtsService.envelope(original);
      final after = GeminiTtsService.envelope(padded);
      expect(after.length, greaterThan(before.length));

      // 40 ms windows: 300 ms of lead-in is the first 7 whole windows.
      for (var i = 0; i < 7; i++) {
        expect(after[i], lessThan(0.01), reason: 'window $i should be silent');
      }
      expect(after.reduce((a, b) => a > b ? a : b), greaterThan(0.9),
          reason: 'the reply itself is still there and still loud');
    });
  });

  group('the words sent to the engine keep their opening', () {
    test('leading markup goes, the first word stays', () {
      expect(
        GeminiTtsService.clean('  **أهلاً** يا مصطفى، إزيك؟'),
        'أهلاً يا مصطفى، إزيك؟',
      );
      expect(GeminiTtsService.clean('> تمام، هنبدأ'), 'تمام، هنبدأ');
    });

    test('a long reply is cut at the end, never at the start', () {
      final long = '${'أول كلمة. '}${'كلام كتير جدا ' * 80}';
      final cleaned = GeminiTtsService.clean(long);
      expect(cleaned.startsWith('أول كلمة.'), isTrue);
      expect(cleaned.length, lessThanOrEqualTo(601));
    });
  });
}
