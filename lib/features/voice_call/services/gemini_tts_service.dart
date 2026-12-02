import 'dart:async';
import 'dart:convert';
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

  static String clean(String text) {
    var t = text
        .replaceAll(RegExp(r'[\u{1F000}-\u{1FFFF}\u{2600}-\u{27BF}\u{FE0F}]', unicode: true), '')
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
  static Future<bool> speak(String text, {VoidCallback? onStart, VoidCallback? onEnd}) async {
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
        final res = await Supabase.instance.client.functions
            .invoke('companion-tts', body: {'text': spoken})
            .timeout(const Duration(seconds: 14));
        dynamic data = res.data;
        if (data is String) data = jsonDecode(data);
        if (res.status < 200 || res.status >= 300 || data is! Map || data['audio'] is! String) return false;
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
        if (token == _token) onEnd?.call();
      });
      onStart?.call();
      await player.play(BytesSource(bytes, mimeType: 'audio/wav'));
      return true;
    } catch (e) {
      debugPrint('Gemini TTS failed, falling back to device voice: $e');
      return false;
    }
  }

  static Future<void> stop() async {
    _token++;
    try {
      await _player?.stop();
    } catch (_) {}
  }
}
