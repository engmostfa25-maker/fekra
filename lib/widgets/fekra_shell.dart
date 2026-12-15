import 'dart:ui' as ui;
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import '../features/ideas/ideas_entry.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../providers/fekra_provider.dart';
import '../features/notifications/models/real_notification_model.dart';
import '../features/notifications/providers/real_notifications_provider.dart';

/// Top Header matching the reference: Avatar on start, Support/Mic & Bell(badge) on end
class FekraTopHeader extends ConsumerWidget {
  final int? notificationCount;

  /// زرار «أفكار» في الشريط (اختياري، للمعاينة والاختيار).
  final bool showIdeas;
  const FekraTopHeader(
      {Key? key, this.notificationCount, this.showIdeas = false})
      : super(key: key);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profile = ref.watch(fekraProvider).profile;
    final int count = notificationCount ?? ref.watch(realNotificationCountProvider);

    return Row(
      children: [
        GestureDetector(
          onTap: () => context.push('/profile'),
          child: Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: const Color(0xFFE5F1FF),
              border: Border.all(color: Theme.of(context).colorScheme.surface, width: 2),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.06),
                  blurRadius: 10,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: Center(
              child: Text(
                profile.fullName.isNotEmpty ? profile.fullName[0] : 'ف',
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  color: Color(0xFF007AFF),
                ),
              ),
            ),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: GestureDetector(
            onTap: () => context.push('/profile'),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  profile.fullName,
                  style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15, color: Theme.of(context).colorScheme.onSurface),
                ),
                Text(
                  '${profile.profession}، الملف الشخصي',
                  style: TextStyle(fontSize: 11.5, color: Theme.of(context).colorScheme.onSurfaceVariant),
                ),
              ],
            ),
          ),
        ),
        if (showIdeas) ...[
          const IdeasToolbarButton(),
          const SizedBox(width: 8),
        ],
        // Notifications circle button with red badge (SWAPPED: now comes FIRST)
        Stack(
          clipBehavior: Clip.none,
          children: [
            _CircleHeaderBtn(
              icon: CupertinoIcons.bell_fill,
              onTap: () => showActionableNotificationsSheet(context, ref),
            ),
            if (count > 0)
              Positioned(
                top: -2,
                right: -2,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1.5),
                  decoration: const BoxDecoration(
                    color: Color(0xFFFF3B30),
                    shape: BoxShape.circle,
                  ),
                  child: Text(
                    '$count',
                    style: const TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.bold),
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(width: 8),
        // زرار الأدوات: الـ١٤ شاشة كلها من هنا بدوسة واحدة.
        _CircleHeaderBtn(
          icon: CupertinoIcons.square_grid_2x2,
          onTap: () => context.push('/tools'),
        ),
        const SizedBox(width: 8),
        // Settings circle button (SWAPPED: now comes SECOND)
        _CircleHeaderBtn(
          icon: CupertinoIcons.gear_solid,
          onTap: () => context.push('/settings'),
        ),
      ],
    );
  }
}

class _CircleHeaderBtn extends StatelessWidget {
  final IconData icon;
  final VoidCallback onTap;
  const _CircleHeaderBtn({required this.icon, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 42,
        height: 42,
        decoration: BoxDecoration(
          color: theme.colorScheme.surface,
          shape: BoxShape.circle,
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: theme.brightness == Brightness.dark ? 0.2 : 0.05),
              blurRadius: 10,
              offset: const Offset(0, 3),
            ),
          ],
        ),
        child: Icon(icon, color: theme.colorScheme.onSurface, size: 20),
      ),
    );
  }
}

/// Stitched Leather Pocket Card matching the left screen in the reference
class StitchedLeatherWalletCard extends StatelessWidget {
  final String title;
  final String amountText;
  final String? subLabel;
  final String cardLabel;
  final String cardNumber;
  final bool hideBalance;
  final VoidCallback onToggleHide;

