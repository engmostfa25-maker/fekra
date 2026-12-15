import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_overlay_window/flutter_overlay_window.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../models/fekra_models.dart';
import '../../providers/fekra_provider.dart';

/// Keys shared by the main app and the overlay engine (same SharedPreferences file).
class FloatingAvatarKeys {
  static const enabled = 'fekra_floating_avatar_enabled_v1';
  static const context = 'fekra_overlay_context_v1';
  static const openCompanion = 'fekra_overlay_open_companion_v1';
  static const pendingAction = 'fekra_overlay_pending_action_v1';
}

/// مقاس الكبسولة وموضعها بالبكسل، محسوبة من النوتش الحقيقي على الجهاز.
///
/// المكتبة بتاخد الأرقام دي كبكسل مباشرة (مفيش تحويل dp)، فكل حساب هنا
/// بالبكسل وبضرب الـdensity. قبل كده كانت الأرقام بتتبعت كأنها بكسل، فالكبسولة
/// كانت تطلع أصغر من النوتش بكتير.
class CapsuleGeometry {
  const CapsuleGeometry({
    required this.width,
    required this.height,
    required this.x,
    required this.y,
    required this.density,
    required this.fromCutout,
  });

  final int width;
  final int height;
  final int x;
  final int y;
  final double density;

  /// اتحسبت من نوتش حقيقي، ولا من الحالة الافتراضية؟
  final bool fromCutout;
}

enum FloatingEnableResult { enabled, permissionDenied, unsupported, failed }

/// Main-app side control of the floating avatar bubble (Android only).
class FloatingAvatarService {
  static bool get supported => !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  static Future<bool> isEnabled() async {
    if (!supported) return false;
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(FloatingAvatarKeys.enabled) ?? false;
  }

  static Future<FloatingEnableResult> enable() async {
    if (!supported) return FloatingEnableResult.unsupported;
    try {
      var granted = await FlutterOverlayWindow.isPermissionGranted();
      if (!granted) {
        granted = (await FlutterOverlayWindow.requestPermission()) ?? false;
      }
      if (!granted) return FloatingEnableResult.permissionDenied;
      await _show();
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(FloatingAvatarKeys.enabled, true);
      return FloatingEnableResult.enabled;
    } catch (e) {
      debugPrint('Floating avatar enable failed: $e');
      return FloatingEnableResult.failed;
    }
  }

  static Future<void> disable() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(FloatingAvatarKeys.enabled, false);
    if (!supported) return;
    try {
      await FlutterOverlayWindow.closeOverlay();
    } catch (e) {
      debugPrint('Floating avatar close failed: $e');
    }
  }

  /// Called at app start: bring the bubble back if the user left it enabled.
  static Future<void> restoreIfEnabled() async {
    if (!await isEnabled()) return;
    try {
      if (!await FlutterOverlayWindow.isPermissionGranted()) {
        final prefs = await SharedPreferences.getInstance();
        await prefs.setBool(FloatingAvatarKeys.enabled, false);
        return;
      }
      if (!await FlutterOverlayWindow.isActive()) await _show();
    } catch (e) {
      debugPrint('Floating avatar restore failed: $e');
    }
  }

  /// بتقرا النوتش الحقيقي من النظام وترجّع مقاس الكبسولة وموضعها بالبكسل.
  ///
  /// لو الجهاز فيه نوتش: العرض = عرض النوتش + جناب، والارتفاع = ارتفاع النوتش
  /// (بحد أدنى)، والموضع الأفقي في نص النوتش بالظبط، والرأسي من أول الشاشة.
  /// لو مفيش نوتش: كبسولة في منتصف أعلى الشاشة بمقاس معقول.
  static Future<CapsuleGeometry> capsuleGeometry() async {
    CutoutInfo? cutout;
    try {
      cutout = await FlutterOverlayWindow.getCutout();
    } catch (e) {
      debugPrint('Cutout read failed: $e');
    }
    final density = ((cutout?.density ?? 3)).clamp(1.0, 6.0);
    final minHeight = 26 * density;
    if (cutout != null && cutout.hasCutout) {
      final width = (cutout.cutoutWidth + 26 * density).round();
      final height =
          (cutout.cutoutHeight < minHeight ? minHeight : cutout.cutoutHeight)
              .round();
      final x = (cutout.cutoutCenterX - width / 2).round();
      final y = cutout.top <= 0 ? 0 : cutout.top.round();
      return CapsuleGeometry(
        width: width,
        height: height,
        x: x,
        y: y,
        density: density,
        fromCutout: true,
      );
    }
    final screenW = cutout?.screenWidth ?? 1080;
    final width = (112 * density).round();
    final height = minHeight.round();
    return CapsuleGeometry(
      width: width,
      height: height,
      x: ((screenW - width) / 2).round(),
      y: 0,
      density: density,
      fromCutout: false,
    );
  }

  static Future<void> _show() async {
    final g = await capsuleGeometry();
    await FlutterOverlayWindow.showOverlay(
      height: g.height,
      width: g.width,
      alignment: OverlayAlignment.topCenter,
      // ثابتة: مفيش سحب ومفيش حركة.
      enableDrag: false,
      positionGravity: PositionGravity.none,
      startPosition: OverlayPosition(g.x.toDouble(), g.y.toDouble()),
      flag: OverlayFlag.defaultFlag,
      overlayTitle: 'ميرا شغالة',
      overlayContent: 'دوس على الكبسولة تتكلم مع ميرا، وتقدر توقفها من الإعدادات.',
    );
  }

  /// Compact snapshot of the user's data for the overlay chat (the overlay
  /// engine cannot read the app's in-memory state).
  static Future<void> syncContext(FekraState state) async {
    if (!supported) return;
    try {
      final now = DateTime.now();
      final todaySpend = state.transactions
          .where((t) =>
              t.type == TransactionType.expense &&
              t.date.year == now.year &&
              t.date.month == now.month &&
              t.date.day == now.day)
          .fold<double>(0, (a, t) => a + t.amount);
      final recent = state.transactions.toList()..sort((a, b) => b.date.compareTo(a.date));
      final map = <String, dynamic>{
        'dialect': state.settings.voiceDialect,
        'app_context': {
          'date': now.toIso8601String(),
          'currency': state.profile.currency,
          'available_balance': state.availableBalance.round(),
          'spent_today': todaySpend.round(),
          'monthly_budget_limit': state.settings.monthlyBudgetLimit.round(),
          'recent_transactions': recent
              .take(5)
              .map((t) => {'type': t.type.name, 'amount': t.amount, 'category': t.category, 'note': t.description})
              .toList(),
          'goals': state.goals
              .map((g) => {'title': g.title, 'progress_percent': (g.progress * 100).round()})
              .toList(),
        },
      };
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(FloatingAvatarKeys.context, jsonEncode(map));
    } catch (e) {
      debugPrint('Floating avatar context sync skipped: $e');
    }
  }
}
