import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show Clipboard, ClipboardData;

import '../../../core/utils/time_format.dart';
import '../../../models/fekra_models.dart';

/// تفاصيل العملية: كل اللي اتسجل عليها في مكان واحد،
/// مع «انسخ العلامة» عشان تبقى في إيده لو حصل خلاف.
Future<void> showEntryDetailSheet(
  BuildContext context, {
  required FekraTransaction tx,
  required String currency,
  required String directionLabel,
}) {
  final theme = Theme.of(context);
  final mark = tx.situationMark?.trim() ?? '';

  return showCupertinoModalPopup<void>(
    context: context,
    builder: (ctx) => Material(
      color: Colors.transparent,
      child: Container(
        padding: const EdgeInsets.fromLTRB(20, 14, 20, 24),
        decoration: BoxDecoration(
          color: theme.scaffoldBackgroundColor,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                width: 36,
                height: 5,
                margin: const EdgeInsets.only(bottom: 12),
                decoration: BoxDecoration(
                  color: const Color(0xFFC7C7CC),
                  borderRadius: BorderRadius.circular(3),
                ),
              ),
            ),
            Text(
              'تفاصيل العملية',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontFamily: 'Cairo',
                fontSize: 17,
                fontWeight: FontWeight.w700,
                color: theme.colorScheme.onSurface,
              ),
            ),
            const SizedBox(height: 14),
            _kv(theme, 'المبلغ', '${tx.amount.toStringAsFixed(0)} $currency'),
            _kv(theme, 'النوع', directionLabel),
            _kv(theme, 'التاريخ',
                '${tx.date.year}/${tx.date.month.toString().padLeft(2, '0')}/${tx.date.day.toString().padLeft(2, '0')}'),
            _kv(theme, 'الساعة', fmtTime12(tx.date)),
            if (tx.createdAt != null && !_sameMoment(tx.createdAt!, tx.date))
              _kv(theme, 'اتكتبت في', fmtTime12(tx.createdAt!)),
            if (mark.isNotEmpty) ...[
              const SizedBox(height: 10),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: theme.colorScheme.surfaceContainerHighest,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'علامة الموقف',
                      style: TextStyle(
                        fontFamily: 'Cairo',
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      mark,
                      style: TextStyle(
                        fontFamily: 'Cairo',
                        fontSize: 13.5,
                        fontWeight: FontWeight.w700,
                        height: 1.5,
                        color: theme.colorScheme.onSurface,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 10),
              CupertinoButton(
                padding: const EdgeInsets.symmetric(vertical: 11),
                color: const Color(0xFFEAF3FF),
                borderRadius: BorderRadius.circular(12),
                onPressed: () async {
                  await Clipboard.setData(ClipboardData(text: mark));
                  if (!ctx.mounted) return;
                  Navigator.pop(ctx);
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text('العلامة اتنسخت', style: TextStyle(fontFamily: 'Cairo')),
                    ),
                  );
                },
                child: const Text(
                  'انسخ العلامة',
                  style: TextStyle(
                    fontFamily: 'Cairo',
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFF007AFF),
                  ),
                ),
              ),
            ],
            const SizedBox(height: 10),
            CupertinoButton(
              padding: const EdgeInsets.symmetric(vertical: 12),
              color: theme.colorScheme.surfaceContainerHighest,
              borderRadius: BorderRadius.circular(14),
              onPressed: () => Navigator.pop(ctx),
              child: Text(
                'تمام',
                style: TextStyle(
                  fontFamily: 'Cairo',
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                  color: theme.colorScheme.onSurface,
                ),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

bool _sameMoment(DateTime a, DateTime b) =>
    a.difference(b).inMinutes.abs() < 1;

Widget _kv(ThemeData theme, String label, String value) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Text(
            label,
            style: TextStyle(
              fontFamily: 'Cairo',
              fontSize: 12,
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
          const Spacer(),
          Text(
            value,
            style: TextStyle(
              fontFamily: 'Cairo',
              fontSize: 12.5,
              fontWeight: FontWeight.w600,
              color: theme.colorScheme.onSurface,
            ),
          ),
        ],
      ),
    );