  const StitchedLeatherWalletCard({
    Key? key,
    required this.title,
    required this.amountText,
    this.subLabel,
    required this.cardLabel,
    required this.cardNumber,
    required this.hideBalance,
    required this.onToggleHide,
  }) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(26),
        gradient: const LinearGradient(
          colors: [Color(0xFF2B2B2E), Color(0xFF18181A)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.18),
            blurRadius: 22,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Column(
        children: [
          // Top visible card strip (like MasterCard peeking out)
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 18, 20, 12),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      SizedBox(
                        width: 34,
                        height: 22,
                        child: Stack(
                          children: [
                            Positioned(
                              left: 0,
                              child: Container(
                                width: 20,
                                height: 20,
                                decoration: const BoxDecoration(
                                  color: Color(0xFFEB001B),
                                  shape: BoxShape.circle,
                                ),
                              ),
                            ),
                            Positioned(
                              left: 12,
                              child: Container(
                                width: 20,
                                height: 20,
                                decoration: BoxDecoration(
                                  color: const Color(0xFFF79E1B).withValues(alpha: 0.9),
                                  shape: BoxShape.circle,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      Flexible(
                        child: Text(
                          cardLabel,
                          maxLines: 1,
                          style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600, fontSize: 13),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Flexible(
                  child: Text(
                    cardNumber,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(color: Colors.white70, fontSize: 12, letterSpacing: 1.1),
                  ),
                ),
              ],
            ),
          ),
          // Leather stitched pocket
          CustomPaint(
            painter: _LeatherPocketPainter(),
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.fromLTRB(22, 34, 22, 22),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(color: Color(0xFFAEAEB2), fontSize: 13),
                  ),
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      Text(
                        amountText,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 28,
                          fontWeight: FontWeight.w800,
                          letterSpacing: -0.4,
                        ),
                      ),
                      const SizedBox(width: 10),
                      GestureDetector(
                        onTap: onToggleHide,
                        child: Container(
                          padding: const EdgeInsets.all(5),
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.12),
                            shape: BoxShape.circle,
                          ),
                          child: Icon(
                            hideBalance ? CupertinoIcons.eye_slash_fill : CupertinoIcons.eye_fill,
                            color: Colors.white70,
                            size: 14,
                          ),
                        ),
                      ),
                    ],
                  ),
                  if (subLabel != null) ...[
                    const SizedBox(height: 10),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.08),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Text(
                        subLabel!,
                        style: const TextStyle(
                          color: Color(0xFF64D2FF),
                          fontSize: 11.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _LeatherPocketPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final path = ui.Path();
    const notchWidth = 78.0;
    const notchDepth = 18.0;
    final centerX = size.width / 2;

    path.moveTo(0, 14);
    path.quadraticBezierTo(0, 0, 18, 0);
    path.lineTo(centerX - notchWidth / 2, 0);
    path.cubicTo(
      centerX - notchWidth / 4,
      0,
      centerX - notchWidth / 4,
      notchDepth,
      centerX,
      notchDepth,
    );
    path.cubicTo(
      centerX + notchWidth / 4,
      notchDepth,
      centerX + notchWidth / 4,
      0,
      centerX + notchWidth / 2,
      0,
    );
    path.lineTo(size.width - 18, 0);
    path.quadraticBezierTo(size.width, 0, size.width, 14);
    path.lineTo(size.width, size.height - 24);
    path.quadraticBezierTo(size.width, size.height, size.width - 24, size.height);
    path.lineTo(24, size.height);
    path.quadraticBezierTo(0, size.height, 0, size.height - 24);
    path.close();

    final fillPaint = Paint()
      ..shader = const LinearGradient(
        colors: [Color(0xFF262629), Color(0xFF171719)],
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
      ).createShader(Rect.fromLTWH(0, 0, size.width, size.height));
    canvas.drawPath(path, fillPaint);

    // Subtle dashed stitching along the pocket curve
    final stitchPaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.28)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2;

    final stitchPath = ui.Path();
    stitchPath.moveTo(10, 10);
    stitchPath.lineTo(centerX - notchWidth / 2 - 4, 10);
    stitchPath.cubicTo(
      centerX - notchWidth / 4,
      10,
      centerX - notchWidth / 4,
      notchDepth + 8,
      centerX,
      notchDepth + 8,
    );
    stitchPath.cubicTo(
      centerX + notchWidth / 4,
      notchDepth + 8,
      centerX + notchWidth / 4,
      10,
      centerX + notchWidth / 2 + 4,
      10,
    );
    stitchPath.lineTo(size.width - 10, 10);

    for (final metric in stitchPath.computeMetrics()) {
      double dist = 0;
      while (dist < metric.length) {
        final next = (dist + 5).clamp(0.0, metric.length);
        canvas.drawPath(metric.extractPath(dist, next), stitchPaint);
        dist += 9;
      }
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// Striped Progress Bar matching "Card Limits" in the reference image
class StripedProgressBar extends StatelessWidget {
  final double progress;
  const StripedProgressBar({Key? key, required this.progress}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    final clamped = progress.clamp(0.0, 1.0);
    return SizedBox(
      height: 22,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final w = constraints.maxWidth;
          final knobX = (w * clamped).clamp(10.0, w - 10.0);
          return Stack(
            alignment: Alignment.centerLeft,
            children: [
              // Striped background
              ClipRRect(
                borderRadius: BorderRadius.circular(10),
                child: CustomPaint(
                  size: Size(w, 14),
                  painter: _StripedBgPainter(),
                ),
              ),
              // Solid blue filled bar
              Container(
                width: knobX,
                height: 14,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(10),
                  gradient: const LinearGradient(
                    colors: [Color(0xFF60A5FA), Color(0xFF007AFF)],
                  ),
                ),
              ),
              // White circular knob with blue border
              Positioned(
                left: knobX - 9,
                child: Container(
                  width: 18,
                  height: 18,
                  decoration: BoxDecoration(
                    color: Colors.white,
                    shape: BoxShape.circle,
                    border: Border.all(color: const Color(0xFF007AFF), width: 3),
                    boxShadow: [
                      BoxShadow(
                        color: const Color(0xFF007AFF).withValues(alpha: 0.3),
                        blurRadius: 6,
                      ),
                    ],
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _StripedBgPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final bg = Paint()..color = const Color(0xFFEFF6FF);
    canvas.drawRect(Rect.fromLTWH(0, 0, size.width, size.height), bg);

    final stripe = Paint()
      ..color = const Color(0xFF93C5FD).withValues(alpha: 0.65)
      ..strokeWidth = 2.2;

    for (double x = -size.height; x < size.width + size.height; x += 7) {
      canvas.drawLine(Offset(x, size.height), Offset(x + size.height, 0), stripe);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// Floating Dark Pill Nav Bar matching the bottom of both screens in the reference
class FekraBottomNav extends ConsumerWidget {
  final int currentIndex;
  const FekraBottomNav({Key? key, required this.currentIndex}) : super(key: key);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
        child: Align(
          alignment: Alignment.bottomCenter,
          heightFactor: 1.0,
          child: Container(
            padding: const EdgeInsets.all(6),
            decoration: BoxDecoration(
              color: const Color(0xFF262629),
              borderRadius: BorderRadius.circular(40),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.28),
                  blurRadius: 20,
                  offset: const Offset(0, 8),
                ),
              ],
            ),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _PillTab(
                    icon: CupertinoIcons.house_fill,
                    label: 'الرئيسية',
                    selected: currentIndex == 0,
                    onTap: () => context.go('/dashboard'),
                  ),
                  _PillTab(
                    icon: CupertinoIcons.creditcard_fill,
                    label: 'المحفظة',
                    selected: currentIndex == 2,
                    onTap: () => context.go('/wallet'),
                  ),
                  _PillTab(
                    icon: CupertinoIcons.calendar,
                    label: 'مواعيدي',
                    selected: currentIndex == 1,
                    onTap: () => context.go('/calendar'),
                  ),
                  _PillTab(
                    icon: CupertinoIcons.person_2_fill,
                    label: 'الناس',
                    selected: currentIndex == 3,
                    onTap: () => context.go('/people'),
                  ),
                  // Voice AI mic pill button
                  GestureDetector(
                    onTap: () => openVoiceCompanion(context),
                    child: Tooltip(
                      message: 'اتكلم مع فكرة',
                      child: Container(
                        margin: const EdgeInsets.only(right: 4),
                        width: 38,
                        height: 38,
                        decoration: const BoxDecoration(
                          gradient: LinearGradient(
                            colors: [Color(0xFF007AFF), Color(0xFF5856D6)],
                          ),
                          shape: BoxShape.circle,
                        ),
                        // علامة ميرا نفسها اللي في الشات، بنفس النسبة للدايرة
                        // (٢٤ في ٤٦ ← ٢٠ في ٣٨).
                        child: Center(
                          child: Image.asset(
                            'assets/brand/logo_white.png',
                            height: 20,
                            filterQuality: FilterQuality.high,
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _PillTab extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _PillTab({
    required this.icon,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 220),
        padding: EdgeInsets.symmetric(horizontal: selected ? 14 : 11, vertical: 9),
        decoration: BoxDecoration(
          color: selected ? const Color(0xFF444448) : Colors.transparent,
          borderRadius: BorderRadius.circular(26),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, color: selected ? Colors.white : const Color(0xFF9A9AA0), size: 19),
            if (selected) ...[
              const SizedBox(width: 6),
              Text(
                label,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

void openVoiceCompanion(BuildContext context) {
  context.push('/companion');
}

/// Actionable Genuine Notifications Sheet (Real events, active debts, payday, nightly review)
void showActionableNotificationsSheet(BuildContext context, WidgetRef ref) {
  showCupertinoModalPopup(
    context: context,
    builder: (ctx) => Consumer(
      builder: (context, ref, _) {
        final notifications = ref.watch(realNotificationsProvider);
        final theme = Theme.of(context);

        return Material(
          color: Colors.transparent,
          child: Container(
            decoration: BoxDecoration(
              color: theme.scaffoldBackgroundColor,
              borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
            ),
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 26),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Center(
                    child: Container(
                      width: 36,
                      height: 5,
                      margin: const EdgeInsets.only(bottom: 14),
                      decoration: BoxDecoration(
                        color: const Color(0xFFC7C7CC),
                        borderRadius: BorderRadius.circular(3),
                      ),
                    ),
                  ),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(6),
                            decoration: BoxDecoration(
                              color: const Color(0xFFEEF2FF),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: const Icon(CupertinoIcons.bell_fill, color: Color(0xFF4F46E5), size: 18),
                          ),
                          const SizedBox(width: 8),
                          Text(
                            'الإشعارات والمواعيد الحالية',
                            style: TextStyle(
                              fontSize: 17,
                              fontWeight: FontWeight.w700,
                              color: theme.colorScheme.onSurface,
                              fontFamily: 'Cairo',
                            ),
                          ),
                        ],
                      ),
                      CupertinoButton(
                        padding: EdgeInsets.zero,
                        onPressed: () => Navigator.pop(ctx),
                        child: const Icon(CupertinoIcons.xmark_circle_fill, color: Color(0xFFC7C7CC), size: 26),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  if (notifications.isEmpty)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 36, horizontal: 16),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            padding: const EdgeInsets.all(16),
                            decoration: const BoxDecoration(
                              color: Color(0xFFE8F8EE),
                              shape: BoxShape.circle,
                            ),
                            child: const Icon(CupertinoIcons.checkmark_circle_fill, color: Color(0xFF16A34A), size: 40),
                          ),
                          const SizedBox(height: 14),
                          Text(
                            'مفيش إشعارات جديدة دلوقتي',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                              color: theme.colorScheme.onSurface,
                              fontFamily: 'Cairo',
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            'جميع مواعيدك، مصاريفك، وديونك محدثة بالكامل 🎉',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 13,
                              color: theme.colorScheme.onSurfaceVariant,
                              fontFamily: 'Cairo',
                            ),
                          ),
                        ],
                      ),
                    )
                  else
                    ...notifications.map((notif) {
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: _RealNotificationCard(
                          notification: notif,
                          onConfirm: () async {
                            await notif.onConfirm();
                            if (ctx.mounted) Navigator.pop(ctx);
                            if (context.mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text(
                                    'تم تأكيد: ${notif.title}',
                                    style: const TextStyle(fontFamily: 'Cairo'),
                                  ),
                                  backgroundColor: const Color(0xFF10B981),
                                ),
                              );
                            }
                          },
                          onDismiss: () {
                            Navigator.pop(ctx);
                            if (notif.type == RealNotificationType.event) {
                              context.push('/calendar');
                            } else if (notif.type == RealNotificationType.debt) {
                              context.push('/people');
                            } else if (notif.type == RealNotificationType.nightlyReview) {
                              openVoiceCompanion(context);
                            }
                          },
                        ),
                      );
                    }),
                ],
              ),
            ),
          ),
        );
      },
    ),
  );
}

class _RealNotificationCard extends StatelessWidget {
  final FekraRealNotification notification;
  final VoidCallback onConfirm;
  final VoidCallback onDismiss;

  const _RealNotificationCard({
    required this.notification,
    required this.onConfirm,
    required this.onDismiss,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: theme.colorScheme.outlineVariant),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(theme.brightness == Brightness.dark ? 0.2 : 0.03),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              CircleAvatar(
                radius: 18,
                backgroundColor: notification.color.withOpacity(0.12),
                child: Icon(notification.icon, color: notification.color, size: 18),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      notification.title,
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 14,
                        color: theme.colorScheme.onSurface,
                        fontFamily: 'Cairo',
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      notification.body,
                      style: TextStyle(
                        fontSize: 12,
                        color: theme.colorScheme.onSurfaceVariant,
                        fontFamily: 'Cairo',
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: CupertinoButton(
                  color: const Color(0xFFE8F8EE),
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  minSize: 0,
                  onPressed: onConfirm,
                  child: Text(
                    notification.confirmLabel,
                    style: const TextStyle(
                      color: Color(0xFF166534),
                      fontSize: 12.5,
                      fontFamily: 'Cairo',
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: CupertinoButton(
                  color: theme.colorScheme.surfaceContainerHighest,
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  minSize: 0,
                  onPressed: onDismiss,
                  child: Text(
                    notification.dismissLabel,
                    style: TextStyle(
                      color: theme.colorScheme.onSurface,
                      fontSize: 12.5,
                      fontFamily: 'Cairo',
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
