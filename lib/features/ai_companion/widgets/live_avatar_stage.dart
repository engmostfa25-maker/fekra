import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import 'brand_mark_avatar.dart';
import '../../../widgets/aurora_avatar.dart' show AvatarState;

/// Full-area "live" face of the companion: a big avatar that listens, thinks
/// and speaks in sync with the conversation, with a caption under it.
class LiveAvatarStage extends StatelessWidget {
  final AvatarState state;
  final ValueListenable<double> level;
  final String caption;
  final String hint;
  final VoidCallback onAvatarTap;

  const LiveAvatarStage({
    super.key,
    required this.state,
    required this.level,
    required this.caption,
    required this.hint,
    required this.onAvatarTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final size = (MediaQuery.of(context).size.width * 0.72).clamp(180.0, 320.0);
    return LayoutBuilder(
      builder: (context, box) => SingleChildScrollView(
        child: ConstrainedBox(
          constraints: BoxConstraints(minHeight: box.maxHeight),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              GestureDetector(
                onTap: onAvatarTap,
                child: AnimatedScale(
                  scale: state == AvatarState.thinking ? 0.92 : 1.0,
                  duration: const Duration(milliseconds: 450),
                  curve: Curves.easeOutBack,
                  child: BrandMarkAvatar(state: state, size: size, level: level),
                ),
              ),
              const SizedBox(height: 8),
              AnimatedSwitcher(
                duration: const Duration(milliseconds: 300),
                child: Text(
                  hint,
                  key: ValueKey(hint),
                  style: theme.textTheme.titleMedium
                      ?.copyWith(fontWeight: FontWeight.w700),
                  textAlign: TextAlign.center,
                ),
              ),
              const SizedBox(height: 14),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 28),
                child: AnimatedSwitcher(
                  duration: const Duration(milliseconds: 300),
                  child: Text(
                    caption,
                    key: ValueKey(caption),
                    maxLines: 6,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.center,
                    style: theme.textTheme.bodyLarge?.copyWith(
                        height: 1.5, color: theme.colorScheme.onSurfaceVariant),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
