import 'package:flutter/cupertino.dart';

enum RealNotificationType {
  event,
  debt,
  salary,
  nightlyReview,
  skillStep,
}

class FekraRealNotification {
  final String id;
  final String title;
  final String body;
  final RealNotificationType type;
  final IconData icon;
  final Color color;
  final String? relatedId;
  final String confirmLabel;
  final String dismissLabel;
  final Future<void> Function() onConfirm;
  final VoidCallback? onDismiss;

  const FekraRealNotification({
    required this.id,
    required this.title,
    required this.body,
    required this.type,
    required this.icon,
    required this.color,
    this.relatedId,
    this.confirmLabel = 'تأكيد',
    this.dismissLabel = 'تجاهل',
    required this.onConfirm,
    this.onDismiss,
  });
}
