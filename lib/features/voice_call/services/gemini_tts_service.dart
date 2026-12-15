import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;

import 'package:audioplayers/audioplayers.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Spoken replies from Gemini TTS (via the companion-tts edge function).
/// Returns false on any problem so the caller can fall back to device TTS.
class GeminiTtsService {
  static AudioPlayer? _player;
  static bool _contextApplied = false;
  static final Map<String, Uint8List> _cache = {};
  static final List<String> _order = [];
  static int _token = 0;
  static Timer? _levelTimer;

  /// Silence put in front of every reply, in milliseconds.
  ///
  /// The phone needs a moment to move its audio route from the microphone that
  /// was just recording to media playback, and whatever plays during that
  /// moment never reaches the speaker. The words must not be in that window,
  /// so the reply starts with silence and the first word lands after it.
  static const int leadInMs = 300;

  /// أقصى وقت نستنى فيه مسار الصوت. لو عدّى، بنقول الرد برضه ونسجّل إن
  /// البوابة هي اللي فتحته، عشان التيرن ما يعلّقش لو الراوت اتزنق.
  static const Duration routeTimeout = Duration(seconds: 2);

  /// بوّابة المسار في الاختبارات: بنستبدل الـpre-roll بمحاكاة بتاخد وقت.
  @visibleForTesting
  static Future<void> Function()? preRollOverride;

  /// أول جملة مش بتتقال غير لما مسار الصوت يبقى شغال فعلاً.
  ///
  /// المشكلة اللي بتحصل على الموبايل: بعد ما المستخدم يخلص كلام، السماعة
  /// بترجع من مسار المايك. أي صوت بيتشغّل في اللحظة دي بيضيع، وأول كلمة في
  /// الرد كانت بتضيع معاه. الصمت اللي في أول الملف (leadInMs) كان بيغطي
  /// جزء من التحويل، ومدة ثابتة مش ضمان: على أجهزة التحويل فيها بياخد
  /// أطول، فأول جملة كانت بتتبلع.
  ///
  /// هنا بنستنى حاجة تحصل فعلاً: بنشغّل [preRoll] (سكوت قصير) ونستنى
  /// تشغيله يخلص. لما التشغيل يخلص يبقى المسار شغال ومفيش حاجة هتضيع،
  /// وبعدها بنبدأ الرد. لو عدّى [routeTimeout] بنكمّل برضه وبنسجّل.
  @visibleForTesting
  static Future<bool> startFirstSentence({
    required Future<void> Function() preRoll,
    required Future<void> Function() start,
    Duration timeout = routeTimeout,
    void Function()? onTimeout,
  }) async {
    var routeLive = true;
    try {
      await preRoll().timeout(timeout);
    } on TimeoutException {
      routeLive = false;
      onTimeout?.call();
    } catch (e) {
      routeLive = false;
      debugPrint('TTS pre-roll failed, playing anyway: $e');
    }
    await start();
    return routeLive;
  }

  /// سكوت قصير بنفس مسار الصوت، بنستنى تشغيله يخلص.
  static Future<void> _preRoll(AudioPlayer player) async {
    if (player.state == PlayerState.playing ||
        player.state == PlayerState.paused) {
      await player.stop();
    }
    final silent = _silentWav(const Duration(milliseconds: 120));
    final done = player.onPlayerComplete.first;
    await player.setSource(BytesSource(silent, mimeType: 'audio/wav'));
    await player.resume();
    await done;
  }

  /// WAV ساكت (PCM 16-bit مونو) بطول [d]، بنستخدمه في الـpre-roll.
  @visibleForTesting
  static Uint8List _silentWav(Duration d, {int rate = 24000}) {
    final frames = (rate * d.inMilliseconds / 1000).round();
    final dataLen = frames * 2;
    final out = Uint8List(44 + dataLen);
    final bd = ByteData.sublistView(out);
    void ascii(int at, String v) {
      for (var i = 0; i < v.length; i++) {
        out[at + i] = v.codeUnitAt(i);
      }
    }

    ascii(0, 'RIFF');
    bd.setUint32(4, out.length - 8, Endian.little);
    ascii(8, 'WAVE');
    ascii(12, 'fmt ');
    bd.setUint32(16, 16, Endian.little);
    bd.setUint16(20, 1, Endian.little);
    bd.setUint16(22, 1, Endian.little);
    bd.setUint32(24, rate, Endian.little);
    bd.setUint32(28, rate * 2, Endian.little);
    bd.setUint16(32, 2, Endian.little);
    bd.setUint16(34, 16, Endian.little);
    ascii(36, 'data');
    bd.setUint32(40, dataLen, Endian.little);
    return out;
  }

