import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../../../widgets/aurora_avatar.dart' show AvatarState;

/// المارك بتاع ميرا لوحده: الحلقة/الراس البيضا على شفاف، من غير أي خلفية
/// مربعة. بياخد نفس وسايط [AuroraAvatar] عشان يستبدله مكانه من غير أي تغيير
/// في باقي الكود.
///
/// الحركة محفوظة: الحلقة بتتنفس بهدوء وقت السكات، وبتكبر مع الصوت وقت الكلام
/// أو السماع (نفس [level] اللي شاشة الصوت والمكالمة بيبعتوه).
class BrandMarkAvatar extends StatefulWidget {
  const BrandMarkAvatar({
    super.key,
    this.state = AvatarState.idle,
    this.size = 120,
    this.animate = true,
    this.level,
  });

  final AvatarState state;
  final double size;
  final bool animate;

  /// إشارة الصوت 0..1. سالب معناها مفيش إشارة، وساعتها بنستخدم نبضة داخلية.
  final ValueListenable<double>? level;

  @override
  State<BrandMarkAvatar> createState() => _BrandMarkAvatarState();
}

class _BrandMarkAvatarState extends State<BrandMarkAvatar>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2600),
  );

  @override
  void initState() {
    super.initState();
    if (widget.animate) _c.repeat(reverse: true);
  }

  @override
  void didUpdateWidget(covariant BrandMarkAvatar old) {
    super.didUpdateWidget(old);
    if (widget.animate && !_c.isAnimating) {
      _c.repeat(reverse: true);
    } else if (!widget.animate && _c.isAnimating) {
      _c.stop();
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final listenable = widget.level == null
        ? _c
        : Listenable.merge(<Listenable>[_c, widget.level!]);
    return AnimatedBuilder(
      animation: listenable,
      builder: (context, _) {
        final level = widget.level?.value ?? -1;
        final t = _c.value;
        final double scale;
        if (widget.state == AvatarState.idle) {
          scale = 1.0 + 0.03 * t;
        } else {
          final live = level >= 0 ? level.clamp(0.0, 1.0) : 0.5;
          scale = 1.0 + 0.10 * live + 0.03 * t;
        }
        final size = widget.size;
        return Transform.scale(
          scale: widget.animate ? scale : 1.0,
          child: Image.asset(
            size < 48
                ? 'assets/brand/logo_head_white.png'
                : 'assets/brand/logo_white.png',
            width: size,
            height: size,
            fit: BoxFit.contain,
          ),
        );
      },
    );
  }
}
