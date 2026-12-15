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
    expect(g.height, 132, reason: '44dp ارتفاع ثابت = 132 بكسل');
    expect(g.width, ((118 / 3 + 64) * 3).round(), reason: 'عرض النوتش بالـdp + 64dp');
    expect(g.heightDp, 44);
    expect(g.cameraDp, closeTo(118 / 3, 1e-9), reason: 'الكاميرا بالـdp للويدجت');
    // x = إزاحة المركز عن مركز الشاشة، والنوتش هنا في النص فالإزاحة صفر
    expect(g.x, 0);
    expect(540 + g.x, closeTo(540, 0.6), reason: 'مركز الكبسولة = مركز الشاشة + x');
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
    expect(g.height, 154, reason: '44dp على dpr 3.5 = 154 بكسل');
    expect(g.width, ((150 / 3.5 + 64) * 3.5).round());
    expect(g.cameraDp, closeTo(150 / 3.5, 1e-9));
    expect(g.x, 0, reason: 'نوتش في النص = إزاحة صفر عن مركز الشاشة');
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
    expect(g.height, 132, reason: '44dp ثابت على dpr 3');
    expect(g.x, 0, reason: 'منتصف الشاشة');
  });

  test('مفيش أي بيانات: fallback معقول ومش في اليمين', () {
    final g = FloatingAvatarService.computeCapsuleGeometry(null);
    expect(g.y, 0);
    expect(g.fromCutout, isFalse);
    expect(g.x, 0);
  });

  test('نوتش مش في النص: x إزاحة عن المركز مش إحداثي من الشمال', () {
    // نوتش 118 عرضه من 300 لـ 418، مركزه 359، والشاشة 1080.
    final g = FloatingAvatarService.computeCapsuleGeometry(_device(
      w: 1080,
      h: 2400,
      density: 3,
      cutoutW: 118,
      cutoutH: 34,
      left: 300,
      top: 0,
      right: 418,
      bottom: 34,
      safeTop: 34,
    ));
    expect(g.x, -181, reason: '359 - 540');
    // اللي بيتحسب على الشاشة: مركز الشاشة + الإزاحة = مركز النوتش
    expect(540 + g.x, closeTo(359, 0.6));
    // لو النظام قرا x كإحداثي من الشمال (الغلط القديم) كان المركز طلع 359+488
    expect(540 + g.x, isNot(closeTo(359 + g.width, 1)));
  });
}
