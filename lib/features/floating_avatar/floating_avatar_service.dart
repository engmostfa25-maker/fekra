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
    this.cameraWidth = 0,
    this.widthDp = 0,
    this.heightDp = 0,
    this.cameraDp = 0,
  });

  final int width;
  final int height;
  final int x;
  final int y;
  final double density;

  /// اتحسبت من نوتش حقيقي، ولا من الحالة الافتراضية؟
  final bool fromCutout;

  /// عرض النوتش بالبكسل: الجزء اللي في نص الكبسولة اللي بيفضل فاضي
  /// للكاميرا. الكبسولة بتتقسم [جنب | كاميرا | جنب] على المقاس ده.
  final int cameraWidth;

  /// نفس المقاسات بالـdp: دي اللي الويدجت جوه النافذة بيشتغل بيها.
  final double widthDp;
  final double heightDp;
  final double cameraDp;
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

  /// حساب مقاس الكبسولة وموضعها من بيانات النوتش. دالة نقية عشان تتختبر على
  /// مقاسات شاشات مختلفة من غير جهاز.
  ///
  /// القواعد:
  /// * العرض = عرض النوتش + جناب، والمركز الأفقي = مركز النوتش بالظبط.
  /// * الارتفاع = ارتفاع النوتش (أو المسافة الآمنة من فوق)، وبحد أدنى.
  /// * الأعلى = 0: الكبسولة بتلزق في حد الشاشة العلوي وتغطي منطقة النوتش.
  /// * لو الجهاز مارجّعش نوتش (Infinix وبعض الأجهزة بترجّع rect فاضي):
  ///   منتصف الشاشة + ارتفاع من safeInsetTop.
  static CapsuleGeometry computeCapsuleGeometry(CutoutInfo? cutout) {
    final density = ((cutout?.density ?? 3)).clamp(1.0, 6.0);
    final screenW = cutout?.screenWidth ?? 1080;

    // المقاسات كلها بالـdp: النافذة بتتقاس بالبكسل، لكن الويدجت جواها
    // بيتحسب بالـdp، فأي رقم بالبكسل كان بيطلع مصغّر تلات مرات.
    double cutoutW = cutout?.cutoutWidth ?? 0;
    double cutoutH = cutout?.cutoutHeight ?? 0;
    final safeTop = cutout?.safeInsetTop ?? 0;
    if (cutoutH <= 0 && safeTop > 0) cutoutH = safeTop;
    final bool hasCutout = cutoutW > 0 && cutoutH > 0;

    final notchDp = cutoutW / density;
    // كبسولة حقيقية: ٤٤dp ارتفاع ثابت. ارتفاع النوتش مش هو اللي بيحدد
    // الحجم، هو بس مرجع للمركز.
    const heightDp = 44.0;
    // جنب للأفاتار وجنب للنشاط، كل واحد ٣٢dp.
    const sideDp = 32.0;
    final widthDp = hasCutout ? notchDp + 2 * sideDp : 120.0;
    final centerX = hasCutout ? (cutout!.left + cutout.right) / 2 : screenW / 2;

    return CapsuleGeometry(
      width: (widthDp * density).round(),
      height: (heightDp * density).round(),
      x: (centerX - screenW / 2).round(),
      y: 0,
      cameraWidth: (notchDp * density).round(),
      density: density,
      fromCutout: hasCutout,
      widthDp: widthDp,
      heightDp: heightDp,
      cameraDp: hasCutout ? notchDp : 0,
    );
  }

  /// بيقرا النوتش من النظام، وبيحفظ الحساب أول مرة عشان الموضع مايتغيّرش بين
  /// مرة ومرة. بيرجّع نفس القيمة المحفوظة طول ما مقاس الشاشة زي ما هو.
  static Future<CapsuleGeometry> capsuleGeometry({bool recompute = false}) async {
    const key = 'fekra_capsule_geometry_v4';
    CutoutInfo? cutout;
    try {
      cutout = await FlutterOverlayWindow.getCutout();
    } catch (e) {
      debugPrint('Capsule: cutout read failed: $e');
    }
    final screenW = cutout?.screenWidth ?? 0;
    try {
      final prefs = await SharedPreferences.getInstance();
      if (!recompute) {
        final raw = prefs.getString(key);
        if (raw != null) {
          final m = Map<String, dynamic>.from(jsonDecode(raw) as Map);
          if ((m['screenWidth'] as num?)?.toDouble() == screenW) {
            final d = (m['density'] as num?)?.toDouble() ?? 3.0;
            final w = (m['width'] as num).toInt();
            final h = (m['height'] as num).toInt();
            return CapsuleGeometry(
              width: w,
              height: h,
              x: (m['x'] as num).toInt(),
              y: (m['y'] as num).toInt(),
              cameraWidth: (m['cameraWidth'] as num?)?.toInt() ?? 0,
              density: d,
              fromCutout: m['fromCutout'] == true,
              widthDp: (m['widthDp'] as num?)?.toDouble() ?? w / d,
              heightDp: (m['heightDp'] as num?)?.toDouble() ?? h / d,
              cameraDp: (m['cameraDp'] as num?)?.toDouble() ?? 0,
            );
          }
        }
      }
    } catch (e) {
      debugPrint('Capsule: cached geometry read failed: $e');
    }

    final g = computeCapsuleGeometry(cutout);
    debugPrint(
      'Capsule geometry: screen=${cutout?.screenWidth?.round()}x${cutout?.screenHeight?.round()} '
      'density=${g.density.toStringAsFixed(2)} '
      'cutoutRect=(${cutout?.left.round()},${cutout?.top.round()})-(${cutout?.right.round()},${cutout?.bottom.round()}) '
      'cutout=${cutout?.cutoutWidth.round()}x${cutout?.cutoutHeight.round()} '
      'safeInsetTop=${cutout?.safeInsetTop.round()} fromCutout=${g.fromCutout} '
      'gravity=topCenter(dx from screen center) '
      '-> size=${g.width}x${g.height} dx=${g.x} dy=${g.y}',
    );
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        key,
        jsonEncode({
          'screenWidth': screenW,
          'width': g.width,
          'height': g.height,
          'x': g.x,
          'widthDp': g.widthDp,
          'heightDp': g.heightDp,
          'cameraDp': g.cameraDp,
          'density': g.density,
          'fromCutout': g.fromCutout,
        }),
      );
    } catch (e) {
      debugPrint('Capsule: geometry cache write failed: $e');
    }
    return g;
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
