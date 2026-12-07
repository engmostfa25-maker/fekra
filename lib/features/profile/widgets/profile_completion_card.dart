import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../profile_completion.dart';

/// كارت «بروفايلك ٤٠٪» في الرئيسية. بيقعد لحد ١٠٠٪، والمستخدم يقدر يقفله في
/// أي وقت من غير ما يمنع أي حاجة في التطبيق.
class ProfileCompletionCard extends StatelessWidget {
  final ProfileCompletion completion;
  final VoidCallback onDismiss;

  const ProfileCompletionCard({
    Key? key,
    required this.completion,
    required this.onDismiss,
  }) : super(key: key);

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final pct = completion.percent;
    final next = completion.nextStep;
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 12, 10, 12),
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFF007AFF).withValues(alpha: 0.25)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(CupertinoIcons.person_crop_circle,
                  size: 18, color: Color(0xFF007AFF)),
              const SizedBox(width: 8),
              Text(
                'بروفايلك $pct٪',
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  color: theme.colorScheme.onSurface,
                ),
              ),
              const Spacer(),
              CupertinoButton(
                padding: const EdgeInsets.symmetric(horizontal: 6),
                minSize: 0,
                onPressed: onDismiss,
                child: Icon(CupertinoIcons.xmark,
                    size: 15, color: theme.colorScheme.onSurfaceVariant),
              ),
            ],
          ),
          const SizedBox(height: 8),
          ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: LinearProgressIndicator(
              value: pct / 100,
              minHeight: 6,
              backgroundColor: theme.colorScheme.onSurface.withValues(alpha: 0.08),
              valueColor: const AlwaysStoppedAnimation(Color(0xFF007AFF)),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'كل ما بروفايلك يبقى أكمل، ميرا تفهمك أسرع وتقترح أحسن.',
            style: TextStyle(fontSize: 11.5, color: theme.colorScheme.onSurfaceVariant),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: Text(
                  next == null ? 'بروفايلك كامل' : 'ناقص: $next',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 11.5, color: theme.colorScheme.onSurfaceVariant),
                ),
              ),
              CupertinoButton(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                minSize: 0,
                color: const Color(0xFF007AFF),
                borderRadius: BorderRadius.circular(14),
                onPressed: () => context.push('/profile'),
                child: const Text('كمّل',
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                      fontFamily: 'Cairo',
                      color: Colors.white,
                    )),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