  /// Media playback that takes audio focus like a spoken reply, not a
  /// notification. Applied once, before the first reply is prepared, so the
  /// phone is not still in the voice-call route the microphone left it in.
  static final AudioContext _speechContext = AudioContext(
    android: const AudioContextAndroid(
      isSpeakerphoneOn: true,
      audioMode: AndroidAudioMode.normal,
      stayAwake: false,
      contentType: AndroidContentType.speech,
      usageType: AndroidUsageType.media,
      audioFocus: AndroidAudioFocus.gain,
    ),
    iOS: AudioContextIOS(category: AVAudioSessionCategory.playback),
  );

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
      if (size > wav.length) break;
      offset += 8 + size + (size.isOdd ? 1 : 0);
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

  /// Where the PCM lives inside a RIFF/WAVE file, and how long each frame is.
  static WavLayout? layout(Uint8List wav) {
    if (wav.length < 44) return null;
    if (String.fromCharCodes(wav.sublist(0, 4)) != 'RIFF') return null;
    if (String.fromCharCodes(wav.sublist(8, 12)) != 'WAVE') return null;
    final bd = ByteData.sublistView(wav);
    int? rate;
    int? blockAlign;
    var offset = 12;
    while (offset + 8 <= wav.length) {
      final id = String.fromCharCodes(wav.sublist(offset, offset + 4));
      final size = bd.getUint32(offset + 4, Endian.little);
      final body = offset + 8;
      if (id == 'fmt ' && body + 16 <= wav.length) {
        final channels = bd.getUint16(body + 2, Endian.little);
        final bits = bd.getUint16(body + 14, Endian.little);
        rate = bd.getUint32(body + 4, Endian.little);
        blockAlign = bd.getUint16(body + 12, Endian.little);
        if (blockAlign == 0 && channels > 0 && bits > 0) {
          blockAlign = channels * (bits ~/ 8);
        }
      } else if (id == 'data') {
        if (rate == null || rate < 8000 || blockAlign == null) return null;
        if (blockAlign <= 0) return null;
        var len = size;
        if (len == 0 || body + len > wav.length) len = wav.length - body;
        return WavLayout(
          rate: rate,
          blockAlign: blockAlign,
          dataStart: body,
          dataSize: len,
          sizeOffset: offset + 4,
        );
      }
      if (size > wav.length) return null;
      offset = body + size + (size.isOdd ? 1 : 0);
    }
    return null;
  }

