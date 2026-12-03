import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Spoken replies from Gemini TTS (via the companion-tts edge function).
/// Returns false on any problem so the caller can fall back to device TTS.
class GeminiTtsService {
  static AudioPlayer? _player;
  static final Map<String, Uint8List> _cache = {};
  static final List<String> _order = [];
  static int _token = 0;
  static Timer? _levelTimer;

  /// Live loudness (0..1) of the Gemini audio being played, in sync with
  /// playback. -1 when nothing from Gemini is playing.
  static final ValueNotifier<double> level = ValueNotifier<double>(-1);

  /// Loudness per 40 ms window of a 16-bit mono PCM WAV, normalised to 0..1.
  @visibleForTesting
  static List<double> envelope(Uint8List wav) {
    if (wav.length < 48) return const [];
    final bd = ByteData.sublistView(wav);
    final rate = bd.getUint32(24, Endian.little);
    var offset = 12;
    var dataStart = -1;
    var dataLen = 0;
    while (offset + 8 <= wav.length) {
      final id = String.fromCharCodes(wav.sublist(offset, offset + 4));
      final size = bd.getUint32(offset + 4, Endian.little);
      if (id == 'data') {
        dataStart = offset + 8;
        dataLen = math.min(size, wav.length - dataStart);
        break;
      }
      offset += 8 + size;
    }
    if (dataStart < 0 || rate < 8000) return const [];
    final win = (rate * 0.04).round();
    final total = dataLen ~/ 2;
    final out = <double>[];
    var peak = 1e-6;
    for (var i = 0; i + win <= total; i += win) {
      var sum = 0.0;
      for (var j = 0; j < win; j++) {
        final v = bd.getInt16(dataStart + (i + j) * 2, Endian.little) / 32768.0;
        sum += v * v;
      }
      final rms = math.sqrt(sum / win);
      out.add(rms);
      if (rms > peak) peak = rms;
    }
    return [
      for (final v in out) math.pow((v / peak).clamp(0.0, 1.0), 0.7).toDouble()
    ];
  }

  static void _startLevels(List<double> env) {
    _levelTimer?.cancel();
    if (env.isEmpty) return;
    final sw = Stopwatch()..start();
    var smooth = 0.0;
    _levelTimer = Timer.periodic(const Duration(milliseconds: 40), (_) {
      final i = sw.elapsedMilliseconds ~/ 40;
      final target = i < env.length ? env[i] : 0.0;
      smooth += (target - smooth) * 0.6;
      level.value = smooth;
    });
  }

  static void _stopLevels() {
    _levelTimer?.cancel();
    _levelTimer = null;
    level.value = -1;
  }

  static String clean(String text) {
    var t = text
        .replaceAll(
            RegExp(r'[\u{1F000}-\u{1FFFF}\u{2600}-\u{27BF}\u{FE0F}]',
                unicode: true),
            '')
        .replaceAll(RegExp(r'[*_`#>]+'), '')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
    if (t.length > 600) {
      final cut = t.lastIndexOf(RegExp(r'[.!؟?،,]'), 600);
      t = t.substring(0, cut > 200 ? cut + 1 : 600);
    }
    return t;
  }

  /// Plays [text]. [onStart]/[onEnd] drive the speaking indicator.
  /// Returns true if Gemini audio started playing.
  static Future<bool> speak(String text,
      {VoidCallback? onStart, VoidCallback? onEnd}) async {
    final spoken = clean(text);
    if (spoken.isEmpty) return true;
    try {
      if (Supabase.instance.client.auth.currentSession == null) return false;
    } catch (_) {
      return false;
    }
    final token = ++_token;
    try {
      var bytes = _cache[spoken];
      if (bytes == null) {
        final res = await Supabase.instance.client.functions.invoke(
            'companion-tts',
            body: {'text': spoken}).timeout(const Duration(seconds: 14));
        dynamic data = res.data;
        if (data is String) data = jsonDecode(data);
        if (res.status < 200 ||
            res.status >= 300 ||
            data is! Map ||
            data['audio'] is! String) return false;
        bytes = base64Decode(data['audio'] as String);
        if (bytes.length < 1000) return false;
        _cache[spoken] = bytes;
        _order.add(spoken);
        if (_order.length > 12) _cache.remove(_order.removeAt(0));
      }
      if (token != _token) return true; // a newer request or stop() took over
      final player = _player ??= AudioPlayer();
      await player.stop();
      player.onPlayerComplete.first.then((_) {
        if (token == _token) {
          _stopLevels();
          onEnd?.call();
        }
      });
      onStart?.call();
      final env = envelope(bytes);
      await player.play(BytesSource(bytes, mimeType: 'audio/wav'));
      if (token == _token) _startLevels(env);
      return true;
    } catch (e) {
      debugPrint('Gemini TTS failed, falling back to device voice: $e');
      return false;
    }
  }

  static Future<void> stop() async {
    _token++;
    _stopLevels();
    try {
      await _player?.stop();
    } catch (_) {}
  }
}
