import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// قياس الإقلاع الحقيقي على جهازه: من أول سطر في main لحد أول فريم مرسوم،
/// ولحد ما شاشة الإطلاق تختفي.
///
/// الأرقام دي بتتبعت كسطر في جدول الاستخدام (route = startup) بعد ٦ ثواني من
/// أول فريم، عشان القياس نفسه ما يزاحمش الإقلاع. مفيش كلام المستخدم في السطر،
/// أرقام بس.
class StartupProbe {
  StartupProbe._();

  static final Stopwatch _w = Stopwatch();
  static int? _firstFrameMs;
  static int? _introMs;
  static bool _shipped = false;

  /// أول سطر في main، قبل أي حاجة تانية.
  static void start() {
    if (!_w.isRunning) _w.start();
  }

  /// أول فريم اترسم على الشاشة.
  static void firstFrame() {
    _firstFrameMs ??= _w.elapsedMilliseconds;
    if (_shipped) return;
    Timer(const Duration(seconds: 6), ship);
  }

  /// شاشة الإطلاق اختفت (خلاص أو بلمسة).
  static void introDone() {
    _introMs ??= _w.elapsedMilliseconds;
  }

  @visibleForTesting
  static void resetForTest() {
    _w.reset();
    _firstFrameMs = null;
    _introMs = null;
    _shipped = false;
  }

  @visibleForTesting
  static Map<String, dynamic> timingForTest() => {
        'first_frame_ms': _firstFrameMs ?? -1,
        'intro_ms': _introMs ?? -1,
      };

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

  static Future<void> ship() async {
    if (_shipped) return;
    final ff = _firstFrameMs;
    if (ff == null) return;
    _shipped = true;
    try {
      final uid = Supabase.instance.client.auth.currentUser?.id;
      if (uid == null) {
        _shipped = false; // لسه مش مسجّل: نجرب في الفتحة الجاية
        return;
      }
      await Supabase.instance.client.functions.invoke('companion-chat', body: {
        'app_build': await _appBuild(),
        'timing_patch': {
          'route': 'startup',
          'is_voice': false,
          'timing': {
            'first_frame_ms': ff,
            'intro_ms': _introMs ?? -1,
            'at': DateTime.now().toUtc().toIso8601String(),
          },
        },
      }).timeout(const Duration(seconds: 15));
    } catch (e) {
      _shipped = false;
      debugPrint('StartupProbe ship failed: $e');
    }
  }
}