  /// [wav] with [ms] of digital silence inserted before its first sample.
  ///
  /// The header is rewritten so the file still describes itself correctly:
  /// the RIFF size covers the new file and the data chunk covers the silence
  /// plus the original audio, which follows byte for byte. Anything that is
  /// not a PCM WAV comes back untouched.
  @visibleForTesting
  static Uint8List withLeadIn(Uint8List wav, {int ms = leadInMs}) {
    if (ms <= 0) return wav;
    final l = layout(wav);
    if (l == null) return wav;
    final frames = (l.rate * ms / 1000).round();
    final pad = frames * l.blockAlign;
    if (pad <= 0) return wav;
    final out = Uint8List(wav.length + pad);
    out.setRange(0, l.dataStart, wav);
    // The inserted range is already zero, which is digital silence.
    out.setRange(l.dataStart + pad, out.length, wav, l.dataStart);
    final bd = ByteData.sublistView(out);
    bd.setUint32(4, out.length - 8, Endian.little);
    bd.setUint32(l.sizeOffset, l.dataSize + pad, Endian.little);
    return out;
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

  /// آخر محاولة صوت اترفضت لأن الحساب مش Pro (402 من السيرفر). الواجهة
  /// بتقراها وتعرض الترقية بدل ما تفضل ساكتة.
  static bool blockedByPlan = false;

  /// بيقسّم الرد لجمل، عشان أول جملة تتقال قبل ما باقي الرد يتولّد.
  @visibleForTesting
  static List<String> splitSentences(String text, {int minChars = 18}) {
    // تقسيم يدوي على علامات آخر الجملة: مضمون ومش معتمد على lookbehind.
    final raw = <String>[];
    final buf = StringBuffer();
    for (final ch in text.split('')) {
      buf.write(ch);
      if (ch == '.' || ch == '!' || ch == '?' || ch == '؟' || ch == '…') {
        final piece = buf.toString().trim();
        if (piece.isNotEmpty) raw.add(piece);
        buf.clear();
      }
    }
    final tail = buf.toString().trim();
    if (tail.isNotEmpty) raw.add(tail);
    final out = <String>[];
    for (final piece in raw) {
      if (out.isNotEmpty && (piece.length < minChars || out.last.length < minChars)) {
        out[out.length - 1] = '${out.last} $piece';
      } else {
        out.add(piece);
      }
    }
    return out.isEmpty ? [text] : out;
  }

  static String? _buildCache;
  static Future<String?> _appBuild() async {
    if (_buildCache != null) return _buildCache;
    try {
      final info = await PackageInfo.fromPlatform();
      _buildCache = info.buildNumber.isEmpty ? info.version : info.buildNumber;
      return _buildCache;
    } catch (_) {
      return null;
    }
  }

  /// صوت جملة واحدة: من الكاش لو موجودة، وإلا من السيرفر.
  static Future<Uint8List?> _audioFor(String sentence) async {
    final cached = _cache[sentence];
    if (cached != null) return cached;
    final res = await Supabase.instance.client.functions
        .invoke('companion-tts', body: {
          'text': sentence,
          // رقم النسخة مع كل طلب عشان القياسات تتربط ببيلد معين.
          'app_build': await _appBuild(),
        })
        .timeout(const Duration(seconds: 14));
    dynamic data = res.data;
    if (data is String) data = jsonDecode(data);
    if (res.status < 200 || res.status >= 300 || data is! Map || data['audio'] is! String) {
      if (res.status == 402) blockedByPlan = true;
      return null;
    }
    final raw = base64Decode(data['audio'] as String);
    if (raw.length < 1000) return null;
    _cache[sentence] = raw;
    _order.add(sentence);
    if (_order.length > 12) _cache.remove(_order.removeAt(0));
    return raw;
  }

  /// آخر صوت اتفق عليه المستخدم طلع من Gemini فعلاً. بعد كده أي كلمة قصيرة
  /// لازم تطلع بنفس الصوت ده، مش بصوت الجهاز.
  static bool voiceIsGemini = false;

  /// بيسجّل جملة قصيرة بالصوت المتفق عليه قبل ما نحتاجها، عشان أول صوت
  /// يطلع فورًا وبنفس الصوت بدل ما يستنى نت.
  static Future<void> warmPhrase(String text) async {
    final spoken = clean(text);
    if (spoken.isEmpty || _cache.containsKey(spoken)) return;
    try {
      if (Supabase.instance.client.auth.currentSession == null) return;
    } catch (_) {
      return;
    }
    try {
      await _audioFor(spoken);
    } catch (_) {}
  }

  /// بيقول جملة قصيرة من الكاش بنفس الصوت المتفق عليه. بيرجع false لو
  /// الجملة مش متسجلة عندنا — ساعتها الكلام يبقى سكوت أحسن من صوت تاني.
  static Future<bool> speakPhrase(String text,
      {VoidCallback? onStart, VoidCallback? onEnd}) async {
    final spoken = clean(text);
    final raw = _cache[spoken];
    if (raw == null) return false;
    final token = ++_token;
    try {
      final player = _player ??= AudioPlayer();
      if (!_contextApplied) {
        try {
          await player.setAudioContext(_speechContext);
          _contextApplied = true;
        } catch (e) {
          debugPrint('Gemini TTS audio context skipped: $e');
        }
      }
      final bytes = withLeadIn(raw);
      if (player.state == PlayerState.playing ||
          player.state == PlayerState.paused) {
        await player.stop();
      }
      onStart?.call();
      await player.setSource(BytesSource(bytes, mimeType: 'audio/wav'));
      if (token != _token) return true;
      final done = player.onPlayerComplete.first;
      await player.resume();
      _startLevels(envelope(bytes));
      try {
        await done.timeout(const Duration(seconds: 12));
      } catch (_) {}
      if (token == _token) {
        _stopLevels();
        onEnd?.call();
      }
      return true;
    } catch (e) {
      debugPrint('Gemini short phrase failed: $e');
      _stopLevels();
      return false;
    }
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
    blockedByPlan = false;
    var announced = false;
    AudioPlayer? player;
    Future<Uint8List?>? pending; // الجملة اللي بعدها بتتولد وهي شغالة
    try {
      final sentences = splitSentences(spoken);
      for (var i = 0; i < sentences.length; i++) {
        final sentence = sentences[i];
        Uint8List? raw;
        if (pending != null) {
          raw = await pending;
          pending = null;
        }
        raw ??= await _audioFor(sentence);
        if (token != _token) return true; // a newer request or stop() took over
        if (raw == null) {
          if (i == 0) return false; // الجملة الأولى فشلت: الصوت البديل
          break;
        }
        // أول جملة بس بتاخد صمت في أولها: الصمت بيغطي تحويل مسار الصوت
        // بعد المايك، والجمل اللي بعدها بتوصل على طول عشان مفيش فجوة.
        final bytes = i == 0 ? withLeadIn(raw) : raw;
        player ??= _player ??= AudioPlayer();
        if (!_contextApplied) {
          try {
            await player.setAudioContext(_speechContext);
            _contextApplied = true;
          } catch (e) {
            debugPrint('Gemini TTS audio context skipped: $e');
          }
        }
        if (i == 0) {
          // مش بنبدأ الرد غير لما المسار يبقى شغال: pre-roll قصير بنستنى
          // تشغيله يخلص، بدل ما نعتمد على مدة صمت ثابتة.
          await startFirstSentence(
            preRoll: preRollOverride ?? () => _preRoll(player!),
            start: () async {
              onStart?.call();
              announced = true;
            },
            onTimeout: () => debugPrint(
                'TTS: route not live after ${routeTimeout.inMilliseconds}ms, '
                'playing anyway'),
          );
        }
        await player.setSource(BytesSource(bytes, mimeType: 'audio/wav'));
        if (token != _token) return true;
        final done = player.onPlayerComplete.first;
        await player.resume();
        voiceIsGemini = true;
        _startLevels(envelope(bytes));
        // التوليد بيمشي في نفس وقت التشغيل: أول صوت بيطلع بعد جملة واحدة
        // بدل ما يستنى الرد كله.
        if (i + 1 < sentences.length) pending = _audioFor(sentences[i + 1]);
        try {
          await done.timeout(const Duration(seconds: 30));
        } catch (_) {
          break; // اتوقف أو الإجابة اتأخرت: منعلّقش التيرن
        }
        if (token != _token) return true;
      }
      if (token == _token) {
        _stopLevels();
        if (announced) onEnd?.call();
      }
      return announced;
    } catch (e) {
      debugPrint('Gemini TTS failed, falling back to device voice: $e');
      _stopLevels();
      if (announced && token == _token) {
        onEnd?.call();
      }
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

/// Where the audio sits in a RIFF/WAVE file.
class WavLayout {
  final int rate;
  final int blockAlign;
  final int dataStart;
  final int dataSize;
  final int sizeOffset;

  const WavLayout({
    required this.rate,
    required this.blockAlign,
    required this.dataStart,
    required this.dataSize,
    required this.sizeOffset,
  });
}
