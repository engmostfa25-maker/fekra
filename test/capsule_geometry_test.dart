// حساب موضع ومقاس الكبسولة من النوتش، على مقاسات شاشات مختلفة.
import 'package:fekra/features/floating_avatar/floating_avatar_service.dart';
import 'package:flutter_overlay_window/flutter_overlay_window.dart';
import 'package:flutter_test/flutter_test.dart';

CutoutInfo _device({
  required double w,
  required double h,
  required double density,
  double cutoutW = 0,
  double cutoutH = 0,
  double left = 0,
  double top = 0,
  double right = 0,
  double bottom = 0,
  double safeTop = 0,
}) =>
    CutoutInfo(
      screenWidth: w,
      screenHeight: h,
      density: density,
      statusBarHeight: safeTop,
      left: left,
      top: top,
      right: right,
      bottom: bottom,
      cutoutWidth: cutoutW,
      cutoutHeight: cutoutH,
      safeInsetTop: safeTop,
    );

void main() {
  test('Infinix 1080×2436 بنوتش في النص: متمركزة، من أول الشاشة، بارتفاع النوتش', () {
    // نوتش 118×34 بكسل في منتصف 1080 (481..599)، dpr 3.
    final g = FloatingAvatarService.computeCapsuleGeometry(_device(
      w: 1080,
      h: 2436,
      density: 3,
      cutoutW: 118,
      cutoutH: 34,
      left: 481,
      top: 0,
      right: 599,
      bottom: 34,
      safeTop: 34,
    ));
    expect(g.fromCutout, isTrue);
    expect(g.y, 0, reason: 'ملزوقة في حد الشاشة العلوي');
    expect(g.height, 72, reason: 'أقل حاجة 24dp = 72 بكسل (النوتش 34)');
    expect(g.width, (118 + 78), reason: 'عرض النوتش + جناب 26dp');
    // المركز الأفقي = مركز النوتش (540) بالظبط
    expect(g.x + g.width / 2, closeTo(540, 0.6));
  });

  test('شاشة 1440×3200 بنوتش أعرض: نفس القواعد بمقاس تاني', () {
    final g = FloatingAvatarService.computeCapsuleGeometry(_device(
      w: 1440,
      h: 3200,
      density: 3.5,
      cutoutW: 150,
      cutoutH: 42,
      left: 645,
      top: 0,
      right: 795,
      bottom: 42,
      safeTop: 42,
    ));
    expect(g.fromCutout, isTrue);
    expect(g.y, 0);
    expect(g.height, 84, reason: 'أقل حاجة 24dp = 84 بكسل');
    expect(g.width, (150 + (26 * 3.5)).round());
    expect(g.x + g.width / 2, closeTo(720, 0.6));
  });

  test('جهاز مارجّعش نوتش: منتصف الشاشة وارتفاع من safeInsetTop', () {
    final g = FloatingAvatarService.computeCapsuleGeometry(_device(
      w: 1080,
      h: 2400,
      density: 3,
      safeTop: 72,
    ));
    expect(g.fromCutout, isFalse);
    expect(g.y, 0);
    expect(g.height, 72, reason: 'safeInsetTop 72 = 24dp على dpr 3');
    expect(g.x + g.width / 2, closeTo(540, 0.6), reason: 'منتصف الشاشة');
  });

  test('مفيش أي بيانات: fallback معقول ومش في اليمين', () {
    final g = FloatingAvatarService.computeCapsuleGeometry(null);
    expect(g.y, 0);
    expect(g.fromCutout, isFalse);
    expect(g.x + g.width / 2, closeTo(540, 0.6));
  });
}
